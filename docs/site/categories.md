# Categories and functors

This page answers the question: which declarations of structures does flang
have, and what does the compiler do with the laws of each. There are seven:
`моноид` (monoid), `монада` (monad), `морфизм` (morphism), `категория`
(category), `функтор` (functor), `преобразование` (natural transformation),
`изоморфизм` (isomorphism).

## What the compiler does with each declaration

| Declaration | What the compiler does |
|---|---|
| `монада` | the kernel proves three laws for all values; a counterexample is searched on the values from the examples |
| statements about `отобразить` (map) over a list | identity and fusion of two maps are proved by the kernel |
| `функтор`, `преобразование` | the laws are handed to the kernel as statements; the report names each unproved one |
| `моноид` | the laws are handed to the kernel as statements; over `число` and `строка` they are not proved and are checked on tests only |
| `категория` with equality, `изоморфизм` | the laws are checked on tests only; the report names the number of values |
| `категория` without equality | the laws are not checked; `flang check` says so and exits with code 2 |
| `закон` (law) on a morphism | its examples are run by `flang test` |

A law gets one of three answers:

| Answer | What it means |
|---|---|
| proved | the kernel derived the law for all values of the type |
| checked on tests only | the law was computed on the values from the examples, with no violations |
| not checked | there are no values to check on; exit code 2 |

In the compiler output the three answers look like this:

```text
закон «Возможно — левая единица» — доказано сведением цели с телом функции: …
монада «Возможно»: сетка 3 значений, троек 3, нарушений 0 — ПОСЧИТАНО НА СЕТКЕ, не доказано
категория «Отгрузки»: НЕ СЧИТАЛАСЬ — своего равенства не объявлено: …
```

The first line says "proved", the second "computed on a grid, not proved", the
third "not computed: no equality of its own is declared". The word `сетка`
(grid) in the output is the finite set of values taken from the examples. The
word `носитель` (carrier) is the type of the values of a monoid or a monad.

## A monad

A monad is declared by a type and two functions: `возврат` (return) and
`соединение` (join). The file `maybe.flang`:

```flang
модуль «Maybe»

тип «Возможно» от «А»
  вариант «Ничего»
  вариант «Нечто» содержит значение: «А»

тотальная функция «Обернуть» от «А»
  принимает значение: «А»
  возвращает «Возможно» от «А»
  пример «число в обёртке»
    дано значение равно 5
    ожидается вариант «Нечто» с значение равным 5
  вариант «Нечто» с значение равным значение

тотальная функция «Сплющить» от «А»
  принимает вложенное: «Возможно» от («Возможно» от «А»)
  возвращает «Возможно» от «А»
  пример «две обёртки становятся одной»
    дано вложенное равно вариант «Нечто» с значение равным (вариант «Нечто» с значение равным 5)
    ожидается вариант «Нечто» с значение равным 5
  пример «пустое остаётся пустым»
    дано вложенное равно вариант «Ничего»
    ожидается вариант «Ничего»
  разбор вложенное
    случай вариант «Ничего»
      то вариант «Ничего»
    случай вариант «Нечто» с значение как внутри
      то внутри

монада «Возможно» от «А»
  возврат «Обернуть»
  соединение «Сплющить»
```

```text
$ flang check maybe.flang --proof --explain; echo "код $?"
…
законы как утверждения (ядро судит о ВСЕХ значениях носителя, а не о написанных):
  закон «Возможно — левая единица» — доказано сведением цели с телом функции: …
  закон «Возможно — правая единица» — доказано индукцией по «Возможно»: …
  закон «Возможно — ассоциативность связывания» — доказано индукцией по «Возможно»: …
  законов утверждениями 3: доказано ядром 3, не доказано 0
…
код 0
```

The kernel proved all three laws: left unit, right unit and associativity. What
is proved shows only with the key `--proof`. The command
`flang check maybe.flang` without the key prints one line about the monad:

```text
монада «Возможно»: сетка 3 значений, троек 3, нарушений 0 — ПОСЧИТАНО НА СЕТКЕ, не доказано
```

This line reports the check on the values from the examples. Examples on `возврат` or `соединение` are required. Without
them there is nothing to check on, and the compiler answers with the error
`FLANG_MONAD`.

## The list functor

`отобразить` has two laws: mapping with the identity does not change the list,
and two maps in a row equal one. Both are written as statements, and the kernel
proves them. The file `listmap.flang`:

```flang
модуль «List functor»

утверждение «отображение тождеством не меняет список»
  для всех а: список числа
  утверждаем (отобразить а как э → э) равен а

утверждение «два отображения есть одно»
  для всех а: список числа
  утверждаем ((отобразить (отобразить а как э → э плюс 1) как э → э умножить на 2)
    равен (отобразить а как э → (э плюс 1) умножить на 2))
```

