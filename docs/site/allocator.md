# Memory allocator

The allocator in `docs/examples/allocator/allocator.flang` is a pure function.
Its input includes the current allocation state, so you can test allocation
and deallocation without reserving real memory.

The heap stores its total size and a list of free segments. Pass the
«Взять» variant and a length to «Шаг кучи» to allocate a segment. To free one,
pass «Вернуть» with an address and a length. The function returns an updated
heap, an address and a success flag.

```flang fragment
тотальная функция «Шаг кучи»
  принимает куча: «Куча», запрос: «Запрос»
  возвращает «Отклик кучи»
```

The UART driver (`docs/examples/driver/uart.flang`) and the [MSI driver](msi-driver.html)
use the same state transition model. The runtime still needs `malloc` before it
can create the first heap value.

## Heap operations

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

The `--trust` option allows execution without checking proofs. The allocation
succeeds at address 0 and leaves 4032 units free starting at address 64.
Without `--trust`, `run` exits with code 3.

## Check the model

```sh
flang test docs/examples/allocator/allocator.flang
flang check docs/examples/allocator/allocator.flang --proof --explain
```

All 37 examples pass. The compiler proves 82 of the 90 postconditions and the
independent checker replays 41 of those proofs. Eight postconditions have
only been tested, so `check --proof` exits with code 3.

| Function | What remains unproved |
|---|---|
| «Конец отрезка» | The end of a segment is at or after its start |
| «Остаток отрезка» | The allocated length plus the remaining length equals the original length |
| «Выдать из отрезка» | Both bounds of the allocation, two formulations of disjointness and conservation of length |
| «Шаг годности» | The boundary never moves backwards |

Check the input types before changing the proof. The length field has type
`число` (number), which permits negative values. Given a start of 10 and a
length of −2, «Конец отрезка» returns 8. The result equals the start plus
the length, but it precedes the start.

### Contracts for helper functions

«Сколько просят» returns zero for a «Вернуть» request. Its postcondition
expresses the two allowed cases directly.

```flang fragment
обеспечивает «при возврате ноль» (результат равен 0) или (запрос равен (вариант «Взять» с сколько равным результат))
```

A nonzero result requires a «Взять» request of precisely that length.
Comparing the request with the variant avoids calls to «Адрес возврата» and
«Длина возврата». Their own postconditions already refer to «Сколько просят».
Calling them here would create a cycle and cause `FLANG_NOT_TOTAL`.

«Пройти свободные» folds over its list argument. Induction on this list
proves that the requested size and the number of free segments remain
unchanged throughout the traversal. The compiler checks the first two
allocations and the first deallocation on a fresh heap by evaluation.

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
