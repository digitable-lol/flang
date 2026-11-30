# Leetcode tasks: the solution and what is proved about it

`docs/examples/leetcode/` holds 82 solutions to leetcode tasks. This page takes
three of them apart and shows what the compiler proved about each and what it
did not.

| task | what it shows |
| --- | --- |
| 704. Binary search | recursion over numbers fails the termination check; a "fuel" list helps |
| 42. Trapping rain water | the measure `убывает …` and postconditions `обеспечивает …` |
| 202. Happy number | a function without the word `тотальная`: termination is not claimed |

The listings are the repository files as they are, and flang is written in
Russian words. A key to the ones used here:

| flang | English |
| --- | --- |
| `модуль` | module |
| `тотальная функция` | total function |
| `принимает` / `возвращает` | takes / returns |
| `пример` / `дано` / `ожидается` | example / given / expected |
| `обеспечивает` | ensures (a postcondition) |
| `убывает` | decreases (a termination measure) |
| `разбор` / `случай` | match / case |
| `свёртка … начиная с … как … и … →` | fold … starting from … as … and … → |
| `если` / `то` / `иначе` | if / then / else |
| `пусть … равно` | let … be |

## How to run

Run the commands from the root of a clone of the repository:

```
flang test docs/examples/leetcode/704-binary-search.flang
flang run docs/examples/leetcode/704-binary-search.flang --function '«Двоичный поиск»' --args '{"элементы":[-1,0,3,5,9,12],"цель":9}'
flang check docs/examples/leetcode/704-binary-search.flang --proof
```

`test` runs the examples written inside the functions (`примеров 7, прошло 7` —
"7 examples, 7 passed"):

```
docs/examples/leetcode/704-binary-search.flang: примеров 7, прошло 7, не прошло 0
```

`run` calls one function with arguments given as JSON:

```
доказано: утверждений 0
4
```

The first line says how many postconditions of the program are proved
(`доказано: утверждений 0` — "proved: 0 claims"). This file has no
postconditions, hence zero. The second line is the answer: 9 sits at index 4,
counting from zero.

`check --proof` prints the proof report. It is read below, task by task.

## How to read the report

The word `тотальная` (total) before a function means: the function terminates on
every input. The compiler checks this itself. The ways it does so are described
on the [Totality](totality.html) page.

The report starts with a line about termination: for how many functions it is
proved (`завершение доказано у N`). Then comes one line per postcondition
(`обеспечивает`) with one of three verdicts:

- `доказано` — proved: true on every input;
- `проверено только на тестах` — tested only: computed on the author's examples,
  there is no proof;
- `не доказано` — not proved.

Exit code 0 means everything is proved. Exit code 3 means the check passed but
something was left without a proof. The `--explain` flag prints a detailed
report that names the way termination was shown for each function.

## Task 704. Binary search

Given a list of distinct numbers in ascending order and a target, return the
index of the target, counting from zero, or −1.

The direct way to write it is a recursion over a pair of numbers, `низ` (low)
and `верх` (high):

```flang refused
модуль «Прямой поиск»

тотальная функция «Поиск в диапазоне»
  принимает элементы: список числа, цель: число, низ: число, верх: число
  возвращает число
  если низ больше верх
    то -1
    иначе
      пусть сумма равно низ плюс верх
      пусть середина равно (сумма минус (сумма остаток от 2)) делить на 2
      пусть значение равно элемент середина в элементы
      если значение равен цель
        то середина минус 1
        иначе
          если значение меньше цель
            то «Поиск в диапазоне» от элементы и цель и (середина плюс 1) и верх
            иначе «Поиск в диапазоне» от элементы и цель и низ и (середина минус 1)
```

```
FLANG_NOT_TOTAL в файле naive.flang, строка 16, столбец 16: тотальная функция «Поиск в диапазоне»: рекурсивный вызов «Поиск в диапазоне» не убывает — … аргумент 3 («середина» add 1) не выведен ни из одного параметра; … Передавайте часть аргумента: хвост списка из образца «голова и хвост», поле варианта из образца, поле записи или элемент коллекции
FLANG_NOT_TOTAL в файле naive.flang, строка 17, столбец 19: …
…
naive.flang: не проверено — замечаний 2
```