```text
$ flang check listmap.flang --proof; echo "код $?"
модуль «List functor»: функций 0, завершение доказано у 0
утверждение «отображение тождеством не меняет список» — доказано
утверждение «два отображения есть одно» — доказано
итог: постусловий и утверждений 2 — доказано 2, проверено только на тестах 0, не доказано 0
…
код 0
```

## A monoid

A monoid is declared by three lines: `носитель` (carrier), `операция`
(operation), `единица` (unit). The line `обратный элемент` (inverse) turns the
monoid into a group. The language has no separate word for a group. The file
`monoid.flang`:

```flang
модуль «Monoids»

тотальная функция «Сложить»
  принимает первое: число, второе: число
  возвращает число
  пример «два числа»
    дано первое равно 2
    дано второе равно 3
    ожидается 5
  первое плюс второе

тотальная функция «Обратить»
  принимает значение: число
  возвращает число
  пример «положительное»
    дано значение равно 3
    ожидается -3
  0 минус значение

моноид «Сумма»
  носитель число
  операция «Сложить»
  единица 0
  обратный элемент «Обратить»

тотальная функция «Склеить»
  принимает первая: строка, вторая: строка
  возвращает строка
  пример «две части»
    дано первая равно "аб"
    дано вторая равно "вг"
    ожидается "абвг"
  соединить первая с вторая

моноид «Склейка»
  носитель строка
  операция «Склеить»
  единица ""
```

```text
$ flang check monoid.flang; echo "код $?"
моноид «Сумма»: сетка 5 значений, троек 125, нарушений 0 — ПОСЧИТАНО НА СЕТКЕ, не доказано
моноид «Склейка»: сетка 4 значений, троек 64, нарушений 0 — ПОСЧИТАНО НА СЕТКЕ, не доказано
…
код 0
```

The laws of both monoids are checked on tests only. Five values are five
values: a sixth may break the law.

```text
$ flang check monoid.flang --proof --explain; echo "код $?"
…
  закон «Сумма — ассоциативность» — ядром НЕ доказан и доказан не будет: носитель — двоичное «число» …
…
  законов утверждениями 8: доказано ядром 0, не доказано 8
…
код 3
```

There are eight laws: five for «Сумма» with its inverse and three for
«Склейка». The kernel proved none, so the exit code is 3. For «Сумма» the
reason is the type: `число` is a binary float, addition rounds, and the sum is
not associative above 2⁵³. The report suggests the type `точное целое` (exact
integer). Over it the kernel proves the laws of addition.

## A category

A category is a set of objects, morphisms between them, and a rule of equality
for the values of each object. The file `shipments.flang` describes an order, a
shipment and an invoice:

```flang
модуль «Shipments»

объект «Заказ»
  сумма является числом

объект «Отгрузка»
  номер является числом

объект «Накладная»
  итог является числом

тотальная функция «Отгрузить заказ»
  принимает заказ: «Заказ»
  возвращает «Отгрузка»
  запись «Отгрузка» с номер равным заказ.сумма

тотальная функция «Выписать накладную»
  принимает отгрузка: «Отгрузка»
  возвращает «Накладная»
  запись «Накладная» с итог равным отгрузка.номер

тотальная функция «Заказы равны»
  принимает первый: «Заказ», второй: «Заказ»
  возвращает признак
  первый.сумма равен второй.сумма

тотальная функция «Отгрузки равны»
  принимает первая: «Отгрузка», вторая: «Отгрузка»
  возвращает признак
  первая.номер равен вторая.номер

тотальная функция «Накладные равны»
  принимает первая: «Накладная», вторая: «Накладная»
  возвращает признак
  первая.итог равен вторая.итог

морфизм «отгрузить» из «Заказ» в «Отгрузка»
  даёт «Отгрузить заказ»
  закон «номер отгрузки берётся из суммы заказа»
    пример «обычный заказ»
      дано заказ равно запись «Заказ» с сумма равным 500
      ожидается запись «Отгрузка» с номер равным 500
    пример «пустой заказ»
      дано заказ равно запись «Заказ» с сумма равным 0
      ожидается запись «Отгрузка» с номер равным 0

морфизм «выписать» из «Отгрузка» в «Накладная»
  даёт «Выписать накладную»
  закон «итог накладной равен номеру отгрузки»
    пример «обычная отгрузка»
      дано отгрузка равно запись «Отгрузка» с номер равным 500
      ожидается запись «Накладная» с итог равным 500

морфизм «оформить» это «выписать» после «отгрузить»

единица «Заказ»
единица «Отгрузка»
единица «Накладная»

категория «Отгрузки»
  морфизм «отгрузить»
  морфизм «выписать»
  морфизм «оформить»
  объект «Заказ» даёт «Заказы равны»
  объект «Отгрузка» даёт «Отгрузки равны»
  объект «Накладная» даёт «Накладные равны»
```

