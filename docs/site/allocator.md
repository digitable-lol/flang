# Memory allocator

`docs/examples/allocator/allocator.flang` is a memory allocator written as a pure
function. This page explains how it is built, how to run it and what is proved
about it.

The heap is data: a list of free segments and the total size. A request is a
value: «Взять» (take) so many, or «Вернуть» (return) an address and a length.
The allocator is the function «Шаг кучи» (heap step). It returns the new heap,
an address and the flag «удалось» (succeeded):

```flang fragment
тотальная функция «Шаг кучи»
  принимает куча: «Куча», запрос: «Запрос»
  возвращает «Отклик кучи»
```

The function does not touch memory. It answers what is now to be considered
taken. The UART driver `docs/examples/driver/uart.flang` and the [MSI
driver](msi-driver.html) are built the same way.

The program does not replace `malloc`: the runtime built from C needs memory
before the first «Куча» value exists.

## What is in the file

One file <!-- СНЯТО 2026-09-08 файлов docs/examples/allocator/*.flang = 1 --> <!-- СНЯТО 2026-10-01 строк docs/examples/allocator/allocator.flang = 429 -->.
It holds 25 functions, 37 examples and 90 postconditions.

Types: «Отрезок» (segment: start, length), «Куча» (heap: free segments, total),
«Запрос» (request: the variants «Взять» and «Вернуть»), «Отклик кучи» (heap
reply: heap, address, succeeded). The function «Размер кучи» returns the heap
size: 4096.

What the functions do:

* **«Выдать»** (allocate) walks the free segments with a fold («Пройти
  свободные», step «Шаг выдачи»). It takes the first segment no shorter than the
  request and leaves its remainder free. If there is no room, the flag «удалось»
  is false and the heap does not change.
* **«Вернуть кусок»** (free) inserts the segment into the free list in order of
  starts («Пройти вставку», step «Шаг вставки»). A return of zero length and a
  return beyond the end of the heap are rejected, and the heap does not change.
* **«Годная куча»** (valid heap) checks that the free segments go in ascending
  order and do not overlap («Шаг годности»).
* **«Шаг кучи»** matches on the request and calls «Выдать» or «Вернуть кусок».
* **«Отклик первой выдачи»**, **«Отклик второй выдачи»**, **«Отклик
  возврата»** are three steps in a row on a new heap. They take no arguments,
  and their postconditions are checked by computation.

## How to run

From the root of a clone of the repository:

```
flang run docs/examples/allocator/allocator.flang --function '«Отклик первой выдачи»' --args '{}' --trust
```

`run` calls one function. «Отклик первой выдачи» (the reply to the first
allocation) takes 64 units from a new heap of 4096:

```
на веру: доказанность не считалась — запуск по ключу --trust
{"куча":{"свободные":[{"начало":64,"длина":4032}],"всего":4096},"адрес":0,"удалось":true}
```

The first line says the program was run without checking proofs: that is what
`--trust` does. The second is the answer: address 0 was handed out, and the
segment from 64 of length 4032 stays free. Without `--trust`, `run` ends with
exit code 3.

### The file does not pass the check of flang 0.8.0

`flang check` and `flang test` end with exit code 1 on this file:

```
FLANG_NOT_TOTAL в файле docs/examples/allocator/allocator.flang, строка 329, столбец 94: тотальная функция «Сколько просят»: вызов «Адрес возврата» в цикле «Сколько просят» → «Адрес возврата» → «Длина возврата» не убывает — …
…
docs/examples/allocator/allocator.flang: примеры не запускались — программа не прошла проверку
```

There are four errors, all in the postconditions of three functions: «Сколько
просят», «Адрес возврата» and «Длина возврата». The postcondition of each calls
the other two, and the compiler treats this as mutual recursion that does not
decrease. The bodies of these functions are not recursive. The last line says
the examples were not run because the program did not pass the check. Until the
file is fixed, `flang test` runs no examples and `flang check --proof` prints no
report.

## What is proved and what is not

The numbers in this section were obtained with an earlier compiler that accepted
the file. They have not been re-checked on 0.8.0.

All 25 functions are declared with the word `тотальная` (total), and their
bodies are not recursive. Of the 90 postconditions 82 are proved and eight are
tested only. The independent check replayed 42 proofs out of 82.

**Proved for all inputs** — what is written as an equality or as a condition on
a flag:

- if there is no room, the heap did not change;
- a return of zero length and a return beyond the end of the heap are rejected,
  and the heap does not change;
- the allocated address is the start of a free segment;
- the remainder takes the place of the taken segment;
- a returned segment enters the list in order of starts;
- all three steps in a row on a new heap, including the validity of the heap
  after every step and "the free amount fell by exactly what was handed out".

**Proved by induction over the fold**: «просят столько же, сколько запросили»
(as much is asked as was requested) and «свободных отрезков остаётся столько же»
(the number of free segments stays the same) for «Пройти свободные»,
«возвращаемый отрезок по дороге не меняется» (the returned segment does not
change on the way) for «Пройти вставку». For induction the fold has to run over
the list argument itself. This is why «Пройти свободные» takes a list of
segments and not a heap.

**Tested only** — eight postconditions written with an inequality or a
subtraction:

| postcondition | function |
|---|---|
| `конец не левее начала` | «Конец отрезка» |
| `НИЧЕГО НЕ ПОТЕРЯНО: остаток плюс выданное — прежняя длина` | «Остаток отрезка» |
| `ВНУТРИ КУЧИ: адрес не левее начала отрезка` | «Выдать из отрезка» |
| `ВНУТРИ КУЧИ: конец выданного не правее конца отрезка` | «Выдать из отрезка» |
| `НЕ ПЕРЕСЕКАЮТСЯ: конец выданного не правее начала остатка` | «Выдать из отрезка» |
| `НЕ ПЕРЕСЕКАЮТСЯ: выданное и остаток — по проверке` | «Выдать из отрезка» |
| `НИЧЕГО НЕ ПОТЕРЯНО: остаток плюс выданное — прежняя длина отрезка` | «Выдать из отрезка» |
| `ГРАНИЦА НЕ ПЯТИТСЯ: прежняя не правее новой` | «Шаг годности» |

They say, in order: the end is not left of the start; remainder plus allocated
equals the old length; the allocated piece lies inside the segment; the piece
and the remainder do not overlap; the boundary does not move back.

There is one reason: the proof kernel cannot reason about inequalities. It does
not know that "not greater" is reflexive, that addition is monotone, or that
"(a minus b) plus b equals a". The same thought written as an equality ("the
remainder starts exactly where the allocated piece ends") is proved. Hence the
rule: write segment bounds as equalities.

The fields «начало» (start) and «длина» (length) have the type `число`
(number), not `неотрицательное` (non-negative): the sum of two `неотрицательное`
values has the type `число` in the language. So the postcondition "the end is
not left of the start" is false for a negative length and cannot be proved.

## What is not here

* **Merging of adjacent free segments.** A return inserts the segment in order
  of starts and does not merge it with its neighbours, so the heap fragments.
* **Validity for any heap.** «Годная куча» has no postconditions, and the file
  has no claim "from a valid heap «Шаг кучи» makes a valid one". Validity is
  proved only for the three steps on a new heap.
* **A guarantee that memory will be handed out.** It is proved that each step
  takes the heap from one state to another. That a waiting request will
  eventually get memory is not proved: that is a claim about an infinite
  sequence of steps.

## Nearby

* [Catalogue of examples](examples.html)
* [What is proved and what is not](what-is-proved.html)
* [Which postconditions the kernel proves](what-the-kernel-accepts.html)