Exit code 1. The message says the recursive call "does not decrease": `середина
плюс 1` (middle plus 1) is the result of arithmetic, not a part of a parameter's
value. The compiler finds no structural decrease here.

The solution in the catalogue adds a first argument, `топливо` (fuel). It is a
list, and each recursive call receives its tail:

```flang
модуль «Binary search»

тотальная функция «Поиск в диапазоне»
  принимает топливо: список числа, элементы: список числа, цель: число, низ: число, верх: число
  возвращает число
  пример «Нашли середину»
    дано топливо равно [1, 2, 3]
    дано элементы равно [1, 2, 3]
    дано цель равно 2
    дано низ равно 1
    дано верх равно 3
    ожидается 1
  разбор топливо
    случай пусто
      то -1
    случай голова и хвост
      если низ больше верх
        то -1
        иначе «Проба середины» от хвост и элементы и цель и низ и верх

тотальная функция «Проба середины»
  принимает топливо: список числа, элементы: список числа, цель: число, низ: число, верх: число
  возвращает число
  пример «Цель в середине»
    дано топливо равно [1, 2]
    дано элементы равно [1, 3, 5]
    дано цель равно 3
    дано низ равно 1
    дано верх равно 3
    ожидается 1
  пример «Цель правее середины»
    дано топливо равно [1, 2]
    дано элементы равно [1, 3, 5]
    дано цель равно 5
    дано низ равно 1
    дано верх равно 3
    ожидается 2
  пример «Цели нет»
    дано топливо равно [1, 2]
    дано элементы равно [1, 3, 5]
    дано цель равно 2
    дано низ равно 1
    дано верх равно 3
    ожидается -1
  пусть сумма равно низ плюс верх
  пусть середина равно (сумма минус (сумма остаток от 2)) делить на 2
  если ((середина не меньше 1) и притом (середина не больше (длина элементы)) и притом ((середина остаток от 1) равен 0)
      и притом ((элемент середина в элементы) меньше цель))
    то «Поиск в диапазоне» от топливо и элементы и цель и (середина плюс 1) и верх
    иначе если ((середина не меньше 1) и притом (середина не больше (длина элементы))
        и притом ((середина остаток от 1) равен 0) и притом ((элемент середина в элементы) больше цель))
      то «Поиск в диапазоне» от топливо и элементы и цель и низ и (середина минус 1)
      иначе «Ответ в середине» от элементы и цель и середина

тотальная функция «Ответ в середине»
  принимает элементы: список числа, цель: число, середина: число
  возвращает число
  пример «Цель на месте середины»
    дано элементы равно [1, 3, 5]
    дано цель равно 3
    дано середина равно 2
    ожидается 1
  пример «Середина за концом»
    дано элементы равно [1, 3, 5]
    дано цель равно 3
    дано середина равно 4
    ожидается -1
  если ((середина не меньше 1) и притом (середина не больше (длина элементы)) и притом ((середина остаток от 1) равен 0)
      и притом ((элемент середина в элементы) равен цель))
    то середина минус 1
    иначе -1

тотальная функция «Двоичный поиск»
  принимает элементы: список числа, цель: число
  возвращает число
  пример «Пример 1 из условия»
    дано элементы равно [-1, 0, 3, 5, 9, 12]
    дано цель равно 9
    ожидается 4
  пример «Пример 2 из условия»
    дано элементы равно [-1, 0, 3, 5, 9, 12]
    дано цель равно 2
    ожидается -1
  пример «Один элемент»
    дано элементы равно [5]
    дано цель равно 5
    ожидается 0
  «Поиск в диапазоне» от элементы и элементы и цель и 1 и (длина элементы)
```

```
flang check docs/examples/leetcode/704-binary-search.flang --proof
```

```
модуль «Binary search»: функций 3, завершение доказано у 3
итог: постусловий и утверждений 0 — доказано 0, проверено только на тестах 0, не доказано 0
docs/examples/leetcode/704-binary-search.flang: проверено — доказано 0, проверено только на тестах 0, не доказано 0, ложно 0 (постусловий и утверждений 0); независимая проверка повторила 0 из 0 — код возврата 0
```

