# Lists and strings

A **list** is an ordered sequence of values of one type. The list `[100, 250, 50]`
has three numbers. An empty list, `[]`, has none. Positions start at one.
The expression `элемент 2 в [100, 250, 50]` gives `250`.

A **string** is text in double quotes. The string `"чай"` has three letters,
but `["чай"]` has one element. The operation `длина` counts list elements or Unicode code points
in a string. A letter and a combining accent take two code points, so `"а́"` has length two.

In the [C implementation](https://github.com/digitable-lol/flang/blob/main/flang/src/emit/c/flang_runtime.h#L296-L314)
a list stores an array pointer and an element count. A string stores a pointer to UTF-8 text,
its byte count and its code point count. In both cases `длина` reads a stored count.

## Sum, discount and filter prices

Apply each operation to the same cart. The original prices stay unchanged.

| Task | Input | Result |
| --- | --- | --- |
| Sum prices with `свёртка` (fold) | `[100, 250, 50, 300]` | `700` |
| Discount each price by 10% with `отобразить` (map) | `[100, 250, 50, 300]` | `[90, 225, 45, 270]` |
| Keep prices above 100 with `отфильтровать` (filter) | `[100, 250, 50, 300]` | `[250, 300]` |
| Count the remaining prices with `длина` (length) | `[250, 300]` | `2` |

The fold starts at zero. At each step `сумма` holds the running total and `цена` holds the next
price. The expression after `→` computes the new total. An empty cart keeps the starting value `0`.

Save these functions in `cart.flang`.

```flang insert docs/examples/tour/lists/cart.flang
модуль «Cart»

тотальная функция «Сумма корзины»
  принимает цены: список числа
  возвращает число
  пример «три товара»
    дано цены равно [100, 250, 50]
    ожидается 400
  пример «пустая корзина»
    дано цены равно []
    ожидается 0
  свёртка цены начиная с 0 как сумма и цена → сумма плюс цена

тотальная функция «Цены со скидкой»
  принимает цены: список числа, скидка: число
  возвращает список числа
  пример «минус десять процентов»
    дано цены равно [100, 250]
    дано скидка равно 10
    ожидается [90, 225]
  отобразить цены как цена → цена минус (цена умножить на скидка делить на 100)

тотальная функция «Дорогие»
  принимает цены: список числа, порог: число
  возвращает список числа
  пример «дороже ста»
    дано цены равно [100, 250, 50, 300]
    дано порог равно 100
    ожидается [250, 300]
  отфильтровать цены где цена → цена больше порог

тотальная функция «Сколько дорогих»
  принимает цены: список числа, порог: число
  возвращает число
  пример «два из четырёх»
    дано цены равно [100, 250, 50, 300]
    дано порог равно 100
    ожидается 2
  длина («Дорогие» от цены и порог)
```

:::cost-cart

```bash
flang run cart.flang --function Дорогие --args '{"цены":[100,250,50,300],"порог":100}'
```

```text title="A price equal to the threshold of 100 drops out"
[250,300]
```

## Format a receipt and split product names

Convert the price to a string to display it next to the product name.
For a short receipt, take the first word of each name and join them with a comma and a space.

| Task | Input | Result |
| --- | --- | --- |
| Convert a number to text with `к строке` | `120` | `"120"` |
| Join with an empty separator using `соединить` | `["чай", ": ", "120", " ₽"]` | `"чай: 120 ₽"` |
| Split on a space with `разделить` | `"зелёный чай листовой"` | `["зелёный", "чай", "листовой"]` |
| Take the first item with `элемент 1` | `["зелёный", "чай", "листовой"]` | `"зелёный"` |

Save these functions in `receipt.flang`.

```flang insert docs/examples/tour/lists/receipt.flang
модуль «Receipt»

тотальная функция «Строка чека»
  принимает название: строка, цена: число
  возвращает строка
  пример «чай за сто двадцать»
    дано название равно "чай"
    дано цена равно 120
    ожидается "чай: 120 ₽"
  соединить [название, ": ", (к строке цена), " ₽"] по ""

тотальная функция «Число слов»
  принимает текст: строка
  возвращает число
  пример «три слова»
    дано текст равно "зелёный чай листовой"
    ожидается 3
  длина (разделить текст по " ")

тотальная функция «Первое слово»
  принимает текст: строка
  возвращает строка
  пример «первое из трёх»
    дано текст равно "зелёный чай листовой"
    ожидается "зелёный"
  элемент 1 в (разделить текст по " ")

тотальная функция «Чек»
  принимает названия: список строки
  возвращает строка
  пример «два товара через запятую»
    дано названия равно ["зелёный чай", "мёд"]
    ожидается "зелёный, мёд"
  соединить (отобразить названия как название → «Первое слово» от название) по ", "
```

:::cost-text

```bash
flang run receipt.flang --function Чек --args '{"названия":["зелёный чай","мёд"]}'
```

```text title="The first words of the product names"
"зелёный, мёд"
```

`«Число слов»` counts the parts separated by spaces. Two consecutive spaces leave an empty part.
Splitting `"чай  мёд"` gives `["чай", "", "мёд"]` of length three. An empty string gives `[""]`,
so `«Первое слово»` returns `""`.

## Check yourself

Count the words whose length is **strictly greater** than the threshold.
With a threshold of three, a three-letter word does not count.

:::cost-quiz-words

Replace the final `0` of `long-words.flang` with an expression that counts the words.

```flang refused insert docs/examples/tour/exercises/2-long-words/stub/long-words.flang
модуль «Exercise 2»

тотальная функция «Сколько длинных слов»
  принимает текст: строка, порог: число
  возвращает число
  пример «два слова длиннее трёх букв»
    дано текст равно "чай зелёный и мёд липовый"
    дано порог равно 3
    ожидается 2
  пример «коротких слов не считаем»
    дано текст равно "да и нет"
    дано порог равно 3
    ожидается 0
  0
```

```bash
flang test long-words.flang
```

```text title="Before the edit, only the short words test passes"
Examples passed   1/2   long-words.flang
```

<details>
<summary>Solution</summary>

`разделить` produces the words. `отфильтровать` keeps those longer than the threshold.
The inner `длина` counts code points in a word. The outer `длина` counts the remaining words.

```flang insert docs/examples/tour/exercises/2-long-words/solution/long-words.flang
модуль «Exercise 2»

тотальная функция «Сколько длинных слов»
  принимает текст: строка, порог: число
  возвращает число
  пример «два слова длиннее трёх букв»
    дано текст равно "чай зелёный и мёд липовый"
    дано порог равно 3
    ожидается 2
  пример «коротких слов не считаем»
    дано текст равно "да и нет"
    дано порог равно 3
    ожидается 0
  длина (отфильтровать (разделить текст по " ") где слово → (длина слово) больше порог)
```

```bash
flang test long-words.flang
```

```text title="After replacing the last line"
Examples passed   2/2   long-words.flang
```

</details>
