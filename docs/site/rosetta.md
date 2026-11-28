# Rosetta Code in flang

Which Rosetta Code tasks are solved in flang, and what is proved about the
solutions? There are 14 solutions in the `docs/examples/rosetta/` directory of
the repository. In seven of them every function is declared `тотальная` (total),
that is, always terminates; in seven some functions are written without that
word.

The set holds <!-- СНЯТО 2026-09-08 файлов docs/examples/rosetta/*.flang = 28 --> 28 files,
two per task: one with the Russian keywords, the other with the English ones
(`*-english.flang`). The solution is the same: `тотальная функция` and
`total function` are one keyword in two spellings. This page names functions as
the Russian files do.

## How to run it

```bash
flang test docs/examples/rosetta/
```

The command runs the tests (`пример`, `example`) of every file in the set; it
takes two to three minutes. The last line of the output:

```text
корпус «docs/examples/rosetta/»: файлов 28, взято 27, отказано 1, примеров 417 (своих 417), на чужих примерах 0, потеряно своих 15, прошло 417, не прошло 0, за … мс
```

It reads: 28 files, 27 accepted, 1 refused, 417 tests, 417 passed, 0 failed.
The compiler did not accept one file, `run-length-encoding-english.flang`: its
function «Repeat symbol» gets the error `FLANG_NOT_TOTAL`, and the 15 tests of
that file did not run ("потеряно своих 15"). The Russian pair of that file
passes the check.

The proof report of one file:

```bash
flang check docs/examples/rosetta/towers-of-hanoi.flang --proof
```

```text
модуль «Towers of Hanoi»: функций 5, завершение доказано у 4, без доказательства завершения: 1
постусловие «ходов не бывает отрицательно» функции «Число ходов» — доказано индукцией
итог: постусловий и утверждений 1 — доказано 1, проверено только на тестах 0, не доказано 0
docs/examples/rosetta/towers-of-hanoi.flang: проверено — доказано 1, проверено только на тестах 0, не доказано 0, ложно 0 (постусловий и утверждений 1); независимая проверка повторила 1 из 1 — код возврата 0
```

Exit code 0. The first line reads "5 functions, termination proved for 4,
without a termination proof: 1". The second: postcondition «the number of moves
is never negative» of function «Число ходов» — proved by induction. The last
line counts proved 1, tested only 0, not proved 0, false 0, and says the
independent check (the program `checker`) repeated 1 of 1 proofs. The function
"without a termination proof" is explained in the section
[on functions without `тотальная`](#why-some-functions-are-written-without-тотальная).

## What is proved

The `flang check --proof` report over the 27 accepted files: 50 postconditions
(`обеспечивает`, `ensures`), 40 proved, 10 not proved.

All ten unproved ones belong to functions without the word `тотальная`. The
report says "доказательство опирается на недоказанное" (the proof rests on
something unproved): the termination of the function is not proved, so its
postcondition is not proved either. They are the two postconditions of
«Аккерман» and the postcondition «промежуток задом наперёд пуст» of «Числа от и
до» in three tasks, in the Russian and the English file of each.

It is also not proved that the Russian and the English file of a task are one
program. Each file is checked separately.

## The tasks

A function without the word `тотальная` is an ordinary one: the compiler does
not check that it terminates. The column "Without `тотальная`" lists such
functions of the Russian file; the English file has the same functions under
English names.

| Rosetta Code task | File | Without `тотальная` | What the solution shows |
|---|---|---|---|
| Ackermann function | `ackermann-function.flang` | «Аккерман», «Записи совпадают» | recursion on two arguments, neither of which decreases on its own. The always-terminating «Аккерман замкнуто» computes the first three rows by formulas and returns 0 for the rest |
| Factorial | `factorial.flang` | «Числа от и до», «Факториал произведением» | the termination of «Факториал» is proved: the argument has the type `неотрицательное` (`nat`) and decreases by 1. «Числа от и до» counts upwards |
| Fibonacci sequence | `fibonacci.flang` | «Числа от и до», «Ряд Фибоначчи» | the termination of «Фибоначчи шагом» is proved the same way; its non-negativity is proved by a theorem with induction on the number |
| FizzBuzz | `fizzbuzz.flang` | «Числа от и до», «Физз-базз» | three postconditions of «Слово для числа» — for multiples of fifteen, three and five — the compiler proved itself, with no theorem |
| 100 doors | `hundred-doors.flang` | «Числа от и до», «Открытые двери», «Квадраты до», «Двери и квадраты сходятся» | the non-negativity of «Сколько раз тронули» is proved without a theorem; the functions that count upwards are written without `тотальная` |
| Levenshtein distance | `levenshtein-distance.flang` | — | the rows of the matrix are lists («Нулевой ряд», «Новый ряд»); the file has no postconditions |
| Merge sort | `merge-sort.flang` | — | merging and sorting take an extra list argument that gets shorter on every call; termination is proved on it |
| Palindrome detection | `palindrome.flang` | — | normalisation of case and punctuation, comparison; four postconditions are proved: three of «Позиция подстроки», one of «Строчная буква» |
| Sequence of primes by trial division | `primes-by-trial-division.flang` | «Просеять», «Числа от и до», «Простые до», «Простые до, с топливом» | only «Просеять с топливом» always terminates. The sieve of Eratosthenes crosses numbers out by writing at an index, and the language has no such write, so the task is solved by trial division |
| Quicksort | `quicksort.flang` | «Быстрая сортировка» | recursion on filtered sublists: a sublist is shorter than the original but is not its tail. «Сортировка вставками» next to it always terminates |
| Reverse a string | `reverse-string.flang` | — | the reversal goes by Unicode code points — the test holds the string `"а🙂"`; the file has no postconditions |
| Roman numerals | `roman-numerals.flang` | — | seven postconditions are proved: five of «Значение цифры» (at least 0, at most 1000, and per numeral), two of «Римская группа» |
| Run-length encoding | `run-length-encoding.flang` | — | four postconditions are proved; the test «Туда и обратно» encodes a string and decodes it back |
| Towers of Hanoi | `towers-of-hanoi.flang` | — | the non-negativity of «Число ходов» is proved by induction on the list |

The column "Without `тотальная`" comes from the command
`grep '^функция ' docs/examples/rosetta/<file>`. How the termination of each
function is proved is shown by
`flang check docs/examples/rosetta/<file> --proof --explain`.

## Why some functions are written without `тотальная`

The compiler derives termination itself from the shape of the recursion. Three
shapes in this set it does not derive:

- **Counting upwards.** «Числа от и до» increases the start until it exceeds
  the end. The end is a parameter, and the compiler does not find by itself
  that the difference decreases. The function is in five files of the set.
- **Recursion on a sublist.** In quicksort the filtered sublist is shorter than
  the original but is not its tail.
- **Two arguments, neither decreasing on its own.** The Ackermann function.

The compiler accepts the first two shapes with the word `тотальная` if the
author names the decreasing quantity (the measure). «Числа от и до» with the
line `убывает конец минус начало плюс 1` (decreases: end minus start plus 1)
passes `flang check` with code 0. The `--proof` report for such a file starts
like this and exits with code 3:

```text
модуль «Промежуток»: функций 1, завершение доказано у 0, без доказательства завершения: 1
```

It reads "1 function, termination proved for 0, without a termination proof:
1". A declared measure is not proved: its decrease is checked at run time, on
every recursive call. If the measure did not decrease, the program stops with
the error `FLANG_MEASURE` and does not loop forever.

The function «Башня из» in the Towers of Hanoi is counted the same way. Its
argument decreases by a constant step and is bounded below, but for a
floating-point number subtracting the step does not always change the value.
So a run-time check stands there too.

## What the set does not have

- **Tasks with input and output.** The language has I/O (`docs/examples/io/`),
  but the tasks here were picked for the algorithm.
- **Tasks that need strings ordered** (Anagrams, Letter frequency). The
  comparisons `меньше` (less) and `больше` (greater) on strings fail the type
  check: `FLANG_TYPE: … сравнения порядка допустимы только для чисел` (order
  comparisons are allowed only for numbers).
- **Tasks about infinite sequences.** The language has no lazy evaluation.
- **The sieve of Eratosthenes** — for the reason given in the table.

## Next

- [The catalogue of examples](examples.html) — every set in the `docs/examples/` directory
- [Totality: termination in detail](totality.html) — all the ways of proving
  termination
- [Leetcode tasks](case-studies.html) — three solutions with their proof reports
