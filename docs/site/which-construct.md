# Choosing a language construct

Use the table to find a task and follow its numbered link to a worked
example. The [language reference](language.html) covers syntax and
terminology. The [language map](language-map.html) shows how the
constructs fit together.

These examples use the Russian keywords and default compiler output.
Set `FLANG_LANG=en` for English summaries from `check`.

## Quick pick

| What you need | What to write | Example |
| --- | --- | --- |
| choose by the kind of a value | a `тип` with variants and `разбор` | [1](#1-match-the-variants-of-a-type) |
| a value may be absent (Optional) | a type «Есть / Нет» and `разбор` | [2](#2-handle-a-missing-value) |
| return an error (Result) | a type «Успех / Отказ» with a code and a reason | [3](#3-return-an-error) |
| parse a number from a string | `к числу или беда` and `разбор` | [4](#4-parse-a-number-from-a-string) |
| several steps, each may fail | every step returns a Result, the next one matches on it | [5](#5-handle-errors-across-several-calls) |
| walk a list and exit early | recursion: `разбор` into `пусто` and `голова и хвост` | [6](#6-stop-a-list-traversal-early) |
| walk a tree | `разбор` and recursive calls on the parts | [7](#7-traverse-a-tree) |
| compute totals over a list (reduce) | `свёртка` | [8](#8-compute-a-total-over-a-list), [9](#9-compute-two-totals-in-one-pass) |
| convert every item (map) | `отобразить` | [10](#10-transform-each-item) |
| keep the matching items (filter) | `отфильтровать` | [11](#11-filter-items-by-a-condition) |
| find the first matching item (find) | `отфильтровать` and `разбор` | [12](#12-find-the-first-matching-item) |
| look a value up by a key | a table of records, `отфильтровать`, `разбор` | [13](#13-look-up-a-value-by-key) |
| check several rules (validation) | a list of rules and `отфильтровать` | [14](#14-check-several-conditions) |
| one condition, two outcomes | `если … то … иначе` | [15](#15-choose-between-two-values) |
| repeat N times | recursion over a number with `если` as the exit | [16](#16-repeat-an-operation-n-times) |
| name an intermediate value | `пусть` | [17](#17-name-an-intermediate-result) |
| change a field of an object | build a new record | [18](#18-update-a-record-field) |
| split a string into words | `разделить … по …` | [19](#19-split-a-string-into-words) |
| count money without rounding errors | the type `сотых` | [20](#20-calculate-a-monetary-amount-in-hundredths) |
| pass a function as an argument (callback) | `функция «Имя»` | [21](#21-pass-a-function-as-an-argument) |
| guarantee a property of every item of the result | `обеспечивает … для всех … из результат` | [22](#22-specify-a-property-of-each-result-item) |
| restrict the inputs | `требует` | [23](#23-restrict-the-inputs) |
| prove what the compiler could not | `теорема` and `индукция по` | [24](#24-write-a-proof-by-hand) |
| state a property apart from a function | `утверждение` | [25](#25-declare-a-standalone-claim) |
| read a file | `план` and the command «Прочитать файл» | [26](#26-read-a-file) |
| run an external program | `план` and the command «Запустить процесс» | [27](#27-run-an-external-program) |
| make an HTTP request | `план` and the command «Запросить» | [28](#28-make-an-http-request) |
| build your own small language (a DSL) | a type with variants and an interpreter function; for your own syntax, the module `«Parsing»` | [29](#29-define-a-domain-specific-language) |

## Pattern matching and conditional expressions

Use `разбор` (pattern matching) when the operation depends on the variant
of a value. The compiler can check that the match covers the entire type.
Use `если` for a Boolean condition such as a numeric comparison.

| Reason | With `разбор` | With a chain of `если` |
| --- | --- | --- |
| missing variant | the error `FLANG_MATCH_NOT_EXHAUSTIVE` | falls into the last `иначе` without an error |
| proving a postcondition | the kernel goes through the variants of the type and checks each | only what also holds for the last `иначе` is proved |

## Decision tree

Go from top to bottom and stop at the first "yes".

```mermaid What you need to do and what to write
flowchart TD
  Q1{Is a file, the screen,<br>an external program or the network needed?}
  Q1 -->|yes| R1[план: the function returns a command,<br>разбор matches on the response of the host]
  Q1 -->|no| Q2{Is the input a list<br>that must be gone through?}
  Q2 -->|yes| R2([the «List» diagram below])
  Q2 -->|no| Q3{Does the value come<br>in several kinds?}
  Q3 -->|yes| R3[a type with variants and разбор]
  Q3 -->|no| Q4{May the value be absent,<br>or may the operation fail?}
  Q4 -->|yes| R4[your own type: «Есть» and «Нет»,<br>«Успех» and «Отказ» with a code]
  Q4 -->|no| Q5{Are there several conditions<br>checked in a row?}
  Q5 -->|yes| R5[a list of rules<br>and отфильтровать]
  Q5 -->|no| Q6{Is the answer chosen by a key:<br>a string or a number?}
  Q6 -->|yes| R6[a table of records,<br>отфильтровать, разбор]
  Q6 -->|no| Q7{One condition,<br>two outcomes?}
  Q7 -->|yes| R7[если … то … иначе]
  Q7 -->|no| Q8{Does an intermediate value<br>need a name?}
  Q8 -->|yes| R8[пусть]
  Q8 -->|no| R9[an expression or a function call]
  class R3 glavnoe
  class R1,R4,R5,R6,R7,R8,R9 vyvod
```

### A list

```mermaid A list: how to go through it
flowchart TD
  L1{Is a new list<br>of the same length needed?}
  L1 -->|yes| M1[отобразить]
  L1 -->|no| L2{Are only the items<br>that fit needed?}
  L2 -->|yes| M2[отфильтровать]
  L2 -->|no| L3{Is the first item<br>that fits needed?}
  L3 -->|yes| M3[отфильтровать, then разбор:<br>пусто or голова и хвост]
  L3 -->|no| L4{Is one total needed,<br>with the pass going to the end?}
  L4 -->|yes| M4[свёртка]
  L4 -->|no| M5[разбор over the list: пусто,<br>голова и хвост, a call on the tail]
  class M5 glavnoe
  class M1,M2,M3,M4 vyvod
```

## When `если` is in its place and when it is not

```mermaid When «если» is in its place
flowchart TD
  I1{More than two branches:<br>is there «иначе если»?}
  I1 -->|no| I2{Does the condition ask<br>what kind the value is<br>or whether a list is empty?}
  I2 -->|yes| N1[разбор]
  I2 -->|no| N2[если is in its place]
  I1 -->|yes| I3{Do all the branches compare<br>one and the same value?}
  I3 -->|no| N3[a list of rules]
  I3 -->|yes| I4{Is the list of values fixed<br>and known in advance?}
  I4 -->|yes| N4[a type with variants and разбор]
  I4 -->|no| N5[a table of records]
  class N1,N4 glavnoe
  class N2,N3,N5 vyvod
```

`если` is written in two cases:

- one condition, two outcomes, and the condition is an ordinary comparison
  (`больше` greater, `равен` equals, `не меньше` at least);
- the exit of a recursion over a number (example 16).

The questions "which variant is this?" and "is the list empty?" are written with
`разбор`.

### Anti-example: a chain of `если … иначе если`

The code passes the check, but a typo in the name of the zone («горд» for
«город») returns 0 without an error.

```flang insert docs/examples/guide/ladder-before.flang
модуль «Ladder before»

тотальная функция «Цена доставки»
  принимает зона: строка
  возвращает число
  обеспечивает «цена доставки не отрицательна» результат не меньше 0
  пример «по городу»
    дано зона равно "город"
    ожидается 300
  пример «опечатка в зоне молча даёт ноль»
    дано зона равно "горд"
    ожидается 0
  если зона равен "город"
    то 300
    иначе если зона равен "область"
      то 500
      иначе если зона равен "страна"
        то 900
        иначе 0
```

```text insert output: check docs/examples/guide/ladder-before.flang
$ flang check docs/examples/guide/ladder-before.flang
модуль «Ladder before»: функций 1, из них с доказанным завершением 1; типов 0
предупреждений FLANG_DEPRECATED: 1 — смысл этих мест изменится в выпуске, который сменит смысл чисел; код возврата они не меняют; места — с «--explain», заглушить — «--silence FLANG_DEPRECATED»
docs/examples/guide/ladder-before.flang: проверено — доказано 1, проверено только на тестах 0, не доказано 0 (постусловий и утверждений 1); замечаний нет
```

«проверено … замечаний нет» means "checked, no errors".

### The same with `разбор`

There are three zones and they are known in advance, so this is a `тип` with
three variants.

| What changed | Why |
| --- | --- |
| the typo cannot be written | there is no variant «Горд» |
| a fourth zone will have to be handled | otherwise the error `FLANG_MATCH_NOT_EXHAUSTIVE` |
| the postcondition is strengthened from "not negative" to "greater than zero" | the kernel proves it for all zones |

```flang insert docs/examples/guide/ladder-as-match.flang
модуль «Ladder as match»

тип «Зона»
  вариант «Город»
  вариант «Область»
  вариант «Страна»

тотальная функция «Цена доставки»
  принимает зона: «Зона»
  возвращает число
  обеспечивает «цена доставки положительна» результат больше 0
  пример «по городу»
    дано зона равно вариант «Город»
    ожидается 300
  пример «по стране»
    дано зона равно вариант «Страна»
    ожидается 900
  разбор зона
    случай «Город»
      то 300
    случай «Область»
      то 500
    случай «Страна»
      то 900
```

```text insert output: check docs/examples/guide/ladder-as-match.flang --proof
$ flang check docs/examples/guide/ladder-as-match.flang --proof
предупреждений FLANG_DEPRECATED: 1 — смысл этих мест изменится в выпуске, который сменит смысл чисел; код возврата они не меняют; места — с «--explain», заглушить — «--silence FLANG_DEPRECATED»
модуль «Ladder as match»: функций 1, завершение доказано у 1
постусловие «цена доставки положительна» функции «Цена доставки» — доказано индукцией
итог: постусловий и утверждений 1 — доказано 1, проверено только на тестах 0, не доказано 0
docs/examples/guide/ladder-as-match.flang: проверено — доказано 1, проверено только на тестах 0, не доказано 0, ложно 0 (постусловий и утверждений 1); независимая проверка повторила 1 из 1 — код возврата 0
```

«доказано индукцией» means "proved by induction".

In the `если` chain the postcondition "greater than zero" is false: the example
with the typo violates it, and `flang check` answers with the error
`FLANG_EXAMPLE` with `FLANG_PROPERTY` inside.

### The same with a table

If the zone comes from outside as a string (from a request, from a file) and the
list of zones changes, keep it as data — a table. An unknown zone comes back as
the separate variant «Зоны нет» (no such zone), not as zero.

```flang insert docs/examples/guide/ladder-as-table.flang
модуль «Ladder as table»

объект «Тариф»
  зона: строка
  цена: неотрицательное

тип «Цена доставки»
  вариант «Назначена» содержит цена: число
  вариант «Зоны нет» содержит зона: строка

тотальная функция «Тарифы»
  возвращает список «Тариф»
  обеспечивает «тарифов три» (длина результат) равен 3
  [(запись «Тариф» с зона равным "город" и цена равным 300),
    (запись «Тариф» с зона равным "область" и цена равным 500),
    (запись «Тариф» с зона равным "страна" и цена равным 900)]

тотальная функция «Назначить цену»
  принимает зона: строка
  возвращает «Цена доставки»
  пример «по городу»
    дано зона равно "город"
    ожидается вариант «Назначена» с цена равным 300
  пример «опечатка в зоне названа, а не спрятана в ноль»
    дано зона равно "горд"
    ожидается вариант «Зоны нет» с зона равным "горд"
  разбор (отфильтровать («Тарифы») где тариф → тариф.зона равен зона)
    случай пусто
      то вариант «Зоны нет» с зона равным зона
    случай голова и хвост
      то вариант «Назначена» с цена равным голова.цена
```

```text insert output: check docs/examples/guide/ladder-as-table.flang
$ flang check docs/examples/guide/ladder-as-table.flang
модуль «Ladder as table»: функций 2, из них с доказанным завершением 2; типов 2
предупреждений FLANG_DEPRECATED: 1 — смысл этих мест изменится в выпуске, который сменит смысл чисел; код возврата они не меняют; места — с «--explain», заглушить — «--silence FLANG_DEPRECATED»
docs/examples/guide/ladder-as-table.flang: проверено — доказано 1, проверено только на тестах 0, не доказано 0 (постусловий и утверждений 1); замечаний нет
```

### Do not replace `если` with `разбор` over yes and no

The opposite mistake is to write `разбор (condition)` with the cases `да` and
`нет` instead of `если`. The code works, but the kernel stops proving the
postcondition. One function written both ways:

```flang insert docs/examples/guide/two-outcomes.flang
модуль «Two outcomes»

тотальная функция «Не ниже порога»
  принимает число: неотрицательное, порог: неотрицательное
  возвращает число
  обеспечивает «результат не ниже порога» результат не меньше порог
  пример «ниже порога — порог»
    дано число равно 2
    дано порог равно 5
    ожидается 5
  пример «выше порога — само число»
    дано число равно 9
    дано порог равно 5
    ожидается 9
  если число не меньше порог
    то число
    иначе порог
```

```text insert output: check docs/examples/guide/two-outcomes.flang --proof
$ flang check docs/examples/guide/two-outcomes.flang --proof
предупреждений FLANG_DEPRECATED: 1 — смысл этих мест изменится в выпуске, который сменит смысл чисел; код возврата они не меняют; места — с «--explain», заглушить — «--silence FLANG_DEPRECATED»
модуль «Two outcomes»: функций 1, завершение доказано у 1
постусловие «результат не ниже порога» функции «Не ниже порога» — доказано
итог: постусловий и утверждений 1 — доказано 1, проверено только на тестах 0, не доказано 0
docs/examples/guide/two-outcomes.flang: проверено — доказано 1, проверено только на тестах 0, не доказано 0, ложно 0 (постусловий и утверждений 1); независимая проверка повторила 1 из 1 — код возврата 0
```

```flang insert docs/examples/guide/flag-match-unproved.flang
модуль «Flag match unproved»

тотальная функция «Не ниже порога»
  принимает число: неотрицательное, порог: неотрицательное
  возвращает число
  обеспечивает «результат не ниже порога» результат не меньше порог
  пример «ниже порога — порог»
    дано число равно 2
    дано порог равно 5
    ожидается 5
  пример «выше порога — само число»
    дано число равно 9
    дано порог равно 5
    ожидается 9
  разбор (число не меньше порог)
    случай да
      то число
    случай нет
      то порог
```

```text insert output: check docs/examples/guide/flag-match-unproved.flang --proof
$ flang check docs/examples/guide/flag-match-unproved.flang --proof
предупреждений FLANG_DEPRECATED: 1 — смысл этих мест изменится в выпуске, который сменит смысл чисел; код возврата они не меняют; места — с «--explain», заглушить — «--silence FLANG_DEPRECATED»
модуль «Flag match unproved»: функций 1, завершение доказано у 1
постусловие «результат не ниже порога» функции «Не ниже порога» — проверено только на тестах (примеров 2)
итог: постусловий и утверждений 1 — доказано 0, проверено только на тестах 1, не доказано 0
docs/examples/guide/flag-match-unproved.flang: доказано не всё — доказано 0, проверено только на тестах 1, не доказано 0, ложно 0 (постусловий и утверждений 1); независимая проверка повторила 0 из 0 — код возврата 3
подробный отчёт: flang check docs/examples/guide/flag-match-unproved.flang --proof --explain
$ echo $?
3
```

With `если` the postcondition is proved («доказано»). With `разбор` over yes and
no it is checked only on the two examples of the function («проверено только на
тестах»), and the exit code is 3.

A recursion over a number with the exit written as `разбор (предел не больше 0)`
does not pass the check: the error `FLANG_TYPE` on the argument `предел минус 1`.
Only the condition of an `если` narrows the bounds of a number inside its branch.

## The order of work on a function

The order of writing: the signature (`принимает`, `возвращает`), the contract
(`требует`, `обеспечивает`), at least one `пример`, and only then the body.

```mermaid Work on one function
sequenceDiagram
  participant П as Programmer
  participant К as Compiler
  participant Я as Proof kernel
  Note over П: writes in order:<br>signature, contract,<br>example, body
  П->>К: flang check
  К->>К: syntax, types,<br>termination, examples
  alt no errors
    К-->>П: checked, code 0
  else there is an error
    К-->>П: FLANG_…, code 1
  end
  П->>К: flang check --proof
  К->>Я: every postcondition
  alt everything is proved
    Я-->>К: proved
    К-->>П: code 0
  else checked on the examples only
    Я-->>К: checked on the examples only
    К-->>П: code 3
  else not proved
    Я-->>К: not proved
    К-->>П: code 3
  end
  П->>К: flang test
  К-->>П: examples N, passed N
  П->>К: flang run
  alt everything is proved
    К-->>П: the value, code 0
  else something is not proved
    К-->>П: nothing is computed,<br>code 3
  end
```

| Command | When to run it | What it answers |
| --- | --- | --- |
| `flang check file` | after every edit | code 0 — syntax, types, termination and examples are fine; code 1 — an error: a `FLANG_…` code, a line and a column |
| `flang check file --proof` | once you have written `обеспечивает` | for every postcondition — proved or not; code 3 if not everything is proved |
| `flang check file --proof --strict` | in CI | the same, and the `FLANG_NOT_TOTAL` warnings become errors |
| `flang check file --proof --record record` | when the proof must be checked again independently | writes the proof to a file; the separate program `checker` checks it again |
| `flang test file` | when you only need to run the tests | how many examples there are and how many passed |
| `flang run file --function «Name» --args '{…}'` | when you need a value | checks the proofs first; if something is not proved, it computes nothing, code 3. The key `--trust` runs without that check |

All keys and exit codes: [Command reference](cli.html).

### Three results of checking a postcondition

| In the `--proof` output | What it means | Code of `check --proof` | Code of `run` |
| --- | --- | --- | --- |
| «доказано», «доказано индукцией» | proved: true for all inputs | 0 | 0 |
| «проверено только на тестах (примеров N)» | true on the N examples of the function; there is no proof | 3 | 3 |
| «не доказано» | there is neither a proof nor an example | 3 | 3 |

The last line of the report sums up: «проверено» — everything is proved,
«доказано не всё» — at least one postcondition is not proved. The words
«независимая проверка повторила K из N» mean: the program `checker` repeated K of
the N proofs by itself.

Proved — the file `two-outcomes.flang` above:

```text insert output: test docs/examples/guide/two-outcomes.flang
$ flang test docs/examples/guide/two-outcomes.flang
docs/examples/guide/two-outcomes.flang: примеров 2, прошло 2, не прошло 0
```

```text insert output: run docs/examples/guide/two-outcomes.flang --function "Не ниже порога" --args '{"число":2,"порог":5}'
$ flang run docs/examples/guide/two-outcomes.flang --function "Не ниже порога" --args '{"число":2,"порог":5}'
доказано: утверждений 1
5
```

Checked on the examples only — the file `flag-match-unproved.flang` above.
`flang run` does not compute the value:

```text insert output: run docs/examples/guide/flag-match-unproved.flang --function "Не ниже порога" --args '{"число":2,"порог":5}'
$ flang run docs/examples/guide/flag-match-unproved.flang --function "Не ниже порога" --args '{"число":2,"порог":5}'
не доказано: утверждений 1: доказано 0, сетка 1, на веру 0 — запуск только по явному согласию: --trust
недоказанное — поимённо, словами отчёта о доказательствах:
  1. постусловие «результат не ниже порога» функции «Не ниже порога» — сетка 2 значения (примеры функции): нарушений на них нет: проверка прогнала каждый пример и посчитала постусловие на его ответе. Это не доказательство — теоремы при утверждении нет
«сетка» закрывается так: написать при утверждении «теорема … утверждаем … следовательно доказано» либо переписать его условие так, чтобы оно совпало с ветвью тела, — тогда цель сводит правило «разбор цели по условию»
отчёт о доказательствах целиком, с правилами и у доказанных тоже: flang check docs/examples/guide/flag-match-unproved.flang --proof
$ echo $?
3
```

In this message «сетка 2 значения» means "checked on two examples", «на веру»
means "accepted without proof", and «запуск только по явному согласию» means
"runs only with explicit consent".

Not proved — the same postcondition without a single example:

```flang insert docs/examples/guide/promise-without-examples.flang
модуль «Promise without examples»

тотальная функция «Не ниже порога»
  принимает число: неотрицательное, порог: неотрицательное
  возвращает число
  обеспечивает «результат не ниже порога» результат не меньше порог
  разбор (число не меньше порог)
    случай да
      то число
    случай нет
      то порог
```

```text insert output: check docs/examples/guide/promise-without-examples.flang --proof
$ flang check docs/examples/guide/promise-without-examples.flang --proof
предупреждений FLANG_DEPRECATED: 1 — смысл этих мест изменится в выпуске, который сменит смысл чисел; код возврата они не меняют; места — с «--explain», заглушить — «--silence FLANG_DEPRECATED»
модуль «Promise without examples»: функций 1, завершение доказано у 1
постусловие «результат не ниже порога» функции «Не ниже порога» — не доказано
итог: постусловий и утверждений 1 — доказано 0, проверено только на тестах 0, не доказано 1
docs/examples/guide/promise-without-examples.flang: доказано не всё — доказано 0, проверено только на тестах 0, не доказано 1, ложно 0 (постусловий и утверждений 1); независимая проверка повторила 0 из 0 — код возврата 3
подробный отчёт: flang check docs/examples/guide/promise-without-examples.flang --proof --explain
$ echo $?
3
```

## Examples

Run the commands from the repository root. Use `flang check --proof`
for examples with postconditions and `flang check` for the others.

### 1. Match the variants of a type

A `тип` with variants (an enum with data) and `разбор` (match) over it. A
missing variant is the error `FLANG_MATCH_NOT_EXHAUSTIVE`. The kernel proves the
postcondition «углов не больше четырёх» (at most four corners) by going through
the variants of the type.

```flang insert docs/examples/guide/choose-by-variant.flang
модуль «Choose by variant»

тип «Фигура»
  вариант «Круг» содержит радиус: число
  вариант «Прямоугольник» содержит ширина: число, высота: число
  вариант «Треугольник» содержит основание: число, высота: число

тотальная функция «Площадь»
  принимает фигура: «Фигура»
  возвращает число
  пример «прямоугольник два на три»
    дано фигура равно вариант «Прямоугольник» с ширина равным 2 и высота равным 3
    ожидается 6
  пример «треугольник с основанием четыре и высотой три»
    дано фигура равно вариант «Треугольник» с основание равным 4 и высота равным 3
    ожидается 6
  разбор фигура
    случай вариант «Круг» с радиус как радиус
      то 3.14 умножить на радиус умножить на радиус
    случай вариант «Прямоугольник» с ширина как ширина и высота как высота
      то ширина умножить на высота
    случай вариант «Треугольник» с основание как основание и высота как высота
      то основание умножить на высота делить на 2

тотальная функция «Углов»
  принимает фигура: «Фигура»
  возвращает число
  для всех фигура обеспечивает «углов не больше четырёх» результат не больше 4
  пример «у круга углов нет»
    дано фигура равно вариант «Круг» с радиус равным 1
    ожидается 0
  разбор фигура
    случай вариант «Круг» с радиус как радиус
      то 0
    случай вариант «Прямоугольник» с ширина как ширина и высота как высота
      то 4
    случай вариант «Треугольник» с основание как основание и высота как высота
      то 3
```

```text insert output: check docs/examples/guide/choose-by-variant.flang --proof
$ flang check docs/examples/guide/choose-by-variant.flang --proof
предупреждений FLANG_DEPRECATED: 7 — смысл этих мест изменится в выпуске, который сменит смысл чисел; код возврата они не меняют; места — с «--explain», заглушить — «--silence FLANG_DEPRECATED»
модуль «Choose by variant»: функций 2, завершение доказано у 2
постусловие «углов не больше четырёх» функции «Углов» — доказано индукцией
итог: постусловий и утверждений 1 — доказано 1, проверено только на тестах 0, не доказано 0
docs/examples/guide/choose-by-variant.flang: проверено — доказано 1, проверено только на тестах 0, не доказано 0, ложно 0 (постусловий и утверждений 1); независимая проверка повторила 1 из 1 — код возврата 0
```

### 2. Handle a missing value

A type of two variants — «Есть» (some) with data and «Нет» (none) — and
`разбор`. This is an Optional. `ничто` (null) is not used for this: the compiler
does not let you skip the «Нет» branch, but it would let you skip a null check.

```flang insert docs/examples/guide/absent-value.flang
модуль «Absent value»

тип «Скидка»
  вариант «Есть» содержит доля: число
  вариант «Нет»

тотальная функция «Цена со скидкой»
  принимает цена: число, скидка: «Скидка»
  возвращает число
  пример «скидка десять процентов»
    дано цена равно 200
    дано скидка равно вариант «Есть» с доля равным 10
    ожидается 180
  пример «скидки нет — цена прежняя»
    дано цена равно 200
    дано скидка равно вариант «Нет»
    ожидается 200
  разбор скидка
    случай вариант «Есть» с доля как доля
      то цена минус (доля процентов от цена)
    случай «Нет»
      то цена
```

```text insert output: check docs/examples/guide/absent-value.flang
$ flang check docs/examples/guide/absent-value.flang
модуль «Absent value»: функций 1, из них с доказанным завершением 1; типов 1
предупреждений FLANG_DEPRECATED: 3 — смысл этих мест изменится в выпуске, который сменит смысл чисел; код возврата они не меняют; места — с «--explain», заглушить — «--silence FLANG_DEPRECATED»
docs/examples/guide/absent-value.flang: проверено — доказано 0, проверено только на тестах 0, не доказано 0 (постусловий и утверждений 0); замечаний нет
```

### 3. Return an error

A result type with the variants «Успех» (success) and «Отказ» (failure, with a
code and a reason), that is, a Result. flang has no exceptions: an error is an
ordinary returned value, and the caller has to match on it. The check "the
divisor equals 0" is one condition with two outcomes, so it is an `если`.

```flang insert docs/examples/guide/refusal.flang
модуль «Refusal»

тип «Итог»
  вариант «Успех» содержит частное: число
  вариант «Отказ» содержит код: строка, причина: строка

тотальная функция «Поделить»
  принимает делимое: число, делитель: число
  возвращает «Итог»
  пример «шесть на три»
    дано делимое равно 6
    дано делитель равно 3
    ожидается вариант «Успех» с частное равным 2
  пример «на ноль не делят»
    дано делимое равно 6
    дано делитель равно 0
    ожидается вариант «Отказ» с код равным "ДЕЛИТЕЛЬ_НОЛЬ" и причина равным "делитель равен нулю"
  если делитель равен 0
    то вариант «Отказ» с код равным "ДЕЛИТЕЛЬ_НОЛЬ" и причина равным "делитель равен нулю"
    иначе вариант «Успех» с частное равным (делимое делить на делитель)

тотальная функция «Слово итога»
  принимает итог: «Итог»
  возвращает строка
  пример «отказ называет код и причину»
    дано итог равно вариант «Отказ» с код равным "ДЕЛИТЕЛЬ_НОЛЬ" и причина равным "делитель равен нулю"
    ожидается "ДЕЛИТЕЛЬ_НОЛЬ: делитель равен нулю"
  пример «успех называет частное»
    дано итог равно вариант «Успех» с частное равным 2
    ожидается "2"
  разбор итог
    случай вариант «Успех» с частное как частное
      то к строке частное
    случай вариант «Отказ» с код как код и причина как причина
      то соединить [код, ": ", причина] по ""
```

```text insert output: check docs/examples/guide/refusal.flang
$ flang check docs/examples/guide/refusal.flang
модуль «Refusal»: функций 2, из них с доказанным завершением 2; типов 1
предупреждений FLANG_DEPRECATED: 3 — смысл этих мест изменится в выпуске, который сменит смысл чисел; код возврата они не меняют; места — с «--explain», заглушить — «--silence FLANG_DEPRECATED»
docs/examples/guide/refusal.flang: проверено — доказано 0, проверено только на тестах 0, не доказано 0 (постусловий и утверждений 0); замечаний нет
```

### 4. Parse a number from a string

`к числу или беда` (to number or failure) and `разбор` over its result. On a bad
string the form does not stop execution; it returns one of two variants:
«Разобрано» (parsed) with the number or «Не разобрано» (not parsed) with the
reason as text.

```flang insert docs/examples/guide/parse-number.flang
модуль «Parse number»

тип «Прочитанное»
  вариант «Число» содержит значение: число
  вариант «Не число» содержит причина: строка

тотальная функция «Прочитать число»
  принимает текст: строка
  возвращает «Прочитанное»
  пример «цифры становятся числом»
    дано текст равно "42"
    ожидается вариант «Число» с значение равным 42
  пример «слово числом не становится, и причина названа»
    дано текст равно "сорок два"
    ожидается вариант «Не число» с причина равным "«к числу»: строка \"сорок два\" не является числом"
  разбор (к числу или беда текст)
    случай вариант «Разобрано» с значение как значение
      то вариант «Число» с значение равным значение
    случай вариант «Не разобрано» с код как код и сообщение как сообщение
      то вариант «Не число» с причина равным сообщение
```

```text insert output: check docs/examples/guide/parse-number.flang
$ flang check docs/examples/guide/parse-number.flang
модуль «Parse number»: функций 1, из них с доказанным завершением 1; типов 2
предупреждений FLANG_DEPRECATED: 1 — смысл этих мест изменится в выпуске, который сменит смысл чисел; код возврата они не меняют; места — с «--explain», заглушить — «--silence FLANG_DEPRECATED»
docs/examples/guide/parse-number.flang: проверено — доказано 0, проверено только на тестах 0, не доказано 0 (постусловий и утверждений 0); замечаний нет
```

### 5. Handle errors across several calls

Every step returns a Result, and the next step matches on it with `разбор`. The
error of the first failed step reaches the end of the chain without `если` and
without exceptions. The `?` operator in Rust does the same; here it is written
out.

```flang insert docs/examples/guide/chain-of-steps.flang
модуль «Chain of steps»

тип «Шаг»
  вариант «Есть» содержит значение: число
  вариант «Нет» содержит причина: строка

объект «Позиция»
  номер: число
  цена: число

тотальная функция «Каталог»
  возвращает список «Позиция»
  обеспечивает «позиций две» (длина результат) равен 2
  [(запись «Позиция» с номер равным 1 и цена равным 500), (запись «Позиция» с номер равным 2 и цена равным 100)]

тотальная функция «Цена позиции»
  принимает номер: число
  возвращает «Шаг»
  пример «первая позиция стоит пятьсот»
    дано номер равно 1
    ожидается вариант «Есть» с значение равным 500
  пример «третьей позиции нет»
    дано номер равно 3
    ожидается вариант «Нет» с причина равным "позиции нет в каталоге"
  разбор (отфильтровать («Каталог») где позиция → позиция.номер равен номер)
    случай пусто
      то вариант «Нет» с причина равным "позиции нет в каталоге"
    случай голова и хвост
      то вариант «Есть» с значение равным голова.цена

тотальная функция «Скидка по цене»
  принимает цена: число
  возвращает «Шаг»
  пример «дешёвому товару скидки нет»
    дано цена равно 100
    ожидается вариант «Нет» с причина равным "цена ниже порога скидки"
  если цена не меньше 400
    то вариант «Есть» с значение равным (цена делить на 10)
    иначе вариант «Нет» с причина равным "цена ниже порога скидки"

тотальная функция «Цена за вычетом»
  принимает цена: число, скидка: «Шаг»
  возвращает «Шаг»
  пример «скидка вычтена»
    дано цена равно 500
    дано скидка равно вариант «Есть» с значение равным 50
    ожидается вариант «Есть» с значение равным 450
  разбор скидка
    случай вариант «Есть» с значение как вычет
      то вариант «Есть» с значение равным (цена минус вычет)
    случай вариант «Нет» с причина как причина
      то вариант «Нет» с причина равным причина

тотальная функция «Итог со скидкой»
  принимает номер: число
  возвращает «Шаг»
  пример «по первой позиции скидка есть»
    дано номер равно 1
    ожидается вариант «Есть» с значение равным 450
  пример «у дешёвой позиции причина отказа доехала до итога»
    дано номер равно 2
    ожидается вариант «Нет» с причина равным "цена ниже порога скидки"
  пример «позиции нет, и дальше первого шага дело не пошло»
    дано номер равно 3
    ожидается вариант «Нет» с причина равным "позиции нет в каталоге"
  разбор («Цена позиции» от номер)
    случай вариант «Есть» с значение как цена
      то «Цена за вычетом» от цена и («Скидка по цене» от цена)
    случай вариант «Нет» с причина как причина
      то вариант «Нет» с причина равным причина
```

```text insert output: check docs/examples/guide/chain-of-steps.flang --proof
$ flang check docs/examples/guide/chain-of-steps.flang --proof
предупреждений FLANG_DEPRECATED: 7 — смысл этих мест изменится в выпуске, который сменит смысл чисел; код возврата они не меняют; места — с «--explain», заглушить — «--silence FLANG_DEPRECATED»
модуль «Chain of steps»: функций 5, завершение доказано у 5
постусловие «позиций две» функции «Каталог» — доказано
итог: постусловий и утверждений 1 — доказано 1, проверено только на тестах 0, не доказано 0
docs/examples/guide/chain-of-steps.flang: проверено — доказано 1, проверено только на тестах 0, не доказано 0, ложно 0 (постусловий и утверждений 1); независимая проверка повторила 1 из 1 — код возврата 0
```

### 6. Stop a list traversal early

Recursion with `разбор` over the list. The case `пусто` (empty) is the exit; the
case `голова и хвост` (head and tail) handles the head and calls itself on the
tail. It replaces a loop with `break`. Termination is proved without a measure:
the tail is shorter than the list.

```flang insert docs/examples/guide/walk-list.flang
модуль «Walk list»

тотальная функция «После черты»
  принимает строки: список строки
  возвращает список строки
  для всех строки обеспечивает «остаток не длиннее целого» (длина результат) не больше (длина строки)
  пример «шапка и черта отброшены»
    дано строки равно ["шапка", "---", "тело", "ещё"]
    ожидается ["тело", "ещё"]
  пример «черты нет — не осталось ничего»
    дано строки равно ["шапка", "тело"]
    ожидается []
  разбор строки
    случай пусто
      то []
    случай голова и хвост
      то если голова равен "---"
        то хвост
        иначе «После черты» от хвост
```

```text insert output: check docs/examples/guide/walk-list.flang --proof
$ flang check docs/examples/guide/walk-list.flang --proof
модуль «Walk list»: функций 1, завершение доказано у 1
постусловие «остаток не длиннее целого» функции «После черты» — доказано индукцией
итог: постусловий и утверждений 1 — доказано 1, проверено только на тестах 0, не доказано 0
docs/examples/guide/walk-list.flang: проверено — доказано 1, проверено только на тестах 0, не доказано 0, ложно 0 (постусловий и утверждений 1); независимая проверка повторила 0 из 1 — код возврата 0
```

### 7. Traverse a tree

`разбор` over the variants of a node and recursive calls on its parts. A part of
a tree is smaller than the tree, so `убывает` (decreases) is not written.

```flang insert docs/examples/guide/walk-tree.flang
модуль «Walk tree»

тип «Дерево»
  вариант «Лист»
  вариант «Узел» содержит значение: число, левое: «Дерево», правое: «Дерево»

тотальная функция «Узлов»
  принимает дерево: «Дерево»
  возвращает число
  для всех дерево обеспечивает «узлов не меньше нуля» результат не меньше 0
  пример «в листе узлов нет»
    дано дерево равно вариант «Лист»
    ожидается 0
  пример «корень с одним потомком»
    дано дерево равно вариант «Узел» с значение равным 1 и левое равным (вариант «Узел» с значение равным 2 и
        левое равным (вариант «Лист») и правое равным (вариант «Лист»)) и правое равным (вариант «Лист»)
    ожидается 2
  разбор дерево
    случай «Лист»
      то 0
    случай вариант «Узел» с левое как левое и правое как правое
      то 1 плюс («Узлов» от левое) плюс («Узлов» от правое)
```

```text insert output: check docs/examples/guide/walk-tree.flang --proof
$ flang check docs/examples/guide/walk-tree.flang --proof
предупреждений FLANG_DEPRECATED: 2 — смысл этих мест изменится в выпуске, который сменит смысл чисел; код возврата они не меняют; места — с «--explain», заглушить — «--silence FLANG_DEPRECATED»
модуль «Walk tree»: функций 1, завершение доказано у 1
постусловие «узлов не меньше нуля» функции «Узлов» — доказано индукцией
итог: постусловий и утверждений 1 — доказано 1, проверено только на тестах 0, не доказано 0
docs/examples/guide/walk-tree.flang: проверено — доказано 1, проверено только на тестах 0, не доказано 0, ложно 0 (постусловий и утверждений 1); независимая проверка повторила 1 из 1 — код возврата 0
```

### 8. Compute a total over a list

`свёртка` (fold, reduce). The list is finite and there is one pass, so
termination needs no proof.

```flang insert docs/examples/guide/fold-total.flang
модуль «Fold total»

тотальная функция «Сумма длин»
  принимает слова: список строки
  возвращает число
  для всех слова обеспечивает «сумма длин не отрицательна» результат не меньше 0
  пример «три слова»
    дано слова равно ["раз", "дважды", "трижды"]
    ожидается 15
  пример «пустой список даёт ноль»
    дано слова равно []
    ожидается 0
  свёртка слова начиная с 0 как итог и слово → итог плюс (длина слово)
```

```text insert output: check docs/examples/guide/fold-total.flang --proof
$ flang check docs/examples/guide/fold-total.flang --proof
предупреждений FLANG_DEPRECATED: 1 — смысл этих мест изменится в выпуске, который сменит смысл чисел; код возврата они не меняют; места — с «--explain», заглушить — «--silence FLANG_DEPRECATED»
модуль «Fold total»: функций 1, завершение доказано у 1
постусловие «сумма длин не отрицательна» функции «Сумма длин» — доказано
итог: постусловий и утверждений 1 — доказано 1, проверено только на тестах 0, не доказано 0
docs/examples/guide/fold-total.flang: проверено — доказано 1, проверено только на тестах 0, не доказано 0, ложно 0 (постусловий и утверждений 1); независимая проверка повторила 1 из 1 — код возврата 0
```

### 9. Compute two totals in one pass

A `свёртка` whose accumulator is a record with two fields. The step is a
separate function with its own example. The step returns a new accumulator;
there are no mutable variables.

```flang insert docs/examples/guide/fold-record.flang
модуль «Fold record»

объект «Сводка»
  сумма: число
  штук: число

тотальная функция «Шаг сводки»
  принимает сводка: «Сводка», цена: число
  возвращает «Сводка»
  пример «к пустой сводке прибавлена одна цена»
    дано сводка равно запись «Сводка» с сумма равным 0 и штук равным 0
    дано цена равно 30
    ожидается запись «Сводка» с сумма равным 30 и штук равным 1
  запись «Сводка» с сумма равным (сводка.сумма плюс цена) и штук равным (сводка.штук плюс 1)

тотальная функция «Сводка цен»
  принимает цены: список числа
  возвращает «Сводка»
  пример «три цены»
    дано цены равно [30, 50, 20]
    ожидается запись «Сводка» с сумма равным 100 и штук равным 3
  свёртка цены начиная с (запись «Сводка» с сумма равным 0 и
      штук равным 0) как сводка и цена → «Шаг сводки» от сводка и цена
```

```text insert output: check docs/examples/guide/fold-record.flang
$ flang check docs/examples/guide/fold-record.flang
модуль «Fold record»: функций 2, из них с доказанным завершением 2; типов 1
предупреждений FLANG_DEPRECATED: 4 — смысл этих мест изменится в выпуске, который сменит смысл чисел; код возврата они не меняют; места — с «--explain», заглушить — «--silence FLANG_DEPRECATED»
docs/examples/guide/fold-record.flang: проверено — доказано 0, проверено только на тестах 0, не доказано 0 (постусловий и утверждений 0); замечаний нет
```

### 10. Transform each item

`отобразить` (map). The kernel proves the postcondition about the length of the
result by itself.

```flang insert docs/examples/guide/map-each.flang
модуль «Map each»

тотальная функция «Длины слов»
  принимает слова: список строки
  возвращает список числа
  обеспечивает «длин столько же, сколько слов» (длина результат) равен (длина слова)
  пример «три слова»
    дано слова равно ["раз", "дважды", "трижды"]
    ожидается [3, 6, 6]
  отобразить слова как слово → длина слово
```

```text insert output: check docs/examples/guide/map-each.flang --proof
$ flang check docs/examples/guide/map-each.flang --proof
предупреждений FLANG_DEPRECATED: 1 — смысл этих мест изменится в выпуске, который сменит смысл чисел; код возврата они не меняют; места — с «--explain», заглушить — «--silence FLANG_DEPRECATED»
модуль «Map each»: функций 1, завершение доказано у 1
постусловие «длин столько же, сколько слов» функции «Длины слов» — доказано
итог: постусловий и утверждений 1 — доказано 1, проверено только на тестах 0, не доказано 0
docs/examples/guide/map-each.flang: проверено — доказано 1, проверено только на тестах 0, не доказано 0, ложно 0 (постусловий и утверждений 1); независимая проверка повторила 1 из 1 — код возврата 0
```

### 11. Filter items by a condition

`отфильтровать` (filter).

```flang insert docs/examples/guide/keep-matching.flang
модуль «Keep matching»

тотальная функция «Положительные»
  принимает числа: список числа
  возвращает список числа
  обеспечивает «отбор список не удлиняет» (длина результат) не больше (длина числа)
  пример «минусы и ноль выброшены»
    дано числа равно [3, -1, 0, 7]
    ожидается [3, 7]
  отфильтровать числа где число → число больше 0
```

```text insert output: check docs/examples/guide/keep-matching.flang --proof
$ flang check docs/examples/guide/keep-matching.flang --proof
предупреждений FLANG_DEPRECATED: 2 — смысл этих мест изменится в выпуске, который сменит смысл чисел; код возврата они не меняют; места — с «--explain», заглушить — «--silence FLANG_DEPRECATED»
модуль «Keep matching»: функций 1, завершение доказано у 1
постусловие «отбор список не удлиняет» функции «Положительные» — доказано
итог: постусловий и утверждений 1 — доказано 1, проверено только на тестах 0, не доказано 0
docs/examples/guide/keep-matching.flang: проверено — доказано 1, проверено только на тестах 0, не доказано 0, ложно 0 (постусловий и утверждений 1); независимая проверка повторила 1 из 1 — код возврата 0
```

### 12. Find the first matching item

`отфильтровать`, then `разбор` over the result: `пусто` means nothing was found,
`голова и хвост` means the head is the first item that fits. "Not found" is a
separate variant of the result, not `-1` and not null.

```flang insert docs/examples/guide/find-first.flang
модуль «Find first»

тип «Находка»
  вариант «Нашлось» содержит слово: строка
  вариант «Не нашлось»

тотальная функция «Первое длинное»
  принимает слова: список строки, порог: неотрицательное
  возвращает «Находка»
  пример «первое слово длиннее трёх букв»
    дано слова равно ["раз", "дважды", "трижды"]
    дано порог равно 3
    ожидается вариант «Нашлось» с слово равным "дважды"
  пример «длинных слов нет»
    дано слова равно ["раз", "два"]
    дано порог равно 3
    ожидается вариант «Не нашлось»
  разбор (отфильтровать слова где слово → (длина слово) больше порог)
    случай пусто
      то вариант «Не нашлось»
    случай голова и хвост
      то вариант «Нашлось» с слово равным голова
```

```text insert output: check docs/examples/guide/find-first.flang
$ flang check docs/examples/guide/find-first.flang
модуль «Find first»: функций 1, из них с доказанным завершением 1; типов 1
docs/examples/guide/find-first.flang: проверено — доказано 0, проверено только на тестах 0, не доказано 0 (постусловий и утверждений 0); замечаний нет
```

### 13. Look up a value by key

A table of records (a list of "key and value" objects), `отфильтровать` by the
key and `разбор` over the result. A new key adds a row of data; no further
`иначе если` is needed in the code.

```flang insert docs/examples/guide/lookup-table.flang
модуль «Lookup table»

объект «Строка таблицы»
  код: строка
  слово: строка

тип «Находка»
  вариант «Нашлось» содержит слово: строка
  вариант «Не нашлось» содержит код: строка

тотальная функция «Таблица кодов»
  возвращает список «Строка таблицы»
  обеспечивает «строк четыре» (длина результат) равен 4
  [(запись «Строка таблицы» с код равным "200" и слово равным "готово"),
    (запись «Строка таблицы» с код равным "404" и слово равным "не найдено"),
    (запись «Строка таблицы» с код равным "409" и слово равным "занято"),
    (запись «Строка таблицы» с код равным "500" и слово равным "сбой службы")]

тотальная функция «Слово кода»
  принимает код: строка
  возвращает «Находка»
  пример «код из таблицы»
    дано код равно "404"
    ожидается вариант «Нашлось» с слово равным "не найдено"
  пример «кода в таблице нет»
    дано код равно "418"
    ожидается вариант «Не нашлось» с код равным "418"
  разбор (отфильтровать («Таблица кодов») где строчка → строчка.код равен код)
    случай пусто
      то вариант «Не нашлось» с код равным код
    случай голова и хвост
      то вариант «Нашлось» с слово равным голова.слово
```

```text insert output: check docs/examples/guide/lookup-table.flang --proof
$ flang check docs/examples/guide/lookup-table.flang --proof
модуль «Lookup table»: функций 2, завершение доказано у 2
постусловие «строк четыре» функции «Таблица кодов» — доказано
итог: постусловий и утверждений 1 — доказано 1, проверено только на тестах 0, не доказано 0
docs/examples/guide/lookup-table.flang: проверено — доказано 1, проверено только на тестах 0, не доказано 0, ложно 0 (постусловий и утверждений 1); независимая проверка повторила 1 из 1 — код возврата 0
```

### 14. Check several conditions

A list of rules. Every rule is a variant of a type, checking one rule is a
`разбор`, checking all of them is an `отфильтровать`. The result holds all the
violated rules at once, not only the first.

```flang insert docs/examples/guide/rule-list.flang
модуль «Rule list»

тип «Правило»
  вариант «Не короче» содержит знаков: неотрицательное
  вариант «Содержит» содержит кусок: строка
  вариант «Не начинается с» содержит начало: строка

тотальная функция «Правило выполнено»
  принимает требование: «Правило», пароль: строка
  возвращает признак
  пример «короткий пароль не проходит по длине»
    дано требование равно вариант «Не короче» с знаков равным 8
    дано пароль равно "кот"
    ожидается нет
  пример «цифра на месте»
    дано требование равно вариант «Содержит» с кусок равным "7"
    дано пароль равно "кот7"
    ожидается да
  разбор требование
    случай вариант «Не короче» с знаков как знаков
      то (длина пароль) не меньше знаков
    случай вариант «Содержит» с кусок как кусок
      то пароль содержит кусок
    случай вариант «Не начинается с» с начало как начало
      то не (пароль начинается с начало)

тотальная функция «Слово правила»
  принимает требование: «Правило»
  возвращает строка
  пример «правило о длине называет число»
    дано требование равно вариант «Не короче» с знаков равным 8
    ожидается "короче 8 знаков"
  разбор требование
    случай вариант «Не короче» с знаков как знаков
      то соединить ["короче ", (к строке знаков), " знаков"] по ""
    случай вариант «Содержит» с кусок как кусок
      то соединить ["нет «", кусок, "»"] по ""
    случай вариант «Не начинается с» с начало как начало
      то соединить ["начинается с «", начало, "»"] по ""

тотальная функция «Правила пароля»
  возвращает список «Правило»
  обеспечивает «правил три» (длина результат) равен 3
  [(вариант «Не короче» с знаков равным 8), (вариант «Содержит» с кусок равным "7"),
    (вариант «Не начинается с» с начало равным "пароль")]

тотальная функция «Нарушенные правила»
  принимает правила: список «Правило», пароль: строка
  возвращает список «Правило»
  обеспечивает «нарушенных не больше, чем правил» (длина результат) не больше (длина правила)
  пример «годный пароль не нарушает ничего»
    дано правила равно [(вариант «Не короче» с знаков равным 8), (вариант «Содержит» с кусок равным "7")]
    дано пароль равно "длинный кот 7"
    ожидается []
  отфильтровать правила где требование → не («Правило выполнено» от требование и пароль)

тотальная функция «Замечания к паролю»
  принимает пароль: строка
  возвращает список строки
  обеспечивает «замечаний столько же, сколько нарушенных правил» (длина результат) равен (длина («Нарушенные правила» от («Правила пароля») и пароль))
  пример «годный пароль замечаний не получает»
    дано пароль равно "длинный кот 7"
    ожидается []
  пример «у короткого пароля без цифры два замечания»
    дано пароль равно "кот"
    ожидается ["короче 8 знаков", "нет «7»"]
  отобразить («Нарушенные правила» от («Правила пароля») и пароль) как требование → «Слово правила» от требование
```

```text insert output: check docs/examples/guide/rule-list.flang --proof
$ flang check docs/examples/guide/rule-list.flang --proof
модуль «Rule list»: функций 5, завершение доказано у 5
постусловие «правил три» функции «Правила пароля» — доказано
постусловие «нарушенных не больше, чем правил» функции «Нарушенные правила» — доказано
постусловие «замечаний столько же, сколько нарушенных правил» функции «Замечания к паролю» — доказано
итог: постусловий и утверждений 3 — доказано 3, проверено только на тестах 0, не доказано 0
docs/examples/guide/rule-list.flang: проверено — доказано 3, проверено только на тестах 0, не доказано 0, ложно 0 (постусловий и утверждений 3); независимая проверка повторила 2 из 3 — код возврата 0
```

### 15. Choose between two values

`если … то … иначе`. The kernel proves the postcondition by taking both
branches apart. The file and its output are `two-outcomes.flang` in the section
"Do not replace `если` with `разбор` over yes and no" above.

### 16. Repeat an operation N times

Recursion over a number of type `неотрицательное` (nat): every call lowers the
counter by 1, and the exit is an `если`. It replaces a `for` loop. The kernel
derives termination from the step "minus 1" and proves the postcondition by
induction. The exit is written with `если`: only its condition narrows the
bounds of the counter.

```flang insert docs/examples/guide/count-down.flang
модуль «Count down»

тотальная функция «Сумма до»
  принимает предел: неотрицательное
  возвращает число
  для всех предел обеспечивает «сумма до неотрицательна» результат не меньше 0
  пример «до нуля — ноль»
    дано предел равно 0
    ожидается 0
  пример «до трёх — шесть»
    дано предел равно 3
    ожидается 6
  если предел не больше 0
    то 0
    иначе предел плюс («Сумма до» от (предел минус 1))
```

```text insert output: check docs/examples/guide/count-down.flang --proof
$ flang check docs/examples/guide/count-down.flang --proof
предупреждений FLANG_DEPRECATED: 1 — смысл этих мест изменится в выпуске, который сменит смысл чисел; код возврата они не меняют; места — с «--explain», заглушить — «--silence FLANG_DEPRECATED»
модуль «Count down»: функций 1, завершение доказано у 1
постусловие «сумма до неотрицательна» функции «Сумма до» — доказано индукцией
итог: постусловий и утверждений 1 — доказано 1, проверено только на тестах 0, не доказано 0
docs/examples/guide/count-down.flang: проверено — доказано 1, проверено только на тестах 0, не доказано 0, ложно 0 (постусловий и утверждений 1); независимая проверка повторила 1 из 1 — код возврата 0
```

### 17. Name an intermediate result

`пусть` (`const`). The name gets its value once and cannot be reassigned.

```flang insert docs/examples/guide/bind-name.flang
модуль «Bind name»

объект «Позиция»
  цена: число
  количество: число

тотальная функция «Стоимость позиции»
  принимает позиция: «Позиция»
  возвращает число
  пример «две штуки по триста с налогом десять процентов»
    дано позиция равно запись «Позиция» с цена равным 300 и количество равным 2
    ожидается 660
  пусть чистое равно позиция.цена умножить на позиция.количество
  пусть налог равно 10 процентов от чистое
  чистое плюс налог
```

```text insert output: check docs/examples/guide/bind-name.flang
$ flang check docs/examples/guide/bind-name.flang
модуль «Bind name»: функций 1, из них с доказанным завершением 1; типов 1
предупреждений FLANG_DEPRECATED: 3 — смысл этих мест изменится в выпуске, который сменит смысл чисел; код возврата они не меняют; места — с «--explain», заглушить — «--silence FLANG_DEPRECATED»
docs/examples/guide/bind-name.flang: проверено — доказано 0, проверено только на тестах 0, не доказано 0 (постусловий и утверждений 0); замечаний нет
```

### 18. Update a record field

Build a new record with the changed field. Values are immutable; a field does
not change in place. That the other fields stayed the same is written in
`обеспечивает` and proved.

```flang insert docs/examples/guide/build-record.flang
модуль «Build record»

объект «Позиция»
  «название»: строка
  «цена»: число

тотальная функция «С новой ценой»
  принимает позиция: «Позиция», цена: число
  возвращает «Позиция»
  обеспечивает «название не тронуто» результат.«название» равен позиция.«название»
  пример «болт подорожал»
    дано позиция равно запись «Позиция» с «название» равным "болт" и «цена» равным 30
    дано цена равно 35
    ожидается запись «Позиция» с «название» равным "болт" и «цена» равным 35
  запись «Позиция» с «название» равным позиция.«название» и «цена» равным цена
```

```text insert output: check docs/examples/guide/build-record.flang --proof
$ flang check docs/examples/guide/build-record.flang --proof
предупреждений FLANG_DEPRECATED: 2 — смысл этих мест изменится в выпуске, который сменит смысл чисел; код возврата они не меняют; места — с «--explain», заглушить — «--silence FLANG_DEPRECATED»
модуль «Build record»: функций 1, завершение доказано у 1
постусловие «название не тронуто» функции «С новой ценой» — доказано
итог: постусловий и утверждений 1 — доказано 1, проверено только на тестах 0, не доказано 0
docs/examples/guide/build-record.flang: проверено — доказано 1, проверено только на тестах 0, не доказано 0, ложно 0 (постусловий и утверждений 1); независимая проверка повторила 1 из 1 — код возврата 0
```

### 19. Split a string into words

`разделить … по …` (split). In the example an `отфильтровать` after it keeps the
words longer than three letters.

```flang insert docs/examples/guide/split-text.flang
модуль «Split text»

тотальная функция «Длинные слова»
  принимает текст: строка
  возвращает список строки
  обеспечивает «слов не больше, чем кусков» (длина результат) не больше (длина (разделить текст по " "))
  пример «короткое слово выброшено»
    дано текст равно "раз дважды трижды"
    ожидается ["дважды", "трижды"]
  отфильтровать (разделить текст по " ") где слово → (длина слово) больше 3
```

```text insert output: check docs/examples/guide/split-text.flang --proof
$ flang check docs/examples/guide/split-text.flang --proof
модуль «Split text»: функций 1, завершение доказано у 1
постусловие «слов не больше, чем кусков» функции «Длинные слова» — доказано
итог: постусловий и утверждений 1 — доказано 1, проверено только на тестах 0, не доказано 0
docs/examples/guide/split-text.flang: проверено — доказано 1, проверено только на тестах 0, не доказано 0, ложно 0 (постусловий и утверждений 1); независимая проверка повторила 0 из 1 — код возврата 0
```

### 20. Calculate a monetary amount in hundredths

The type `сотых` (hundredths) for the amount on input. The amount is stored as
an integer count of cents, so there are no rounding errors of the float kind.

```flang insert docs/examples/guide/exact-money.flang
модуль «Exact money»

тотальная функция «Копейки заказа»
  принимает цена: сотых, штук: неотрицательное
  возвращает число
  пример «три по 19.99»
    дано цена равно 1999
    дано штук равно 3
    ожидается 5997
  цена умножить на штук
```

```text insert output: check docs/examples/guide/exact-money.flang
$ flang check docs/examples/guide/exact-money.flang
модуль «Exact money»: функций 1, из них с доказанным завершением 1; типов 0
предупреждений FLANG_DEPRECATED: 1 — смысл этих мест изменится в выпуске, который сменит смысл чисел; код возврата они не меняют; места — с «--explain», заглушить — «--silence FLANG_DEPRECATED»
docs/examples/guide/exact-money.flang: проверено — доказано 0, проверено только на тестах 0, не доказано 0 (постусловий и утверждений 0); замечаний нет
```

### 21. Pass a function as an argument

`функция «Имя»` is a reference to a declared function. Some arguments can be
fixed in advance by name: `функция «Прибавить» с слагаемое равным 10`. There are
no anonymous function values: only a declared function can be passed.

```flang insert docs/examples/guide/function-value.flang
модуль «Function value»

тотальная функция «Удвоить»
  принимает число: число
  возвращает число
  число умножить на 2

тотальная функция «Прибавить»
  принимает слагаемое: число, число: число
  возвращает число
  слагаемое плюс число

тотальная функция «Применить дважды»
  принимает действие: функция из числа в число, число: число
  возвращает число
  действие от (действие от число)

тотальная функция «Пятёрка удвоена дважды»
  возвращает число
  пример «пять, десять, двадцать»
    ожидается 20
  «Применить дважды» от функция «Удвоить» и 5

тотальная функция «Десятка прибавлена дважды»
  возвращает число
  пример «пять, пятнадцать, двадцать пять»
    ожидается 25
  «Применить дважды» от (функция «Прибавить» с слагаемое равным 10) и 5
```

```text insert output: check docs/examples/guide/function-value.flang
$ flang check docs/examples/guide/function-value.flang
модуль «Function value»: функций 5, из них с доказанным завершением 5; типов 0
предупреждений FLANG_DEPRECATED: 9 — смысл этих мест изменится в выпуске, который сменит смысл чисел; код возврата они не меняют; места — с «--explain», заглушить — «--silence FLANG_DEPRECATED»
docs/examples/guide/function-value.flang: проверено — доказано 0, проверено только на тестах 0, не доказано 0 (постусловий и утверждений 0); замечаний нет
```

### 22. Specify a property of each result item

`обеспечивает … для всех … из результат:` is a postcondition about every item of
the resulting list. No `теорема` is needed: the kernel proves both
postconditions by itself.

```flang insert docs/examples/guide/promise.flang
модуль «Promise»

тотальная функция «Только положительные»
  принимает числа: список числа
  возвращает список числа
  обеспечивает «все положительны» для всех число из результат: число больше 0
  обеспечивает «отбор список не удлиняет» (длина результат) не больше (длина числа)
  пример «ноль и минус выброшены»
    дано числа равно [3, 0, -2, 5]
    ожидается [3, 5]
  отфильтровать числа где число → число больше 0
```

```text insert output: check docs/examples/guide/promise.flang --proof
$ flang check docs/examples/guide/promise.flang --proof
предупреждений FLANG_DEPRECATED: 3 — смысл этих мест изменится в выпуске, который сменит смысл чисел; код возврата они не меняют; места — с «--explain», заглушить — «--silence FLANG_DEPRECATED»
модуль «Promise»: функций 1, завершение доказано у 1
постусловие «все положительны» функции «Только положительные» — доказано
постусловие «отбор список не удлиняет» функции «Только положительные» — доказано
итог: постусловий и утверждений 2 — доказано 2, проверено только на тестах 0, не доказано 0
docs/examples/guide/promise.flang: проверено — доказано 2, проверено только на тестах 0, не доказано 0, ложно 0 (постусловий и утверждений 2); независимая проверка повторила 2 из 2 — код возврата 0
```

### 23. Restrict the inputs

`требует` is a precondition. The caller must make it true: in the example the
second function calls the first, and the kernel proved both postconditions.

```flang insert docs/examples/guide/precondition.flang
модуль «Precondition»

тотальная функция «Цена со скидкой»
  принимает цена: неотрицательное, скидка: неотрицательное
  возвращает число
  требует «скидка не больше цены» скидка не больше цена
  обеспечивает «цена не ушла в минус» результат не меньше 0
  пример «сто минус тридцать»
    дано цена равно 100
    дано скидка равно 30
    ожидается 70
  цена минус скидка

тотальная функция «Цена без скидки»
  принимает цена: неотрицательное
  возвращает число
  обеспечивает «цена без скидки не ушла в минус» результат не меньше 0
  пример «скидка ноль цену не меняет»
    дано цена равно 100
    ожидается 100
  «Цена со скидкой» от цена и 0
```

```text insert output: check docs/examples/guide/precondition.flang --proof
$ flang check docs/examples/guide/precondition.flang --proof
предупреждений FLANG_DEPRECATED: 2 — смысл этих мест изменится в выпуске, который сменит смысл чисел; код возврата они не меняют; места — с «--explain», заглушить — «--silence FLANG_DEPRECATED»
модуль «Precondition»: функций 2, завершение доказано у 2
постусловие «цена не ушла в минус» функции «Цена со скидкой» — доказано
постусловие «цена без скидки не ушла в минус» функции «Цена без скидки» — доказано
итог: постусловий и утверждений 2 — доказано 2, проверено только на тестах 0, не доказано 0
docs/examples/guide/precondition.flang: проверено — доказано 2, проверено только на тестах 0, не доказано 0, ложно 0 (постусловий и утверждений 2); независимая проверка повторила 2 из 2 — код возврата 0
```

### 24. Write a proof by hand

A `теорема` with `индукция по` is a proof you write yourself. The induction goes
over the variants of your type; `убывает` is not needed.

```flang insert docs/examples/guide/theorem.flang
модуль «Theorem»

тип «Счёт»
  вариант «Ноль»
  вариант «Следующий» содержит прежний: «Счёт»

тотальная функция «К числу»
  принимает счёт: «Счёт»
  возвращает число
  пример «ноль есть ноль»
    дано счёт равно вариант «Ноль»
    ожидается 0
  пример «два шага от нуля»
    дано счёт равно вариант «Следующий» с прежний равным (вариант «Следующий» с прежний равным (вариант «Ноль»))
    ожидается 2
  разбор счёт
    случай вариант «Ноль»
      то 0
    случай вариант «Следующий» с прежний как прежний
      то («К числу» от прежний) плюс 1

утверждение «шаг растит счёт на один»
  для всех счёт: «Счёт»
  утверждаем («К числу» от (вариант «Следующий» с прежний равным счёт)) равно ((«К числу» от счёт) плюс 1)

теорема «шаг растит счёт на один»
  дано счёт: «Счёт»
  утверждаем («К числу» от (вариант «Следующий» с прежний равным счёт)) равно ((«К числу» от счёт) плюс 1)
  индукция по счёт
    случай вариант «Следующий» с прежний как прежний
      то по предположению
  следовательно доказано
```

```text insert output: check docs/examples/guide/theorem.flang --proof
$ flang check docs/examples/guide/theorem.flang --proof
предупреждений FLANG_DEPRECATED: 1 — смысл этих мест изменится в выпуске, который сменит смысл чисел; код возврата они не меняют; места — с «--explain», заглушить — «--silence FLANG_DEPRECATED»
модуль «Theorem»: функций 1, завершение доказано у 1
утверждение «шаг растит счёт на один» — доказано индукцией
итог: постусловий и утверждений 1 — доказано 1, проверено только на тестах 0, не доказано 0
docs/examples/guide/theorem.flang: проверено — доказано 1, проверено только на тестах 0, не доказано 0, ложно 0 (постусловий и утверждений 1); независимая проверка повторила 1 из 1 — код возврата 0
```

### 25. Declare a standalone claim

An `утверждение` is a condition written apart from a function. The kernel proves
it exactly like `обеспечивает`.

```flang insert docs/examples/guide/statement.flang
модуль «Statement»

утверждение «длина пустого списка нулевая»
  утверждаем (длина пустой список) равен 0

утверждение «ноль нейтрален при сложении»
  для всех число: неотрицательное таких что число больше 0
  утверждаем (число плюс 0) равен число
```

```text insert output: check docs/examples/guide/statement.flang --proof
$ flang check docs/examples/guide/statement.flang --proof
модуль «Statement»: функций 0, завершение доказано у 0
утверждение «длина пустого списка нулевая» — доказано
утверждение «ноль нейтрален при сложении» — доказано
итог: постусловий и утверждений 2 — доказано 2, проверено только на тестах 0, не доказано 0
docs/examples/guide/statement.flang: проверено — доказано 2, проверено только на тестах 0, не доказано 0, ложно 0 (постусловий и утверждений 2); независимая проверка повторила 2 из 2 — код возврата 0
```

### 26. Read a file

A plan returns a request to read a file. The host reads the file and
calls the function again with its reply. This lets you test the handler
by supplying replies directly. Run `flang io` to use a real file. Each
entry in `log` contains the request and its reply.

```flang insert docs/examples/guide/read-file.flang
модуль «Read file»

тип «Ход»
  вариант «Читаем»
  вариант «Ждём содержимое»

план «Сосчитать строки»
  состояние «Ход»
  начинает с «Начало»
  обрабатывает «Дальше»

тотальная функция «Начало»
  возвращает «Ход»
  пример «план начинается с чтения»
    ожидается вариант «Читаем»
  вариант «Читаем»

тотальная функция «Число строк»
  принимает текст: строка
  возвращает число
  пример «две строки и хвостовой перевод»
    дано текст равно "раз\nдва\n"
    ожидается 2
  длина (отфильтровать (разделить текст по "\n") где строчка → не (строчка равен ""))

тотальная функция «После чтения»
  принимает отклик: «Отклик»
  возвращает «Продолжение»
  пример «содержимое сосчитано и стало итогом плана»
    дано отклик равно вариант «Прочитано» с содержимое равным "раз\nдва\n"
    ожидается вариант «Конец работы» с значение равным 2
  пример «файла нет — план сдаётся кодом хозяина»
    дано отклик равно вариант «Сбой» с код равным "FLANG_IO_READ" и сообщение равным "No such file or directory"
    ожидается вариант «Провал» с код равным "FLANG_IO_READ" и сообщение равным "No such file or directory"
  разбор отклик
    случай вариант «Прочитано» с содержимое как текст
      то вариант «Конец работы» с значение равным («Число строк» от текст)
    случай вариант «Сбой» с код как код и сообщение как сообщение
      то вариант «Провал» с код равным код и сообщение равным сообщение
    случай любое
      то вариант «Провал» с код равным "FLANG_IO_ORDER" и сообщение равным "ждали содержимое файла"

тотальная функция «Дальше»
  принимает ход: «Ход», отклик: «Отклик»
  возвращает «Продолжение»
  пример «первым делом читается файл»
    дано ход равно вариант «Читаем»
    дано отклик равно вариант «Пока ничего»
    ожидается вариант «Сделать» с поручение равным (вариант «Прочитать файл» с путь равным "words.txt") и потом равным (вариант «Ждём содержимое»)
  разбор ход
    случай вариант «Читаем»
      то вариант «Сделать» с поручение равным (вариант «Прочитать файл» с путь равным "words.txt") и потом равным (вариант «Ждём содержимое»)
    случай вариант «Ждём содержимое»
      то «После чтения» от отклик
```

```text insert output: io docs/examples/guide/read-file.flang --plan "Сосчитать строки"
$ flang io docs/examples/guide/read-file.flang --plan "Сосчитать строки"
доказано: утверждений 0
{"plan":"Сосчитать строки","result":3,"orders":1,"log":[{"поручение":{"variant":"Прочитать файл","fields":{"путь":"words.txt"}},"отклик":{"variant":"Прочитано","fields":{"содержимое":"раз\nдва\nтри\n"}}}]}
```

### 27. Run an external program

A `план` with the command «Запустить процесс» (run process). A non-zero exit
code of the program is an ordinary result, not a launch error. A process stopped
by a signal arrives as a separate variant of the response.

```flang insert docs/examples/guide/run-process.flang
модуль «Run process»

тип «Ход»
  вариант «Запускаем»
  вариант «Ждём потомка»

план «Спросить у потомка»
  состояние «Ход»
  начинает с «Начало»
  обрабатывает «Дальше»

тотальная функция «Начало»
  возвращает «Ход»
  пример «план начинается с запуска»
    ожидается вариант «Запускаем»
  вариант «Запускаем»

тотальная функция «Итог потомка»
  принимает отклик: «Отклик»
  возвращает «Продолжение»
  пример «вывод потомка становится итогом плана»
    дано отклик равно вариант «Процесс завершён» с код равным 0 и вывод равным "привет\n" и ошибки равным ""
    ожидается вариант «Конец работы» с значение равным "привет\n"
  пример «убитый потомок отличим от завершившегося»
    дано отклик равно вариант «Процесс убит» с сигнал равным "SIGKILL" и вывод равным "" и ошибки равным ""
    ожидается вариант «Провал» с код равным "ПОТОМОК_УБИТ" и сообщение равным "SIGKILL"
  разбор отклик
    случай вариант «Процесс завершён» с код как код и вывод как вывод и ошибки как ошибки
      то если код равен 0
        то вариант «Конец работы» с значение равным вывод
        иначе вариант «Провал» с код равным "ПОТОМОК_ОТКАЗАЛ" и сообщение равным ошибки
    случай вариант «Процесс убит» с сигнал как сигнал и вывод как вывод и ошибки как ошибки
      то вариант «Провал» с код равным "ПОТОМОК_УБИТ" и сообщение равным сигнал
    случай вариант «Сбой» с код как код и сообщение как сообщение
      то вариант «Провал» с код равным код и сообщение равным сообщение
    случай любое
      то вариант «Провал» с код равным "FLANG_IO_ORDER" и сообщение равным "ждали конца процесса"

тотальная функция «Дальше»
  принимает ход: «Ход», отклик: «Отклик»
  возвращает «Продолжение»
  пример «первым делом запускается потомок»
    дано ход равно вариант «Запускаем»
    дано отклик равно вариант «Пока ничего»
    ожидается вариант «Сделать» с поручение равным (вариант «Запустить процесс» с программа равным "echo" и
        аргументы равным ["привет"]) и потом равным (вариант «Ждём потомка»)
  разбор ход
    случай вариант «Запускаем»
      то вариант «Сделать» с поручение равным (вариант «Запустить процесс» с программа равным "echo" и
          аргументы равным ["привет"]) и потом равным (вариант «Ждём потомка»)
    случай вариант «Ждём потомка»
      то «Итог потомка» от отклик
```

```text insert output: io docs/examples/guide/run-process.flang --plan "Спросить у потомка"
$ flang io docs/examples/guide/run-process.flang --plan "Спросить у потомка"
доказано: утверждений 0
{"plan":"Спросить у потомка","result":"привет\n","orders":1,"log":[{"поручение":{"variant":"Запустить процесс","fields":{"программа":"echo","аргументы":["привет"]}},"отклик":{"variant":"Процесс завершён","fields":{"код":0,"вывод":"привет\n","ошибки":""}}}]}
```

### 28. Make an HTTP request

A `план` with the command «Запросить» (request). The output below was produced
where nobody listens at the address of the example. The network error came into
the plan as the response «Сбой» (failure), and the plan ended with code 1:

```flang insert docs/examples/guide/ask-network.flang
модуль «Ask network»

тип «Ход»
  вариант «Спрашиваем»
  вариант «Ждём ответа»

план «Спросить службу»
  состояние «Ход»
  начинает с «Начало»
  обрабатывает «Дальше»

тотальная функция «Начало»
  возвращает «Ход»
  пример «план начинается с запроса»
    ожидается вариант «Спрашиваем»
  вариант «Спрашиваем»

тотальная функция «После ответа»
  принимает отклик: «Отклик»
  возвращает «Продолжение»
  пример «тело ответа становится итогом плана»
    дано отклик равно вариант «Ответ сети» с код равным 200 и тело равным "готово"
    ожидается вариант «Конец работы» с значение равным "готово"
  пример «сеть недоступна — план сдаётся кодом хозяина»
    дано отклик равно вариант «Сбой» с код равным "FLANG_IO_NET" и сообщение равным "нет соединения"
    ожидается вариант «Провал» с код равным "FLANG_IO_NET" и сообщение равным "нет соединения"
  разбор отклик
    случай вариант «Ответ сети» с код как код и тело как тело
      то вариант «Конец работы» с значение равным тело
    случай вариант «Сбой» с код как код и сообщение как сообщение
      то вариант «Провал» с код равным код и сообщение равным сообщение
    случай любое
      то вариант «Провал» с код равным "FLANG_IO_ORDER" и сообщение равным "ждали ответ сети"

тотальная функция «Дальше»
  принимает ход: «Ход», отклик: «Отклик»
  возвращает «Продолжение»
  пример «первым делом уходит запрос»
    дано ход равно вариант «Спрашиваем»
    дано отклик равно вариант «Пока ничего»
    ожидается вариант «Сделать» с поручение равным (вариант «Запросить» с способ равным "GET" и
        адрес равным "http://127.0.0.1:8080/" и тело равным "") и потом равным (вариант «Ждём ответа»)
  разбор ход
    случай вариант «Спрашиваем»
      то вариант «Сделать» с поручение равным (вариант «Запросить» с способ равным "GET" и
          адрес равным "http://127.0.0.1:8080/" и тело равным "") и потом равным (вариант «Ждём ответа»)
    случай вариант «Ждём ответа»
      то «После ответа» от отклик
```

```text
$ flang io docs/examples/guide/ask-network.flang --plan 'Спросить службу'
доказано: утверждений 0
{"error":"связь не установлена: Connection refused","diagnostics":[{"code":"FLANG_IO_NET","message":"связь не установлена: Connection refused","severity":"error","span":{"line":7,"column":1}}]}
$ echo $?
1
```

### 29. Define a domain-specific language

A type with variants is the grammar of the language, functions whose names are
phrases are its words, and a function with `разбор` is the interpreter. The
postcondition of the interpreter is proved once and holds for every program in
your language. If the language has its own syntax and programs come as a string,
the library module `«Parsing»` parses the text.

```flang fragment insert docs/examples/dsl/discount-rules.flang «Осенняя акция»
тотальная функция «Осенняя акция»
  возвращает «Правило»
  «лучшее из» от («при заказе от» от 5000 и («процентов» от 10)) и («рублей» от 300)
```

```text insert output: test docs/examples/dsl/discount-rules.flang
$ flang test docs/examples/dsl/discount-rules.flang
docs/examples/dsl/discount-rules.flang: примеров 3, прошло 3, не прошло 0
```

Step by step: [Your own language in 30 minutes](dsl.html).

## Next

- [Language reference](language.html) — what each construct means
- [What the compiler proves on its own](what-the-kernel-accepts.html) — how to write a postcondition so that the kernel proves it
- [Command reference](cli.html) — keys and exit codes
