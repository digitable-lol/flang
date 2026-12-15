# Your first proof

[Install flang](install.html) and check a function that calculates change.
Use a counterexample to find a missing precondition, then prove a postcondition
of a recursive function by induction.

Use `требует` to state what callers must supply and `обеспечивает`
to state what the function guarantees. When you need to supply a proof,
write it as a `теорема` (theorem). The compiler checks each step.

The code on this page uses the Russian keyword spelling. The commands use
the default Russian messages. Translations follow each block.

| Russian keyword | English spelling |
| --- | --- |
| `модуль`, `тотальная функция` | `module`, `total function` |
| `принимает`, `возвращает` | `accepts`, `returns` |
| `требует`, `обеспечивает` | `requires`, `ensures` |
| `пример`, `дано`, `ожидается` | `example`, `given`, `expected` |
| `разбор`, `случай`, `то` | `match`, `case`, `then` |
| `теорема`, `утверждаем`, `индукция по` | `theorem`, `claim`, `induction on` |
| `по предположению`, `следовательно доказано` | `by hypothesis`, `therefore proved` |

## 1. A function and a postcondition

Save this program as `change-before.flang`.

```flang refused
модуль «Till»

тотальная функция «Сдача»
  принимает внесено: неотрицательное, цена: неотрицательное
  возвращает число
  обеспечивает «сдача не отрицательна» результат не меньше 0
  пример «сто за девяносто»
    дано внесено равно 100
    дано цена равно 90
    ожидается 10
  внесено минус цена
```

The function `Сдача` (change) subtracts `цена` (price) from `внесено`
(amount paid). Both arguments are non-negative integers.

| Declaration | Meaning |
| --- | --- |
| `обеспечивает «name» condition` | A postcondition that must hold for every valid call. Here the result must be at least zero. |
| `пример` | A test case declared inside the function. |
| `неотрицательное` | An integer from 0 to 2⁵³−1 (spelled `nat` in English). |

The test passes because 100 − 90 = 10. Run the compiler to check the
postcondition.

```bash
flang check change-before.flang
```

```text
модуль «Till»: функций 1, из них с доказанным завершением 1; типов 0
…
FLANG_EXAMPLE: FLANG_PROPERTY: постусловие «сдача не отрицательна» функции «Сдача»
нарушено на входе внесено = 0, цена = 1 — посчитано вычислителем на этом входе
…
change-before.flang: не проверено — замечаний 1
```

The command exits with code 1. The compiler found a counterexample.
When the price is 1 and the customer pays 0, the function returns −1.
The word `вычислителем` means the compiler evaluated the function
on this input. The final line reports one error.

## 2. A precondition

The customer must pay at least the price of the item. Add a `требует`
clause immediately after `принимает` to state this requirement. Save
the revised program as `change.flang`.

```flang
модуль «Till»

тотальная функция «Сдача»
  принимает внесено: неотрицательное, цена: неотрицательное
  требует «денег хватает» цена не больше внесено
  возвращает число
  обеспечивает «сдача не отрицательна» результат не меньше 0
  пример «сто за девяносто»
    дано внесено равно 100
    дано цена равно 90
    ожидается 10
  внесено минус цена
```

The caller must satisfy the precondition declared by `требует`.
Run the check again with `--proof` to see the proof report.

```bash
flang check change.flang --proof
```

```text
модуль «Till»: функций 1, завершение доказано у 1
постусловие «сдача не отрицательна» функции «Сдача» — доказано
итог: постусловий и утверждений 1 — доказано 1, проверено только на тестах 0, не доказано 0
…
change.flang: проверено — доказано 1, проверено только на тестах 0, не доказано 0, ложно 0 (постусловий и утверждений 1); независимая проверка повторила … из 1 — код возврата 0
```

The command exits with code 0. The compiler proved the postcondition
for every pair of arguments that satisfies the precondition. The report
counts one proof, zero claims supported only by tests and zero unproved
claims. The last line adds the number of false claims and the result of
the independent check, described at the end of this page.

