# How to read the proof report

Run `flang check <file> --proof` to see which claims the compiler proved,
tested or left open. The examples use the default Russian output.
An ellipsis (`…`) marks omitted text.

## The short report

File `docs/examples/proofs/three-answers.flang`:

```flang insert docs/examples/proofs/three-answers.flang
модуль «Three answers»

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

тотальная функция «Удвоить»
  принимает х: целое
  возвращает число
  обеспечивает «результат чётный» (результат остаток от 2) равно 0
  пример «единица»
    дано х равно 1
    ожидается 2
  х умножить на 2

тотальная функция «Утроить»
  принимает х: целое
  возвращает число
  обеспечивает «результат кратен трём» (результат остаток от 3) равно 0
  х умножить на 3
```

```bash
flang check three-answers.flang --proof
```

```text
модуль «Three answers»: функций 3, завершение доказано у 3
постусловие «сдача не отрицательна» функции «Сдача» — доказано
постусловие «результат чётный» функции «Удвоить» — проверено только на тестах (примеров 1)
постусловие «результат кратен трём» функции «Утроить» — не доказано
итог: постусловий и утверждений 3 — доказано 1, проверено только на тестах 1, не доказано 1
three-answers.flang: доказано не всё — доказано 1, … ложно 0 (постусловий и утверждений 3); независимая проверка повторила 1 из 1 — код возврата 3
подробный отчёт: flang check three-answers.flang --proof --explain
```

| Line | What it says |
| --- | --- |
| `модуль …` | how many functions the file has and for how many termination is proved |
| `постусловие … — …` | the answer for one postcondition; one such line per postcondition |
| `итог: …` | the totals: proved, tested only, not proved |
| `<file>: …` | the overall answer, the same totals, the result of the independent check and the exit code («код возврата») |
| `подробный отчёт: …` | the command that shows rules and steps; printed when not everything is proved |

The overall answer starts with one of these words: `проверено` (checked) —
nothing is unproved, exit code 0; `доказано не всё` (not everything is
proved) — exit code 3. A third one, `доказывать нечего` (nothing to prove), is
covered in the section on termination.

