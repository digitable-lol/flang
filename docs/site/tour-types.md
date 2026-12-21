# Types and type checking

A **type** tells you which values are allowed and what operations make sense for them.
The string `"чай"` (tea) works as a product name. You can multiply the quantity `3` by a price.
The string `"3"` looks like a number, but the quantity field rejects it.

The **type system** assigns types to expressions. The flang compiler checks the program
before it runs. The program also checks the types of external arguments when you call a function.

## A record groups fields

`объект` declares a record type. Each `«Позиция»` (order item) stores a name, a unit price
and a quantity. Use `запись` to create a record and `позиция.цена` to read the price.
To change the price, create a new record.

Save the code in `cost.flang`. Run `export FLANG_LANG=en` for English summaries in the terminal.

```flang
модуль «CartItem»

объект «Позиция»
  название: строка
  цена: неотрицательное
  штук: неотрицательное

тотальная функция «Стоимость позиции»
  принимает позиция: «Позиция»
  возвращает число
  для всех позиция обеспечивает «цена за все штуки» результат равен (позиция.цена умножить на позиция.штук)
  пример «три чая по сто двадцать»
    дано позиция равно запись «Позиция» с название равным "чай" и цена равным 120 и штук равным 3
    ожидается 360
  позиция.цена умножить на позиция.штук
```

@@cost-item@@

```bash
flang run cost.flang --function "Стоимость позиции" --args '{"позиция":{"название":"чай","цена":120,"штук":3}}'
```

```text title="Total for three packs of tea at 120 each"
360
```

Try passing `"штук":-1`. The call fails with `FLANG_TYPE`.
The type `неотрицательное` allows only whole numbers from 0 to 2⁵³−1.

## What types check and what a postcondition proves

Both `цена плюс штук` (price plus quantity) and `цена умножить на штук` (price times quantity)
meet the return type `возвращает число`. The postcondition introduced by `обеспечивает`
specifies which formula the result must satisfy.

```bash
flang check cost.flang --proof --strict
```

```text title="The claim holds for every valid order item"
postcondition «цена за все штуки» of «Стоимость позиции» — proved
```

On the last line, replace `позиция.штук` with `3`. Leave the postcondition unchanged.

```bash
flang test cost.flang
flang check cost.flang --proof --strict
```

The test for three packs still passes. The strict check fails.
For two packs at 120 each, the function would return 360 instead of 240.
Restore `позиция.штук` on the last line.

### Numeric types

| Type | Allowed values | Example |
| --- | --- | --- |
| `неотрицательное` | Integers from 0 to 2⁵³−1 | Quantity, `3` |
| `целое` | Integers from −(2⁵³−1) to 2⁵³−1 | Change in stock, `-2` |
| `сотых` | Whole number of hundredths | `1999` represents 19.99 |
| `число` | Double-precision floating point | A quotient, `2.5` |

Multiplying two values of type `неотрицательное` yields a `число`.
Large products may round. The proved equality refers to multiplication in flang.
To restrict the quantity further, say to the range 1 to 150,
add a [precondition](first-proof.html) with `требует`.

## A variant type describes a choice

A payment uses **one** method. The `вариант` lines in `тип «Оплата»` list
the available methods and the data each one carries.

| Variant | Data | Fee on 1000 |
| --- | --- | --- |
| `«Наличными»` (cash) | No extra fields | `0` |
| `«Картой»` (card) | Bank name | `0` for “Свой”, `10` otherwise |
| `«В рассрочку»` (instalments) | Number of months | `60` over 6 months |

