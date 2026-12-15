# How to verify a proof

`flang check` checks types and runs examples. Add `--proof` to see which
claims the compiler proved. Add `--independent` to require a separate program
to replay every proof.

Run these commands in the directory containing the examples. The listings
use Russian keywords and the default Russian output. An ellipsis marks
omitted text.

## What «доказано» means

Save the following program as `discount.flang`.

```flang insert docs/examples/proofs/discount.flang
модуль «Discount»

тотальная функция «Цена со скидкой»
  принимает цена: неотрицательное, скидка: неотрицательное
  требует «скидка не больше цены» скидка не больше цена
  возвращает число
  обеспечивает «в минус не уходим» результат не меньше 0
  пример «сто минус десять»
    дано цена равно 100
    дано скидка равно 10
    ожидается 90
  цена минус скидка
```

```bash
flang check discount.flang --proof
```

```text
…
постусловие «в минус не уходим» функции «Цена со скидкой» — доказано
…
discount.flang: … независимая проверка повторила … из 1 — код возврата 0
```

With `checker` installed, the final line reports «1 из 1» (1 of 1).
The `check --proof` command in the browser cannot launch this local
executable and reports «0 из 1» (0 of 1).

The postcondition holds for every input of the declared types that satisfies
the precondition. Both the price and the discount are non-negative, and the
discount cannot exceed the price. Subtracting the discount therefore leaves
a non-negative amount. The example tests one case with values 100 and 10.

## Whom you have to trust

The proof kernel receives a program after parsing and type checking.
The result depends on the way the compiler interpreted the source.
Running generated code also depends on the translation, the target
compiler and its runtime library.

## The line «N of M»: the independent check

The `checker` program reads the source and the proof record. It independently
verified N of the M claims proved by the compiler. If N is less than M, some
claims rely on the flang kernel alone. Also check that the compiler could
find the `checker` executable.

The file `largest.flang` has two postconditions and one claim about swapping
the arguments.

```flang insert docs/examples/proofs/largest.flang
модуль «Largest»

тотальная функция «Наибольшее»
  принимает а: точное целое, б: точное целое
  возвращает точное целое
  обеспечивает «не меньше первого» результат не меньше а
  обеспечивает «не меньше второго» результат не меньше б
  если а больше б
    то а
    иначе б

утверждение «наибольшее перестановочно»
  для всех а: точное целое и б: точное целое
  утверждаем («Наибольшее» от а и б) равен («Наибольшее» от б и а)
```

```bash
flang check largest.flang --proof
flang check largest.flang --proof --independent
```

```text
largest.flang: проверено — … независимая проверка повторила 2 из 3 — код возврата 0
largest.flang: независимая проверка повторила не всё доказанное — … независимая проверка повторила 2 из 3 — код возврата 3
```

Both commands report two independently verified proofs out of three.
The `--independent` flag changes the success criterion. Incomplete replay
makes the second command exit with code 3.

## Who checks the checkers

Lean 4 lemmas cover inference rules in a formal model. Whether the executable
implements that model is a separate question. One test gives `checker`
records with deliberately invalid steps and requires it to reject them.

## Declared measures and termination

The `убывает` clause specifies an expression that should decrease on every
recursive call. Compare these two checks on `termination.flang`.

```flang insert docs/examples/proofs/termination.flang
модуль «Termination»

тотальная функция «Вдвое»
  принимает х: число
  возвращает число
  х умножить на 2

тотальная функция «Сумма списка»
  принимает ряд: список числа
  возвращает число
  разбор ряд
    случай пусто
      то 0
    случай голова первый и хвост остальные
      первый плюс («Сумма списка» от остальные)

тотальная функция «Отсчёт»
  принимает н: неотрицательное
  возвращает число
  если н не больше 0
    то 0
    иначе 1 плюс («Отсчёт» от (н минус 1))

тотальная функция «Отсчёт дробного»
  принимает н: число
  возвращает число
  если н не больше 0
    то 0
    иначе 1 плюс («Отсчёт дробного» от (н минус 1))

тотальная функция «Шагов до края»
  принимает место: число, край: число
  возвращает число
  убывает край минус место
  если место не меньше край
    то 0
    иначе 1 плюс («Шагов до края» от (место плюс 1) и край)
```