Try calling the function with a payment of 50 for an item priced at 90.

```bash
flang run change.flang --function Сдача --args '{"внесено": 50, "цена": 90}'
```

```text
доказано: утверждений 1
FLANG_PRECONDITION: не выполнено требование «денег хватает» функции «Сдача»
```

The command exits with code 1. The first line confirms that the module
has one proved claim. The second line identifies the failed precondition
`денег хватает` (enough money). The runtime rejects the arguments
before evaluating the function body.

## 3. Checking a recursive function without a theorem

Save the following recursive function as `total-before.flang`.

```flang
модуль «Till»

тотальная функция «Итог»
  принимает цены: список неотрицательное, доставка: число
  требует «доставка не отрицательна» доставка не меньше 0
  возвращает число
  обеспечивает «итог не отрицателен» результат не меньше 0
  пример «две покупки и доставка»
    дано цены равно [100, 50]
    дано доставка равно 30
    ожидается 180
  разбор цены
    случай пусто
      то доставка
    случай голова и хвост
      то голова плюс («Итог» от хвост и доставка)
```

`Итог` (total) takes a list of prices (`цены`) and a shipping cost
(`доставка`). The `разбор` expression matches the list against two
patterns. For an empty list, the result is the shipping cost. Otherwise
the function adds the first price to the total for the remaining items.

```bash
flang check total-before.flang --proof
```

```text
модуль «Till»: функций 1, завершение доказано у 1
постусловие «итог не отрицателен» функции «Итог» — проверено только на тестах (примеров 1)
итог: постусловий и утверждений 1 — доказано 0, проверено только на тестах 1, не доказано 0
…
total-before.flang: доказано не всё — доказано 0, проверено только на тестах 1, не доказано 0, ложно 0 (постусловий и утверждений 1); независимая проверка повторила 0 из 0 — код возврата 3
…
подробный отчёт: flang check total-before.flang --proof --explain
```

The command exits with code 3. The postcondition passed one test,
but the compiler could not prove it for all valid inputs. Add
`--explain` to see which rules the compiler used for the proofs it
found. Each postcondition has one of the following statuses.

| In the report | What it means | What happens at run time |
| --- | --- | --- |
| `доказано` (proved) | true for all inputs | the program has no check |
| `проверено только на тестах (примеров N)` (tested only, N tests) | passed on N tests, there is no proof | the condition is checked on every call |
| `не доказано` (not proved) | no proof and no tests | the condition is checked on every call |

If a postcondition lacks a proof, `flang run` exits with code 3
before executing the program. `flang run --trust` permits execution
and checks unproved postconditions at run time.

## 4. A proof by induction

To prove the postcondition by induction on the list, consider both
patterns in the function body.

- **Empty list.** The total equals the shipping cost. The precondition
  makes this amount non-negative.
- **Non-empty list.** Assume the total for the tail is non-negative.
  The head is a non-negative price by its type. Adding it to the total
  for the tail preserves the bound.

Write the two cases in a `теорема` declaration. Save the function
and the theorem together in `total.flang`.

```flang
модуль «Till»

тотальная функция «Итог»
  принимает цены: список неотрицательное, доставка: число
  требует «доставка не отрицательна» доставка не меньше 0
  возвращает число
  обеспечивает «итог не отрицателен» результат не меньше 0
  пример «две покупки и доставка»
    дано цены равно [100, 50]
    дано доставка равно 30
    ожидается 180
  разбор цены
    случай пусто
      то доставка
    случай голова и хвост
      то голова плюс («Итог» от хвост и доставка)

теорема «итог не отрицателен»
  дано цены: список неотрицательное
  дано доставка: число
  утверждаем результат не меньше 0
  индукция по цены
    случай пусто
      то по предположению
    случай голова и хвост
      то по предположению
  следовательно доказано
```