Termination is proved for all three functions (`завершение доказано у 3`): the
fuel list gets shorter with every call. The file has no postconditions, so the
other counters are zero.

The fuel is the input list itself. At most log₂ n calls are needed and the list
has n elements, so the branch `случай пусто` (case empty) is not reached before
the answer. The compiler does not prove that. It proves only termination. Seven
examples check that the answer is right.

## Task 42. Trapping rain water

The heights of the bars form a relief. How much water stays in the pits after
rain?

The solution is two pointers moving towards each other. No list gets shorter
here: what falls is the distance between the pointers. It is written as the
measure `убывает право минус лево плюс 1` (decreases: right minus left plus 1):

```flang
модуль «Trapping rain water»

тотальная функция «Большее из двух»
  принимает первый: число, второй: число
  возвращает число
  обеспечивает «большее — первое, когда первое не меньше второго» если первый не меньше второй
      то (результат равен первый)
      иначе да
  обеспечивает «иначе большее — второе» если не (первый не меньше второй) то (результат равен второй) иначе да
  пример «Второй больше»
    дано первый равно 2
    дано второй равно 5
    ожидается 5
  пример «Первый больше»
    дано первый равно 5
    дано второй равно 2
    ожидается 5
  если первый не меньше второй то первый иначе второй

тотальная функция «Вода в диапазоне»
  принимает элементы: список числа, лево: число, право: число, порогслева: число, порогсправа: число, итог: число
  возвращает число
  убывает право минус лево плюс 1
  пример «Простая яма»
    дано элементы равно [3, 0, 3]
    дано лево равно 1
    дано право равно 3
    дано порогслева равно 0
    дано порогсправа равно 0
    дано итог равно 0
    ожидается 3
  пример «Границы уже сошлись»
    дано элементы равно [3, 0, 3]
    дано лево равно 2
    дано право равно 2
    дано порогслева равно 3
    дано порогсправа равно 3
    дано итог равно 7
    ожидается 7
  если лево не меньше право
    то итог
    иначе
      пусть стенкаслева равно «Стенка по месту» от элементы и лево
      пусть стенкасправа равно «Стенка по месту» от элементы и право
      если стенкаслева меньше стенкасправа
        то
          пусть порог равно «Большее из двух» от порогслева и стенкаслева
          «Вода в диапазоне» от элементы и (лево плюс 1) и право и порог и порогсправа и (
            итог плюс (порог минус стенкаслева))
        иначе
          пусть порог равно «Большее из двух» от порогсправа и стенкасправа
          «Вода в диапазоне» от элементы и лево и (право минус 1) и порогслева и порог и (
            итог плюс (порог минус стенкасправа))

тотальная функция «Дождевая вода»
  принимает элементы: список числа
  возвращает число
  пример «Пример 1 из условия»
    дано элементы равно [0, 1, 0, 2, 1, 0, 1, 3, 2, 1, 2, 1]
    ожидается 6
  пример «Пример 2 из условия»
    дано элементы равно [4, 2, 0, 3, 2, 5]
    ожидается 9
  пример «Пустой рельеф»
    дано элементы равно пустой список
    ожидается 0
  пример «Один столбик»
    дано элементы равно [5]
    ожидается 0
  пример «Ровная площадка»
    дано элементы равно [2, 2, 2]
    ожидается 0
  пример «Одна яма между равными стенками»
    дано элементы равно [3, 0, 3]
    ожидается 3
  пример «Склон воду не держит»
    дано элементы равно [1, 2, 3, 4]
    ожидается 0
  «Вода в диапазоне» от элементы и 1 и (длина элементы) и 0 и 0 и 0

тотальная функция «Стенка по месту»
  принимает элементы: список числа, место: число
  возвращает число
  пример «Стенка по месту — внутри списка»
    дано элементы равно [0, 1, 0, 2]
    дано место равно 4
    ожидается 2
  пример «Стенка по месту — за краем»
    дано элементы равно [0, 1, 0, 2]
    дано место равно 0
    ожидается 0
  если ((место остаток от 1) равен 0) и притом ((место не меньше 1) и притом (место не больше (длина элементы)))
    то элемент место в элементы
    иначе 0
```