«Независимая проверка повторила 1 из 1» reads "the independent check repeated
1 of 1": a separate program, `checker`, checked one proof of one again. If the
first number is less than the second, part of what was proved was checked by
the kernel alone. In detail:
[What you are trusting](trust.html#the-line-n-of-m-the-independent-check).

## `обеспечивает`: the postcondition and the three answers

`three-answers.flang` has all three answers:

| In the output | What it means | At run time |
| --- | --- | --- |
| `доказано` | proved: true for all inputs of the declared types | no check, if the function has a `пример` |
| `доказано индукцией` | the same; the proof went by induction over an argument | the same |
| `проверено только на тестах (примеров N)` | tested only: passed on N tests of the function; nothing is known about other inputs | a check on every return |
| `не доказано` | not proved: neither a proof nor tests | a check on every return |

The last two postconditions of the file are true: a doubled integer is even, a
tripled one is a multiple of three. The kernel did not derive them. What to do
about it: [When it is not proved](proof-refused.html).

A fourth case is a postcondition that is false on an input the compiler found.
That is the error `FLANG_PROPERTY` with exit code 1, and no report is printed.

## Termination of functions

The word `тотальная` (total) before a function demands a proof that it
terminates on every input. The file `docs/examples/proofs/termination.flang`
has five functions, one for each way of proving it:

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
flang check termination.flang --proof
```

```text
модуль «Termination»: функций 5, завершение доказано у 3, без доказательства завершения: 2
законов: проверено только на тестах 0, без доказательства 1
…
termination.flang: доказывать нечего — … — код возврата 3
```

Line one: 5 functions, termination proved for 3, without a termination proof 2.
For the last two the compiler left a run-time check in the code. The line
«без доказательства 1» (without proof: 1) is about the function «Шагов до
края»: its termination is accepted without proof. The file has no
postconditions, so the overall answer is «доказывать нечего», and the exit
code 3 is caused by that function.

The detailed report shows the method for each function:

```bash
flang check termination.flang --proof --explain
```

```text
чем несётся обещание «тотальная»:
  «Вдвое»            доказано композицией: рекурсии нет, …
  «Сумма списка»     доказано структурой: аргумент 1 («ряд») на каждом витке становится частью себя; … сторожа нет
  «Отсчёт»           доказано точным шагом: аргумент 1 («н») объявлен натуральным и убывает на 1; … сторожа нет
  «Отсчёт дробного»  доказано постоянным шагом: … на IEEE-754 шаг не всегда меняет число, поэтому сторож, 1 место
  «Шагов до края»    доказано объявленной мерой: убывает «край» минус «место»; спуск ядром не выведен — на веру: … 1 место
```

The heading reads "what proves termination". The word `сторож` in the output
is a run-time check, «виток» is one recursive call, `на веру` is "without
proof".

| In the output | What it means | Run-time check |
| --- | --- | --- |
| `композицией` | no recursion | no |
| `структурой` | the recursive call gets a part of the argument: the tail of a list, a field | no |
| `точным шагом` | an argument of type `неотрицательное` (nat) decreases by 1 | no |
| `постоянным шагом` | an argument of type `число` (number) decreases by a constant | yes |
| `объявленной мерой` | the expression in the `убывает` (decreases) line decreases | yes |

`число` is binary64. For some values above 2⁵³, subtracting one rounds
back to the original value. In the last two examples, generated code checks
for progress at run time.

A declared measure can also be proved statically. In this example the
compiler could not establish that it decreases. See
[Declared measures and termination](trust.html#declared-measures-and-termination).

A function whose recursive call does not decrease an argument is the error
`FLANG_NOT_TOTAL`, and no report is printed. If the function really may run
forever, remove the word `тотальная`.

## The detailed report

The key `--explain` replaces the short report with a detailed one. It is
written in the compiler's internal words. Its headings for
`three-answers.flang`:

```bash
flang check three-answers.flang --proof --explain
```

```text
── ведомость доказательства модуля «Three answers» ──
слова ведомости, и они не взаимозаменяемы:
…
чем несётся обещание «тотальная»:
…
что высказано и чем это несётся:
…
итог:
…
чем получен каждый шаг (правило и основания — строками записи доказательства):
…
three-answers.flang: независимо, сверщиком, проиграно 1 из 1 доказанных; на слове ядра 0 — код сверщика 0
three-answers.flang: НЕ ПРОВЕРЕНО — утверждений 3: доказано 1, … — код возврата 3
```

| In the detailed report | What it is |
| --- | --- |
| `ведомость доказательства` | the proof report |
| `слова ведомости` | a glossary of answers, the same for every file |
| `чем несётся обещание «тотальная»` | what proves the termination of each function |
| `законы` | laws of declared structures: `моноид`, `монада` |
| `что высказано и чем это несётся` | the answer for each postcondition |
| `принято на веру` | what is accepted without proof |
| `итог` | counters for the file |
| `чем получен каждый шаг` | the steps of each proof |
| `сетка N` | tested only; N is the number of tests |
| `объявлено, не доказано` | not proved |
| `сверщик`, `проиграно 1 из 1` | the `checker` program repeated one proof of one |
| `сторожей в рантайме` | how many termination checks remain in the code |

### What proved a postcondition

```text
что высказано и чем это несётся:
  постусловие «сдача не отрицательна» функции «Сдача» — доказано по объявленным типам аргументов: цель сведена правилом «неотрицательность по построению» …
  постусловие «результат чётный» функции «Удвоить» — сетка 1 значение (примеры функции): нарушений на них нет: … Это не доказательство …
  постусловие «результат кратен трём» функции «Утроить» — объявлено, не доказано: ни теоремы, ни примеров. …
```

After the word «доказано» come the method and the name of the kernel rule:

| In the output | What it means |
| --- | --- |
| `по объявленным типам аргументов` | types and preconditions were enough, no theorem needed |
| `сведением цели с телом функции` | the postcondition was obtained from the function body |
| `индукцией по «Т»` | induction over the values of type «Т» |
| `терм принят ядром, N шагов` | a theorem written in the file was checked |

### Counters

```text
итог:
  функций 3: тотальных 3, обычных 0
  обещание несёт: композиция 3, структура 0, точный шаг 0, постоянный шаг 0, объявленная мера 0
  сторожей в рантайме: 0 мест
  законов на сетке: 0 (значений в сетках 0); на веру: 0
  утверждений 3: доказано 1 (из них без теоремы 1, объявленным типом 1), сетка 1, объявлено, не доказано 1
```

- line one: all three functions are declared with the word `тотальная`;
- line two: the way termination is proved, as the number of functions per way;
- line three: how many termination checks remain in the code;
- line four: laws of structures; this file has none;
- line five: of three postconditions one is proved, one passed on tests only,
  one has nothing.

### Proof steps

```text
чем получен каждый шаг (правило и основания — строками записи доказательства):
  утверждение «сдача не отрицательна» функции «Сдача» строка 7
    правило «неотрицательность по построению»
    вывод цель ⟨результат не меньше 0⟩
    вывод 1 Н3 ⟨цена не меньше 0⟩ строка 4
    …
    вывод 5 Разв2 ⟨результат не меньше 0⟩ из 4 строка 12
```

Each `вывод` line is one step: a number, a short rule name, the fact obtained
and what it was obtained from. `строка 4` is a line of the source, `из 4` is
the step with that number. Step 1 takes from the type `неотрицательное` that
the price is at least zero. Step 5 puts the function body in place of the word
`результат`.

Save the steps with `--record <file>`. See the [proof record
format](record-format.html) for the meaning of each field.

## Exit codes

A syntax error, type error or refuted postcondition gives exit code 1.
Code 2 means that a requested check is unsupported. For example, the
compiler needs a definition of morphism equality to check associativity
in a [category](categories.html). Otherwise, the exit code depends on
the flags and on the evidence available for each claim.

| Command | Treatment of unproved claims |
| --- | --- |
| `flang check file` | An unproved postcondition alone does not cause a failure. The command can return 0 even if only examples have been checked. |
| `flang check file --strict` | Returns 3 if at least one claim remains unproved. |
| `flang check file --proof` | Returns 3 if a claim remains unproved, a law was only tested, or termination was accepted without a proof. |
| `flang check file --proof --strict` | Returns 3 under the same conditions as `--proof` and also if there are no claims to prove. |
| `flang check file --proof --independent` | Returns 3 under the same conditions as `--proof` and also if independent verification cannot replay at least one proof. |

Use `flang check file --proof --strict` in CI to require a nonempty
set of proved claims. Add `--explain` to inspect individual proof steps.
The [command reference](cli.html#check) lists other exit codes.

## The report for programs

`flang check file --proof --json` prints the report as one line of JSON.
Postconditions are in the array `claims`, the answer in the field `verdict`:
`proved`, `grid` for tested only, `declared` for not proved. Termination of
functions is in the array `functions`, the counters in `totals`.

## Next

- [When it is not proved](proof-refused.html) — what to do with the answers
  «проверено только на тестах» and «не доказано».
- [What you are trusting](trust.html) — what stands behind the word «доказано».
- [What the kernel can do](what-the-kernel-accepts.html) — which postconditions
  are proved without a theorem.