The compiler matches a theorem to a postcondition by name.

- `дано` (given) repeats the function parameters.
- `утверждаем` (claim) repeats the condition from `обеспечивает`.
- `индукция по цены` (induction on prices) covers both patterns.
- `по предположению` (by hypothesis) uses the precondition in the base
  case and the induction hypothesis for the tail in the recursive case.

```bash
flang check total.flang --proof
```

```text
модуль «Till»: функций 1, завершение доказано у 1
постусловие «итог не отрицателен» функции «Итог» — доказано индукцией
итог: постусловий и утверждений 1 — доказано 1, проверено только на тестах 0, не доказано 0
…
total.flang: проверено — доказано 1, проверено только на тестах 0, не доказано 0, ложно 0 (постусловий и утверждений 1); независимая проверка повторила 0 из 1 — код возврата 0
```

The command exits with code 0. The words `доказано индукцией`
mean that the compiler accepted the inductive proof. The result holds
for every list of prices and every non-negative shipping cost.

Run the function with two items and a shipping cost of 30.

```bash
flang run total.flang --function Итог --args '{"цены": [100, 50], "доставка": 30}'
```

```text
доказано: утверждений 1
180
```

## 5. A missing assumption in the base case

Make a copy of `total.flang` and remove the `требует` line. Keep the
theorem unchanged. Save the result as `total-broken.flang`.

```flang refused
модуль «Till»

тотальная функция «Итог»
  принимает цены: список неотрицательное, доставка: число
  возвращает число
  обеспечивает «итог не отрицателен» результат не меньше 0
  пример «две покупки и доставка»
    дано цены равно [100, 50]
    дано доставка равно 30
    ожидается 180
  разбор цены
    случай пусто
      то доставка
    случай голова и хвост
      то голова плюс («Итог» от хвост и доставка)

теорема «итог не отрицателен»
  дано цены: список неотрицательное
  дано доставка: число
  утверждаем результат не меньше 0
  индукция по цены
    случай пусто
      то по предположению
    случай голова и хвост
      то по предположению
  следовательно доказано
```

```bash
flang check total-broken.flang --proof
```

```text
FLANG_PROOF_INDUCTION_STEP в файле total-broken.flang, строка 23, столбец 10: шаг 1, база «пусто» теоремы «итог не отрицателен»: «по предположению» стоит в базе «пусто», где предположения индукции нет: … а предусловий у функции не объявлено ни одного… Полный текст: тот же вызов с ключом --explain.
…
total-broken.flang: не проверено — ведомость не печатается у программы с замечаниями
```

The command exits with code 1. Line 23 uses `по предположению` for the
empty list. There is no induction hypothesis in the base case, and the
function no longer requires a non-negative shipping cost. A negative
shipping cost would make the total negative. The compiler reports this
error and omits the proof report.

## What a proof does not give you

A proof says that the code meets the postcondition. Whether the postcondition
describes the task correctly is up to you. A function that always returns 0
would also pass the check `результат не меньше 0`.

The prebuilt packages include `checker`, a separate program that can
replay proofs. The final line of the `--proof` report shows the count
after `независимая проверка повторила`. With `checker` installed,
`change.flang` from step 2 reports `1 из 1` (one of one). For
`total.flang` from step 4, `checker` reports `0 из 1`. It cannot
yet replay this induction proof. This count does not affect the exit
code of `flang check --proof`.

The playground’s `check --proof` command cannot launch the native
`checker` executable. The replay count in that command’s output can
therefore differ from a local run. An ellipsis (`…`) marks omitted text
in the excerpts above.

## Next

- [How to read the proof report](how-proofs-work.html) — the other entries of
  the `--proof` output.
- [Theorems step by step](manual-proofs.html) — induction on a number and on
  your own type, a reference to the postcondition of another function.
- [The compiler rejected a proof](proof-refused.html) — what each
  `FLANG_PROOF_…` message means and how to fix it.