```
flang check docs/examples/leetcode/042-trapping-rain-water.flang --proof
```

```
модуль «Trapping rain water»: функций 4, завершение доказано у 3, без доказательства завершения: 1
постусловие «большее — первое, когда первое не меньше второго» функции «Большее из двух» — доказано
постусловие «иначе большее — второе» функции «Большее из двух» — доказано
…
итог: постусловий и утверждений 2 — доказано 2, проверено только на тестах 0, не доказано 0
docs/examples/leetcode/042-trapping-rain-water.flang: доказано не всё — доказано 2, проверено только на тестах 0, не доказано 0, ложно 0 (постусловий и утверждений 2); независимая проверка повторила 2 из 2 — код возврата 3
…
```

What this shows:

- **Termination of `«Вода в диапазоне»` is not proved** (`без доказательства
  завершения: 1` — "without a termination proof: 1"). The author wrote the
  measure, and the compiler did not derive that it falls. Instead it inserted a
  run-time check in two places, one per recursive call. If the measure does not
  fall, the program stops with an error and does not loop. This is why the exit
  code is 3.
- **Two postconditions are proved.** Both are about `«Большее из двух»` (the
  larger of two), and both are derived from the function body. The examples took
  no part in the proof. The independent check replayed both proofs
  (`независимая проверка повторила 2 из 2`).
- **Nothing is proved about the main function except termination.** `«Дождевая
  вода»` has no `обеспечивает` at all. That the answer equals the volume of
  water is checked by seven examples, that is, on seven inputs.

### The same with a loop

The arguments of the recursive function need not be written by hand. The
compiler expands a `цикл` (loop) into a function with a declared measure (see
[Loops, classes, interfaces](tour-loops-and-classes.html)).

```flang
модуль «Вода циклом»

тотальная функция «Большее из двух» принимает первый: число, второй: число возвращает число
  если первый не меньше второй то первый иначе второй

тотальная функция «Высота на месте» принимает элементы: список числа, место: число возвращает число
  если (место не меньше 1) и притом (место не больше (длина элементы)) и притом ((место остаток от 1) равен 0)
    то элемент место в элементы
    иначе 0

тотальная функция «Дождевая вода» принимает элементы: список числа возвращает число
  пример «Пример 1 из условия»
    дано элементы равно [0, 1, 0, 2, 1, 0, 1, 3, 2, 1, 2, 1]
    ожидается 6
  пример «Пример 2 из условия»
    дано элементы равно [4, 2, 0, 3, 2, 5]
    ожидается 9
  пример «Пустой рельеф»
    дано элементы равно пустой список
    ожидается 0
  цикл «Сужение»
    пока лево меньше право
    убывает право минус лево плюс 1
    храним лево: число равным 1, право: число равным длина элементы, уровень: число равным 0, вода: число равным 0
    в конце вода
    пусть слева равно «Высота на месте» от элементы и лево
    пусть справа равно «Высота на месте» от элементы и право
    пусть низшая равно если слева меньше справа то слева иначе справа
    пусть выше равно «Большее из двух» от уровень и низшая
    если слева меньше справа
      то дальше: лево станет лево плюс 1, уровень станет выше, вода станет вода плюс (выше минус низшая)
      иначе дальше: право станет право минус 1, уровень станет выше, вода станет вода плюс (выше минус низшая)
```

The `check --proof` report counts the loop `«Сужение»` as a separate function,
and its verdict is the same — termination without a proof, checked at run time:

```
модуль «Вода циклом»: функций 3, завершение доказано у 2, без доказательства завершения: 1
```

## Task 202. Happy number

A number is replaced by the sum of the squares of its digits, and this is
repeated. The number is happy if 1 comes out; otherwise the sequence falls into
a cycle.

