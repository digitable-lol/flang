# Functions and tests

A **function** computes a result from its inputs. For instance, a price and a
discount rate determine how much a customer pays for an item. Calling a function
with the same inputs gives the same answer.

- `function` names a computation and declares its return type. If the function
  returns, its result must have that type.
- `total function` also requires a [termination argument](tour-termination.html)
  for every allowed input. For instance, a recursive call must make progress
  towards a case that needs no further calls.

Even a total function can charge the wrong amount. Use `ensures` to state
a **postcondition**, a property of every result. Use `requires` to restrict the
inputs that callers may supply.

## A file with two functions

An item costs 200. The customer gets 10% off the item and pays 50 for shipping.
In this Russian-language example, `«К оплате»` (total due) calls
`«Цена со скидкой»` (discounted price), then adds shipping to the resulting 180.

Save the program as `price.flang`.

```flang insert docs/examples/tour/functions/price.flang
модуль «Prices»

тотальная функция «Цена со скидкой»
  принимает цена: число, скидка: число
  возвращает число
  пример «десять процентов от двухсот»
    дано цена равно 200
    дано скидка равно 10
    ожидается 180
  пример «без скидки цена та же»
    дано цена равно 200
    дано скидка равно 0
    ожидается 200
  пусть вычет равно цена умножить на скидка делить на 100
  цена минус вычет

тотальная функция «К оплате»
  принимает цена: число, скидка: число, доставка: число
  возвращает число
  пример «товар со скидкой и доставка»
    дано цена равно 200
    дано скидка равно 10
    дано доставка равно 50
    ожидается 230
  («Цена со скидкой» от цена и скидка) плюс доставка
```

## Run

```bash
flang run price.flang 'К оплате' цена=1000 скидка=15 доставка=300
```

```text title="Total due · 1000 − 150 + 300"
1150
```

Named arguments can appear in any order. Try the original order with shipping
(`доставка`) first, followed by discount (`скидка`) and price (`цена`).

```bash
flang run price.flang 'К оплате' доставка=50 скидка=10 цена=200
```

```text title="Total due · 200 − 20 + 50"
230
```

## Arithmetic

| Expression | Result |
| --- | --- |
| `200 умножить на 10 делить на 100` | `20` discounted from the price |
| `200 минус 20 плюс 50` | `230` including shipping |
| `230 остаток от 100` | `30` left after division by 100 |

Multiplication and division come before addition and subtraction.
Parentheses change the order. Applying the discount to `(200 плюс 50)`
would charge 225. Which example in the file would catch this mistake?

The `число` type in `price.flang` uses floating point. For actual payments,
use an integer number of cents and specify how to round the discount.

## How to check a function

```bash
flang check price.flang --proof
flang test price.flang
```

Both functions terminate. All three examples pass. The file has no postconditions,
so the examples are the only checks of the pricing formula.

| When | Command | What it tells you and what it misses |
| --- | --- | --- |
| Inspect one purchase | `run` | Returns the amount. You compare it with your expectation. |
| Repeat known cases | `test` | Compares results with `expected`. Other inputs may still fail. |
| Check a property | `check --proof` | Checks types and examples and reports proofs. A file without claims can pass. |
| Require proofs in a build | `check --proof --strict` | Rejects missing claims and incomplete proofs. A weak claim can still be proved. |
| Replay proofs | Add `--independent` to the strict check | A separate program replays the proofs. This requires the [independent checker](trust.html). |

## Do I need tests?

Yes. An example can capture a requirement that you forgot to put in the
postcondition. Say a store caps discounts at 100%. A request for 120% should
give the customer 100% off.

Save this rule as `cap.flang`.

```flang
module «Discount»

total function «Cap»
  accepts request: nat
  returns nat
  ensures «at most one hundred» result is at most 100
  example «already in range»
    given request equals 15
    expected 15
  if request is greater than 100 then 100 else request
```

```bash
flang check cap.flang --proof --strict
flang run cap.flang Cap request=120
```

```text title="Discount for a request of 120%"
100
```

Change `then 100` to `then 0` and repeat both commands. The proof still
succeeds because zero is at most one hundred. The 15% example passes,
but the customer requesting 120% gets no discount.

Add a second example before the `if` line and run `flang test cap.flang`.

```flang
  example «above one hundred»
    given request equals 120
    expected 100
```

The test now catches the mistake. Restore `then 100` to pass both examples.
To prove the rule for **every** request above one hundred, add a postcondition
specifying the exact discount for those inputs.

## Build

You need `make` and a C99 compiler. The `emit` command generates C source and
skips the example run. Run the tests before building.

```bash
flang test price.flang
flang emit price.flang --target c --out build
make -C build
```

The resulting executable, `build/flang_cli`, runs without flang installed.
It accepts one JSON request per line. Encode numbers as `{"n":"1000"}` and
supply arguments in the order of the parameters in the function declaration.

```bash
printf '%s\n' '{"fn":"К оплате","args":[{"n":"1000"},{"n":"15"},{"n":"300"}]}' |
  ./build/flang_cli
```

```json title="Same total as flang run"
{"ok":true,"value":{"n":"1150"}}
```

[Generating C and JavaScript](emit-walkthrough.html) shows how to compare two builds.

## A name the language has taken

The Russian word `процент` is a [keyword](glossary.html). To use it as
a parameter name, write `«процент»` in the declaration and at each use.

## Check yourself

An order can contain several identical items. Charge shipping once, even
if the order contains no items. Save this starter program as `total-price.flang`.

```flang refused insert docs/examples/tour/exercises/1-total-price/stub/total-price.flang
модуль «Exercise 1»

тотальная функция «Стоимость заказа»
  принимает цена: число, штук: число, доставка: число
  возвращает число
  пример «три по сто и доставка»
    дано цена равно 100
    дано штук равно 3
    дано доставка равно 50
    ожидается 350
  пример «ноль штук — только доставка»
    дано цена равно 100
    дано штук равно 0
    дано доставка равно 50
    ожидается 50
  0
```

```bash
flang test total-price.flang
```

Both examples return zero. The first expects 350 and the second expects 50.
Replace the last line of the function and try again.

<details>
<summary>Solution</summary>

```flang insert docs/examples/tour/exercises/1-total-price/solution/total-price.flang
модуль «Exercise 1»

тотальная функция «Стоимость заказа»
  принимает цена: число, штук: число, доставка: число
  возвращает число
  пример «три по сто и доставка»
    дано цена равно 100
    дано штук равно 3
    дано доставка равно 50
    ожидается 350
  пример «ноль штук — только доставка»
    дано цена равно 100
    дано штук равно 0
    дано доставка равно 50
    ожидается 50
  пусть товары равно цена умножить на штук
  товары плюс доставка
```

</details>

## Next

[Lists and strings](tour-lists-and-strings.html) · [First proof](first-proof.html) · [Command reference](cli.html)