| Line | What it means |
|---|---|
| `морфизм … из … в …` | declares a morphism between two objects |
| `даёт` on a morphism | names the function that computes it |
| `закон` on a morphism | examples that `flang test` runs |
| `это … после …` | the composition of two morphisms |
| `единица «Заказ»` | the identity morphism of the object |
| `объект … даёт …` in a category | names the equality function for the values of the object; equality of morphisms is derived from it |

```text
$ flang check shipments.flang; echo "код $?"
категория «Отгрузки»: сетка 5 значений на 3 объектах, троек стрелок 0, нарушений 0 — ПОСЧИТАНО НА СЕТКЕ, не доказано
модуль «Shipments»: функций 5, из них с доказанным завершением 5; типов 3
shipments.flang: проверено — доказано 0, проверено только на тестах 0, не доказано 0 (постусловий и утверждений 0); замечаний нет
код 0
```

On the values from the examples the compiler checks:

| For | What is checked |
|---|---|
| a category | the declared equality is reflexive, symmetric and transitive |
| a category | composition preserves equality |
| a category | composition is associative |
| a transformation | the square commutes |
| an isomorphism | the forward and the inverse morphisms undo each other |

The values come from the examples on the morphisms. The report names their
number: here 5 values on 3 objects. «Стрелка» (arrow) in the output is a
morphism.

An isomorphism is declared by a pair of morphisms. A fragment of the file
`flang/ct/order-shipment.flang` in the repository:

```flang fragment
изоморфизм «Отгрузка и накладная» из «Отгрузка» в «Накладная»
  прямой морфизм «выписать»
  обратный морфизм «по накладной»
```

## A violated law

A violated law is an error with exit code 1. In `shipments.flang`, replace the
body of the function «Заказы равны» with `первый.сумма не больше второй.сумма`.
Such an "equality" is not symmetric, and the compiler shows a pair of values:

```text
$ flang check shipments.flang; echo "код $?"
категория «Отгрузки»: сетка 5 значений на 3 объектах, троек стрелок 0, нарушений 1 — ПОСЧИТАНО НА СЕТКЕ, не доказано; оборвано: объявленное равенство не эквивалентность: …
…
FLANG_EQUALITY_NOT_SYMMETRIC в файле shipments.flang, строка 60, столбец 1: категория «Отгрузки»: равенство на «Заказ» не симметрично: {"сумма":500} и {"сумма":0} — нет, а {"сумма":0} и {"сумма":500} — да
shipments.flang: не проверено — замечаний 1
код 1
```

On such a file the command `flang emit` creates no file and exits with code 1:

```text
flang emit: печать отменена — программа не проходит проверку, замечаний 1.
```

The word `печать` (printing) in the output is code generation; the line says
it was cancelled because the program does not pass the check.

The compiler also checks the structure of the declarations:

| Error | Code |
|---|---|
| equality is not symmetric | `FLANG_EQUALITY_NOT_SYMMETRIC` |
| a composition is built from a morphism the category does not have | `FLANG_CATEGORY_NOT_CLOSED` |
| a transformation square does not commute | `FLANG_TRANSFORM_NOT_NATURAL` |
| a monad has no example at all | `FLANG_MONAD` |

Each of the four errors gives exit code 1.

A category without the lines `объект … даёт …` is not checked. The compiler
reports that no equality is declared and exits with code 2:

```text
категория «Отгрузки»: НЕ СЧИТАЛАСЬ — своего равенства не объявлено: равенство стрелок не выразимо, ассоциативность не считана
```

## A functor and a transformation

The compiler hands the laws of a functor and of a transformation to the kernel
as statements. How many of them are proved is shown by
`flang check --proof --explain`. For the file `flang/ct/yoneda-preorder.flang`
in the repository it is the line:

```text
  законов утверждениями 9: доказано ядром 9, не доказано 0
```

The full form of every declaration and all the error codes are described in the
file `docs/ct/spec.md` in the repository. Examples are in the directory
`flang/ct/`.

## Next

- [What is proved and what is not](what-is-proved.html) — the same line drawn across the whole language.
- [Processes, supervision, distribution](processes.html)
- [How to keep learning the language](learning.html)