```flang
модуль «Happy number»

тотальная функция «Сумма квадратов цифр»
  принимает н: число
  возвращает число
  убывает н
  пример «Двузначное»
    дано н равно 19
    ожидается 82
  пример «Единица»
    дано н равно 1
    ожидается 1
  пример «Ноль»
    дано н равно 0
    ожидается 0
  если н не больше 0
    то 0
    иначе
      пусть цифра равно н остаток от 10
      пусть выше равно (н минус цифра) делить на 10
      (цифра умножить на цифра) плюс («Сумма квадратов цифр» от выше)

тотальная функция «Есть число»
  принимает элементы: список числа, значение: число
  возвращает признак
  пример «Есть»
    дано элементы равно [1, 2]
    дано значение равно 2
    ожидается да
  пример «Нет»
    дано элементы равно [1, 2]
    дано значение равно 3
    ожидается нет
  свёртка элементы начиная с нет как акк и эл → если акк то да иначе эл равен значение

функция «Шаг счастья»
  принимает н: число, виденные: список числа
  возвращает признак
  обеспечивает «единица — счастливое число» если н равен 1 то (результат равен да) иначе да
  пример «Единица счастлива сразу»
    дано н равно 1
    дано виденные равно пустой список
    ожидается да
  пример «Повтор — несчастливое»
    дано н равно 4
    дано виденные равно [4]
    ожидается нет
  если н равен 1
    то да
    иначе
      если «Есть число» от виденные и н
        то нет
        иначе «Шаг счастья» от («Сумма квадратов цифр» от н) и (добавить н к виденные)

функция «Счастливое»
  принимает н: число
  возвращает признак
  пример «Пример 1 из условия»
    дано н равно 19
    ожидается да
  пример «Пример 2 из условия»
    дано н равно 2
    ожидается нет
  пример «Единица»
    дано н равно 1
    ожидается да
  пример «Семь счастливо»
    дано н равно 7
    ожидается да
  пример «Четвёрка — начало известного цикла»
    дано н равно 4
    ожидается нет
  пример «Сто счастливо»
    дано н равно 100
    ожидается да
  «Шаг счастья» от н и пустой список
```

```
flang check docs/examples/leetcode/202-happy-number.flang --proof
```

```
модуль «Happy number»: функций 4, завершение доказано у 1, без доказательства завершения: 1
постусловие «единица — счастливое число» функции «Шаг счастья» — не доказано: доказательство опирается на недоказанное
…
итог: постусловий и утверждений 1 — доказано 0, проверено только на тестах 0, не доказано 1
…
```

`«Шаг счастья»` and `«Счастливое»` are written with the word `функция`, without
`тотальная`. They do terminate: the sums of squared digits fall into a cycle,
and the list of seen numbers finds the repeat. But that is a theorem about
numbers. Nothing in the program text falls — not a list, not a difference, not
the number itself — and no measure can state it.

The compiler accepts such a program. It does not check the termination of these
two functions and does not count them as proved: the first line of the report
says termination is proved for one function out of four. The fourth is `«Сумма
квадратов цифр»` with a declared measure, as in task 42.

The postcondition `«единица — счастливое число»` (one is a happy number) got the
verdict `не доказано: доказательство опирается на недоказанное` ("not proved:
the proof rests on something unproved"). The kernel accepted the derivation
itself, but it rests on the termination of `«Шаг счастья»`, which is not proved.

These are the only two functions in the catalogue without the word `тотальная`.

## The whole catalogue in numbers

| | |
| --- | --- |
| files | 82 |
| functions | 394 |
| of them with the word `тотальная` | 392 |
| declared measures (`убывает`) | 61 |
| postconditions (`обеспечивает`) | 92 in 37 files |
| examples | 1 010 |

The numbers come from searching the catalogue files for the words `функция`,
`убывает`, `обеспечивает` and `пример`.

There are 92 postconditions for 394 functions, and they sit in 37 files out of
82. In the other files only examples check that the answer is right, and an
example is a claim about one input.

For a postcondition to be proved it has to be written: any function accepts
`обеспечивает`.

## Next

- [Rosetta Code in flang](rosetta.html) — classic tasks and where termination proofs stop on them.
- [What is proved and what is not](what-is-proved.html) — where the boundary runs.
- [Proof refusals](proof-refused.html) — why the check refuses and what to do about it.