In the [C implementation](https://github.com/digitable-lol/flang/blob/main/flang/src/emit/c/flang_runtime.h#L343-L352)
a record stores a collection of fields. A variant also stores the name of the selected alternative.
The `разбор` expression selects a `случай` (case) by that name and makes its fields available.

<details>
<summary>The complete order module with cost, fees and search</summary>

Save this module as `order.flang`.

```flang insert docs/examples/tour/types/order.flang
модуль «Orders»

объект «Позиция»
  название: строка
  цена: неотрицательное
  штук: неотрицательное

тип «Оплата»
  вариант «Наличными»
  вариант «Картой» содержит банк: строка
  вариант «В рассрочку» содержит месяцев: неотрицательное

тип «Поиск»
  вариант «Найдена» содержит позиция: «Позиция»
  вариант «Не найдена»

тотальная функция «Стоимость позиции»
  принимает позиция: «Позиция»
  возвращает число
  пример «три чая по сто двадцать»
    дано позиция равно запись «Позиция» с название равным "чай" и цена равным 120 и штук равным 3
    ожидается 360
  позиция.цена умножить на позиция.штук

тотальная функция «Комиссия»
  принимает оплата: «Оплата», сумма: число
  возвращает число
  пример «наличные без комиссии»
    дано оплата равно вариант «Наличными»
    дано сумма равно 1000
    ожидается 0
  пример «рассрочка на шесть месяцев»
    дано оплата равно вариант «В рассрочку» с месяцев равным 6
    дано сумма равно 1000
    ожидается 60
  разбор оплата
    случай вариант «Наличными»
      то 0
    случай вариант «Картой» с банк как банк
      то если банк равен "Свой" то 0 иначе сумма делить на 100
    случай вариант «В рассрочку» с месяцев как месяцев
      то сумма умножить на месяцев делить на 100

тотальная функция «Найти»
  принимает позиции: список «Позиция», название: строка
  возвращает «Поиск»
  пример «в пустом заказе ничего нет»
    дано позиции равно []
    дано название равно "чай"
    ожидается вариант «Не найдена»
  разбор позиции
    случай пусто
      то вариант «Не найдена»
    случай голова и хвост
      то если голова.название равен название
        то вариант «Найдена» с позиция равным голова
        иначе «Найти» от хвост и название

тотальная функция «Цена товара»
  принимает позиции: список «Позиция», название: строка
  возвращает число
  пример «чай есть в заказе»
    дано позиции равно [запись «Позиция» с название равным "чай" и цена равным 120 и штук равным 3]
    дано название равно "чай"
    ожидается 120
  пример «мёда в заказе нет»
    дано позиции равно [запись «Позиция» с название равным "чай" и цена равным 120 и штук равным 3]
    дано название равно "мёд"
    ожидается 0
  разбор («Найти» от позиции и название)
    случай вариант «Найдена» с позиция как позиция
      то позиция.цена
    случай вариант «Не найдена»
      то 0
```

```bash
flang test order.flang
```

```text title="Examples for all four functions"
Examples passed   6/6   order.flang
```

</details>

<details>
<summary>What happens if you omit instalments?</summary>

The type in `payment.flang` has three variants, but `«Комиссия»` handles only two cases.

```flang refused insert docs/examples/tour/types/refused/payment.flang
модуль «Payments»

тип «Оплата»
  вариант «Наличными»
  вариант «Картой» содержит банк: строка
  вариант «В рассрочку» содержит месяцев: неотрицательное

тотальная функция «Комиссия»
  принимает оплата: «Оплата», сумма: число
  возвращает число
  разбор оплата
    случай вариант «Наличными»
      то 0
    случай вариант «Картой» с банк как банк
      то сумма делить на 100
```

```bash
flang check payment.flang --proof
```

The compiler reports `FLANG_MATCH_NOT_EXHAUSTIVE`.
Add the `«В рассрочку»` case from the complete module above.

</details>

## A free item or a missing item?

The `«Найти»` function in `order.flang` returns a `«Поиск»` (search result).
The `«Найдена»` (found) variant has an item field named `позиция`, even when the price is zero.
The `«Не найдена»` (missing) variant has no such field.

```bash
flang run order.flang --function Найти --args '{"позиции":[],"название":"чай"}'
```

```text title="An empty order contains no tea"
{"вариант":"Не найдена"}
```

`«Цена товара»` returns zero for both free and missing items.
Use the result of `«Найти»` directly when this distinction matters.

## The same question in other languages

Is there a price? Each example first checks a zero price and returns true.
Then it checks a missing price and returns false.

### Python

[Optional](https://docs.python.org/3/library/typing.html#typing.Optional) permits an integer or `None`.
Python does not enforce type annotations at runtime. The expression `is not None` checks for a price.

```python
from typing import Optional

def found(price: Optional[int]) -> bool:
    return price is not None

print(found(0), found(None))
```

### TypeScript

With [strictNullChecks](https://www.typescriptlang.org/tsconfig/strictNullChecks.html),
`undefined` has its own type. The vertical bar combines the two allowed types.

```typescript
function found(price: number | undefined): boolean {
  return price !== undefined;
}
console.log(found(0), found(undefined));
```

### Rust

[Option](https://doc.rust-lang.org/std/option/enum.Option.html) holds either `Some` with a value
or `None`. The `is_some` method checks the variant.

```rust
fn found(price: Option<u32>) -> bool {
    price.is_some()
}

fn main() {
    println!("{} {}", found(Some(0)), found(None));
}
```

### Haskell

[Maybe](https://hackage.haskell.org/package/base/docs/Data-Maybe.html) has similar alternatives,
`Just` and `Nothing`. The function `isJust` recognizes the first.

```haskell
import Data.Maybe (isJust)

found :: Maybe Integer -> Bool
found = isJust

main = print (found (Just 0), found Nothing)
```

### Lean

[Option Nat](https://lean-lang.org/doc/reference/latest/Basic-Types/Optional-Values/) permits
`some` with a natural number or `none`.
`#eval` computes two answers. In the last line Lean
[checks a proof](https://lean-lang.org/theorem_proving_in_lean4/Propositions-and-Proofs/)
that a zero price and a missing price are distinct.

```lean
def found (price : Option Nat) : Bool := price.isSome

#eval (found (some 0), found none)
example : (some 0 : Option Nat) ≠ none := by decide
```

## Check yourself

In `order-status.flang`, the `«Надпись»` function handles two of the three order statuses.
Add a case for a cancelled order. Include the reason for cancellation in the result.

```flang refused insert docs/examples/tour/exercises/5-order-status/stub/order-status.flang
модуль «Exercise 5»

тип «Статус»
  вариант «Новый»
  вариант «Оплачен» содержит сумма: число
  вариант «Отменён» содержит причина: строка

тотальная функция «Надпись»
  принимает статус: «Статус»
  возвращает строка
  пример «новый заказ»
    дано статус равно вариант «Новый»
    ожидается "ждёт оплаты"
  пример «оплаченный заказ»
    дано статус равно вариант «Оплачен» с сумма равным 500
    ожидается "оплачено 500 ₽"
  пример «отменённый заказ»
    дано статус равно вариант «Отменён» с причина равным "нет на складе"
    ожидается "отменён: нет на складе"
  разбор статус
    случай вариант «Новый»
      то "ждёт оплаты"
    случай вариант «Оплачен» с сумма как сумма
      то соединить ["оплачено ", (к строке сумма), " ₽"] по ""
```

```bash
flang check order-status.flang --proof
```

Until you handle `«Отменён»`, the compiler stops before running any examples.

<details>
<summary>Solution</summary>

```flang insert docs/examples/tour/exercises/5-order-status/solution/order-status.flang
модуль «Exercise 5»

тип «Статус»
  вариант «Новый»
  вариант «Оплачен» содержит сумма: число
  вариант «Отменён» содержит причина: строка

тотальная функция «Надпись»
  принимает статус: «Статус»
  возвращает строка
  пример «новый заказ»
    дано статус равно вариант «Новый»
    ожидается "ждёт оплаты"
  пример «оплаченный заказ»
    дано статус равно вариант «Оплачен» с сумма равным 500
    ожидается "оплачено 500 ₽"
  пример «отменённый заказ»
    дано статус равно вариант «Отменён» с причина равным "нет на складе"
    ожидается "отменён: нет на складе"
  разбор статус
    случай вариант «Новый»
      то "ждёт оплаты"
    случай вариант «Оплачен» с сумма как сумма
      то соединить ["оплачено ", (к строке сумма), " ₽"] по ""
    случай вариант «Отменён» с причина как причина
      то соединить "отменён: " с причина
```

```bash
flang test order-status.flang
```

```text title="After handling the reason for cancellation"
Examples passed   3/3   order-status.flang
```

</details>