```bash
flang check termination.flang
flang check termination.flang --proof
```

The first command exits with code 0. The second exits with code 3.

```text
…
модуль «Termination»: функций 5, завершение доказано у 3, без доказательства завершения: 2
законов: проверено только на тестах 0, без доказательства 1
…
```

The kernel proved termination for three of the five functions.
«Отсчёт дробного» and «Шагов до края» have run-time checks for decrease.
For example, at large floating-point values, rounding can make `n - 1`
equal to `n`. The kernel could not prove that the declared measure in
«Шагов до края» decreases. Run
`flang check termination.flang --proof --explain` for details.

When a proof assumes termination, inspect the assumptions in the
[proof report](how-proofs-work.html). A successful test establishes
termination only for that input.

## «Not proved» does not mean «false»

The file `insertion-sort.flang` asks about list length and order.

```flang insert docs/examples/proofs/insertion-sort.flang
модуль «Insertion sort»

тотальная функция «Вставить»
  принимает значение: неотрицательное, элементы: список неотрицательное
  возвращает список неотрицательное
  обеспечивает «вставка удлиняет на один» (длина результат) равен ((длина элементы) плюс 1)
  разбор элементы
    случай пусто
      то [значение]
    случай голова и хвост
      если значение не больше голова
        то приписать значение к элементы
        иначе приписать голова к («Вставить» от значение и хвост)

тотальная функция «Упорядочить»
  принимает элементы: список неотрицательное
  возвращает список неотрицательное
  обеспечивает «сортировка сохраняет длину» (длина результат) равен (длина элементы)
  разбор элементы
    случай пусто
      то пустой список
    случай голова и хвост
      то «Вставить» от голова и («Упорядочить» от хвост)

тотальная функция «Не меньше всех»
  принимает граница: неотрицательное, элементы: список неотрицательное
  возвращает признак
  разбор элементы
    случай пусто
      то да
    случай голова и хвост
      то (граница не больше голова) и притом («Не меньше всех» от граница и хвост)

тотальная функция «По порядку»
  принимает элементы: список неотрицательное
  возвращает признак
  разбор элементы
    случай пусто
      то да
    случай голова и хвост
      то («Не меньше всех» от голова и хвост) и притом («По порядку» от хвост)

утверждение «сортировка упорядочивает»
  для всех а: список неотрицательное
  утверждаем («По порядку» от («Упорядочить» от а)) равен да
```

```bash
flang check insertion-sort.flang --proof
```

```text
…
постусловие «вставка удлиняет на один» функции «Вставить» — доказано индукцией
постусловие «сортировка сохраняет длину» функции «Упорядочить» — доказано индукцией
утверждение «сортировка упорядочивает» — не доказано
…
```

The kernel proved the length properties by induction. Whether the result
is sorted remains unproved. Exit code 3 signals an incomplete proof.
A single counterexample would refute a claim.
See [Troubleshooting a proof](proof-refused.html).

## What a proof does not say

Save this program as `wrong-largest.flang`.

```flang insert docs/examples/proofs/wrong-largest.flang
модуль «Wrong largest»

тотальная функция «Большее из двух»
  принимает а: неотрицательное, б: неотрицательное
  возвращает число
  обеспечивает «не меньше первого» результат не меньше а
  обеспечивает «не меньше второго» результат не меньше б
  пример «два и три»
    дано а равно 2
    дано б равно 3
    ожидается 5
  а плюс б
```

```bash
flang check wrong-largest.flang --proof
```

```text
…
итог: постусловий и утверждений 2 — доказано 2, проверено только на тестах 0, не доказано 0
wrong-largest.flang: … независимая проверка повторила 0 из 2 — код возврата 0
```

The compiler proved both postconditions and the independent checker
replayed neither. The function adds its arguments, returning 5 for 2 and 3.
The sum is at least as large as either argument. To specify a maximum,
also require the result to equal one of the inputs. Change the example
to expect 3.

## Next

- [Proof records](record-format.html) explains the file format and replay.
- [Step-by-step theorems](manual-proofs.html) shows how to prove a postcondition.
- [Proof coverage](what-is-proved.html) explains the figures for flang itself.
