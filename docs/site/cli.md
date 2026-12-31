# Command reference

Use `flang check` to validate a file, `flang test` to run examples and
`flang run` to call a function. Select a command below for its arguments,
options, output and exit codes. The [full help text](#the-full-help-text)
is also available with `flang --help`.

## Cheat sheet

| Command | What it does | Typical call |
| --- | --- | --- |
| [`check`](#check) | checks a program: parsing, types, termination, proofs, examples | `flang check привет.flang` |
| [`test`](#test) | runs only the examples (`пример`) | `flang test привет.flang` |
| [`run`](#run) | computes one function and prints the value | `flang run привет.flang Удвоить 21` |
| [`emit`](#emit) | generates code in one of the {{цели.поАнглийски}} target languages | `flang emit привет.flang --target js --out out` |
| [`ast`](#ast) | prints the parsed program as a JSON tree | `flang ast привет.flang --pretty` |
| [`tokens`](#tokens) | shows what the lexer made of each word | `flang tokens привет.flang` |
| [`lint`](#lint) | compares line length and conditional depth with the limits in `.flangrc` | `flang lint scripts/` |
| [`facts`](#facts) | checks claims against data in a JSON file | `flang facts привет.flang --facts факты.json --claims '["…"]'` |
| [`io`](#io) | runs a program that works with files, processes, the network or the terminal | `flang io план.flang --pretty` |
| [`lock`](#lock) | prints a lock file: the sources of every imported module in one JSON | `flang lock привет.flang > flang.lock` |
| [`package`](#package) | builds a package: a lock file plus a name, a version and the list of what is proved | `flang package привет.flang > привет.flang-package` |
| [`new`](#new) | creates the directory of a new package | `flang new проба` |
| [`run-script`](#run-script) | runs a short project command from `.flangrc` | `flang run-script site:build` |
| [`repl`](#repl) | the interactive shell | `flang repl привет.flang` |
| [`lsp`](#lsp) | the language server for an editor | `flang lsp --stdio` |

Calls without a command:

| Call | What it does |
| --- | --- |
| `flang` | in a terminal, the same shell as `flang repl` |
| `flang --help` | the list of commands |
| `flang <command> --help` | every flag of a command |
| `flang --version` | the version |
| `flang --machine [<file>]` | facts about the machine: the number of cores and the evaluation speed |
| `flang --mcp-mode` | a server for an AI assistant over standard input and output; `flang --mcp-mode --help` explains how to register it |

Three flags work with every command. They limit the compiler itself for this
one run:

| Flag | What it sets |
| --- | --- |
| `--depth-limit N` (`--предел-глубины`) | the call depth limit |
| `--step-limit N` (`--предел-шагов`) | the step limit; when it runs out, the error is `FLANG_RECURSION_LIMIT`, exit `1` |
| `--memory-limit N` (`--предел-памяти`) | the memory limit in bytes or with a letter K, M, G, T; `0` means no limit. For `check`, `test` and `run` the default is three quarters of the machine's memory. At the limit the run stops with exit `5` and names the function and the step count |

A long run prints a progress line `шагов N из M …` (steps N of M) to the error
stream.

Most examples below use the file `docs/examples/cli/double.flang` from the
repository. `привет.flang` is a copy of it under a short name.

```flang insert docs/examples/cli/double.flang
module «Hello»

total function «Удвоить»
  accepts н: number
  returns number
  example «Двадцать один»
    given н equals 21
    expected 42
  н plus н
```

The compiler prints its messages in Russian unless `FLANG_LANG` says otherwise;
the outputs below are shown as printed and explained under each block.

## Exit codes

| Code | What it means |
| --- | --- |
| `0` | done, no errors |
| `1` | the program did not pass the check. For `test`, an example failed; for `facts`, a claim was refuted; for `io`, the plan itself ended with an error |
| `2` | a call error: unknown flag, wrong value, no such file. For `check`, also a program with processes that was not checked completely |
| `3` | done, but not everything was checked or proved; the output names what. With the same code `run` and `io` refuse to start a program with unproved postconditions |
| `4` | some checks did not run (`check --fast`) |
| `5` | the run was stopped at the memory limit |

`run-script` returns the exit code of the command it started.

In a build script, tell `1` from `3`: with `1` the work is not done; with `3` it
is done, but not everything is proved.

## The input file: four extensions

| Extension | Why |
| --- | --- |
| `.flang` | the main one |
| `.fp` | short, no keyboard layout switch |
| `.фп`, `.фланг` | a file name entirely in one alphabet |

All four are equal. Commands take the file by path, so `check`, `run` and the
others accept any other name too. The exception is `flang test`: it treats an
argument without one of the four extensions as a directory or a pattern, see
[test](#test).

```bash
$ flang test привет.фп
привет.фп: примеров 1, прошло 1, не прошло 0
```

The line reads: 1 example, 1 passed, 0 failed.

## check

Checks a program: parsing, names, types, termination, proofs of postconditions
and examples. Run it after every change.

```bash
flang check <file.flang> [--proof [--json] [--strict] [--independent] [--record <file>]]
                          [--fast] [--explain] [--step-limit N] [--depth-limit N]
```

| Flag | What it does |
| --- | --- |
| `--proof` | prints the proof report: for each function, whether termination is proved; for each postcondition, whether it is proved, only tested or not proved. If not everything is proved, exit `3` |
| `--json` | with `--proof`: the same report as JSON. Without `--proof` it is a call error, exit `2` |
| `--strict` (`--строго`) | exit `0` only when every postcondition is proved and there is at least one. For CI. Details [below](#proof-and-strict). Together with `--fast` it is a call error |
| `--independent` (`--независимо`) | with `--proof`: exit `0` only if the independent check repeated every proof; otherwise exit `3` |
| `--record <file>` (`--записать`) | with `--proof`: write the proofs themselves to a file. A separate program, `checker`, re-checks it |
| `--record-version 2` | with `--record`: write the file in the second version of the format, with English keys ([Proof record](record-format.html)); without the flag, the first |
| `--explain` (`--подробно`) | with `--proof`, shows the full report, including the rules tried and any open induction cases |
| `--fast` (`--быстро`) | only names, types, exhaustiveness of `разбор` (match) and termination. Proofs and examples do not run; the output lists what was skipped, exit `4`. Together with `--proof` it is a call error |
| `--step-limit N` (`--предел-шагов`) | raise the step limit for this run; needed for `--proof --json` on very large files. `check` has no `--max-steps` flag |
| `--depth-limit N` (`--предел-глубины`) | raise the call depth limit for this run. `emit` has a similar flag, `--max-depth`, but that one writes the limit into the generated program |
| `--memory-limit N` (`--предел-памяти`) | the memory limit; at the limit, exit `5` |

| Code | What it means |
| --- | --- |
| `0` | no errors |
| `1` | the program did not pass the check. A counterexample found for a postcondition (`FLANG_EXAMPLE`) belongs here too |
| `2` | the program has processes, supervision or `прогон` (scenario) blocks: they are not checked completely, and the output names what was not checked. Also a call error |
| `3` | with `--proof` or `--strict`: no errors, but not every postcondition is proved |
| `4` | with `--fast`: some checks did not run |
| `5` | the run was stopped at the memory limit |

In a terminal, `check` reports the outcome and the fraction of functions
proved to terminate. Both warnings here concern numeric types. Use
`--explain` to see the second location.

```text
$ flang check docs/examples/cli/double.flang
FLANG_DEPRECATED   2   проверьте типы чисел и деление
  docs/examples/cli/double.flang:4:14
  Все места   добавьте --explain
Проверка пройдена   docs/examples/cli/double.flang
  Завершение функций     1/1
```

The proof count includes postconditions and assertions. “Examples only”
marks claims that still need a proof. Use `check --proof` to inspect
individual guarantees and the count replayed by the independent checker.
Use `test` to run the examples separately.

For `check`, `test` and `emit`, set `FLANG_OUTPUT=human` in a build log or
`FLANG_OUTPUT=classic` in a terminal. Redirection preserves the original
format by default. For machine processing use
`flang check file.flang --proof --json`.

The check failed. The file `docs/examples/cli/bad.flang` declares
`returns string`, and the function body gives a number. The output names the
error code, the line and the column:

```text insert output: check docs/examples/cli/bad.flang
$ flang check docs/examples/cli/bad.flang
модуль «Bad»: функций 1, из них с доказанным завершением 1; типов 0
FLANG_TYPE в файле docs/examples/cli/bad.flang, строка 6, столбец 5: функция «Удвоить» объявлена как строка, а тело даёт число
предупреждений FLANG_DEPRECATED: 1 — смысл этих мест изменится в выпуске, который сменит смысл чисел; код возврата они не меняют; места — с «--explain», заглушить — «--silence FLANG_DEPRECATED»
docs/examples/cli/bad.flang: не проверено — замечаний 1
$ echo $?
1
```

Every `FLANG_…` code and how to fix it is in the
[Diagnostics reference](diagnostics.html).

### `--proof` and `--strict`

Plain `flang check` counts how many postconditions are proved, but the exit code
does not depend on it. `--proof` and `--strict` turn an unproved one into exit
`3`.

`чётное.flang` — the postcondition is true, but it has no proof, only three
examples:

```flang
модуль «Чётное»

тотальная функция «Удвоить»
  принимает н: нат
  возвращает число
  обеспечивает «удвоенное чётно» (результат остаток от 2) равен 0
  пример «ноль»
    дано н равно 0
    ожидается 0
  пример «два»
    дано н равно 2
    ожидается 4
  пример «семь»
    дано н равно 7
    ожидается 14
  н плюс н

тотальная функция «Ответ»
  возвращает число
  «Удвоить» от 21
```

```bash
$ flang check чётное.flang
модуль «Чётное»: функций 2, из них с доказанным завершением 2; типов 0
чётное.flang: проверено — доказано 0, проверено только на тестах 1, не доказано 0 (постусловий и утверждений 1); замечаний нет
$ echo $?
0
$ flang check чётное.flang --proof
модуль «Чётное»: функций 2, завершение доказано у 2
постусловие «удвоенное чётно» функции «Удвоить» — проверено только на тестах (примеров 3)
итог: постусловий и утверждений 1 — доказано 0, проверено только на тестах 1, не доказано 0
чётное.flang: доказано не всё — доказано 0, проверено только на тестах 1, не доказано 0, ложно 0 (постусловий и утверждений 1); независимая проверка повторила 0 из 0 — код возврата 3
подробный отчёт: flang check чётное.flang --proof --explain
$ echo $?
3
```

The `--proof` report names the outcome of each postcondition, then the total
for the file: here one postcondition, only tested on 3 examples, so "not
everything is proved" (`доказано не всё`). `независимая проверка повторила K
из N` says how many proofs the `checker` program confirmed. If it is absent,
the line says so, and the exit code does not change.

When a function matches on a parameter, `--proof --explain` lists the induction
cases that remain unproved. To see an example, run this command from the
repository root.

```bash
flang check flang/proof/probes/settled-kernel-issues/programs/read-after-write.flang --proof --explain
```

The function `«Записать»` replaces a list element. The checker proves that
the length stays the same. The second postcondition still needs a proof
that reading the same index returns the value just written. The line
`шаг «голова и хвост»` identifies the induction step for a nonempty list.
The command exits with code `3`.

The last output line and the exit code:

| What the file has | `check` | `check --strict` | `check --proof` | `check --proof --strict` |
| --- | --- | --- | --- | --- |
| every postcondition is proved | `0` | `0` | `проверено`, `0` | `0` |
| no postconditions | `0` | `0` | `проверено`, `0` | `3` |
| a postcondition is only tested | `0` | `3` | `доказано не всё`, `3` | `3` |
| a postcondition has neither a proof nor examples | `0` | `3` | `доказано не всё`, `3` | `3` |
| the program has errors | `1` | `1` | no report, `1` | no report, `1` |

`--strict` without `--proof` prints the same as plain `check` and differs only
in the exit code. `--proof --strict` prints the full report, and its final line
holds one of four outcomes:

```text
ДОКАЗАНО                                          every postcondition is proved
НЕ УДАЛОСЬ ДОКАЗАТЬ — ПРОВЕРЕНО ВПУСТУЮ           no postconditions
НЕ УДАЛОСЬ ДОКАЗАТЬ — ОПОРА НЕ СУДИЛАСЬ           a postcondition is only tested
НЕ УДАЛОСЬ ДОКАЗАТЬ — ОБЪЯВЛЕНО, НЕ ДОКАЗАНО      neither a proof nor examples
```

The same line counts postconditions in other words: `сетка N` — only tested;
`объявлено, не доказано` — neither a proof nor examples.

To reject a file with no claims in CI, use `--proof --strict`. This
combination returns code 3 when there is nothing to prove.

### A false postcondition

A false postcondition is found by plain `check`, without flags. In
`docs/examples/cli/grid.flang` both examples pass, and the postcondition is
false:

```flang refused insert docs/examples/cli/grid.flang
модуль «Grid»

тотальная функция «Удвоить»
  принимает н: неотрицательное
  возвращает число
  обеспечивает «не больше ста» результат не больше 100
  пример «один»
    дано н равно 1
    ожидается 2
  пример «десять»
    дано н равно 10
    ожидается 20
  н плюс н
```

```bash
$ flang check docs/examples/cli/grid.flang
модуль «Grid»: функций 1, из них с доказанным завершением 1; типов 0
FLANG_EXAMPLE: FLANG_PROPERTY: постусловие «не больше ста» функции «Удвоить» нарушено на входе н = 2147483647 — посчитано вычислителем на этом входе
docs/examples/cli/grid.flang: не проверено — замечаний 1
$ echo $?
1
```

`check` named the input on which the postcondition is violated (`нарушено на
входе н = 2147483647`). If the function is started past the check, the
postcondition is checked at run time:

```text insert output: run docs/examples/cli/grid.flang --function «Удвоить» --args '{"н":100}' --trust
$ flang run docs/examples/cli/grid.flang --function «Удвоить» --args '{"н":100}' --trust
на веру: доказанность не считалась — запуск по ключу --trust
FLANG_PROPERTY: нарушено свойство «не больше ста» функции «Удвоить»
$ echo $?
1
```

The first line says the proofs were not checked because of `--trust`.

## test

Runs the examples (`пример`) declared inside functions. First it makes the same
checks as `check`: an example that passes in a program with a type error means
nothing.

```bash
flang test <file.flang | directory | pattern> [--no-check] [--json] [--ledger]
                                              [--max-steps N] [--max-depth N]
```

| Flag | What it does |
| --- | --- |
| `--no-check` | do not check the program, only run the examples — while it is still being edited |
| `--json` | the result as one line of JSON |
| `--ledger` | one line per file, tab-separated — to compare runs with `diff` |
| `--max-steps N` | the evaluation step limit |
| `--max-depth N` | the call depth limit |
| `--memory-limit N` | the memory limit; at the limit, exit `5` |

| Argument | What is taken |
| --- | --- |
| ends in `.flang`, `.fp`, `.фп` or `.фланг` | one file |
| any other name | a directory, with everything nested in it |
| contains `*` or `?` | files by pattern; quote the pattern so that the shell does not expand it |

```bash
flang test flang/stdlib/
flang test 'docs/examples/**/*.flang'
```

| Code | What it means |
| --- | --- |
| `0` | every file was taken, every example passed |
| `1` | an example failed or a file was not taken |
| `2` | a call error; this includes a missing file and a pattern that matches no file |

```text insert output: test docs/examples/cli/double.flang
$ flang test docs/examples/cli/double.flang
docs/examples/cli/double.flang: примеров 1, прошло 1, не прошло 0
```

For a failed example both the expected and the actual value are printed. A long
value is cut at 200 characters, and its full length is given.

A `прогон` block describes a scenario over processes. `flang test` executes it
and counts it as one example; a block with a false expectation gives exit `1`:

```text insert output: test flang/concurrency/examples/counter.flang
$ flang test flang/concurrency/examples/counter.flang
flang/concurrency/examples/counter.flang: примеров 4, прошло 4, не прошло 0
```

## run

Computes one function and prints the value. `flang` computes it itself: neither
a C compiler nor Node is needed.

```bash
flang run <file.flang> «Name» [arguments] [--max-steps N] [--max-depth N]
                       [--trust] [--unproven refuse|warn|allow] [--cost]
```

The function name is the first word after the file. Arguments are written as
literals of the language. `зажать.flang`:

```flang
модуль «Зажать»

тотальная функция «Зажать»
  принимает н: число, низ: число, верх: число
  возвращает число
  пример «выше верха»
    дано н равно 12
    дано низ равно 0
    дано верх равно 9
    ожидается 9
  если н меньше низ
    то низ
    иначе если н больше верх то верх иначе н
```

```bash
$ flang run зажать.flang Зажать 12 0 9
доказано: утверждений 0
9
$ flang run зажать.flang Зажать верх=9 н=12 низ=0
доказано: утверждений 0
9
```

The line `доказано: утверждений 0` (proved: 0 claims) goes to the error stream:
the program has no unproved postconditions. The second line is the value.

| How the argument is given | What happens |
| --- | --- |
| `12 0 9` | values go to the parameters in declaration order |
| `низ=0` | the value goes to the named parameter; the name may be written in guillemets: `«низ»=0` |
| `12 верх=9 низ=0` | mixed: values without a name go, in order, to the parameters not given by name |
| not given, input and output are a terminal | `flang` asks for the missing parameter by name and type (`верх: число = `) and repeats the question if the answer does not fit |
| not given, input or output is not a terminal | no questions: error `FLANG_TYPE`, exit `1` |

A value is a literal of the language: a number, a string in quotes, a list
`[1, 2, 3]`, `запись «Точка» с «икс» равным 3 и «игрек» равным 4`,
`вариант «Круг» с «радиус» равным 5`. A literal with spaces is quoted for the
shell as a whole. A string parameter also accepts a bare word: `слово=дом`
means `"дом"`.

An extra value, an unknown parameter name, a name given twice and a value that
does not read as a literal are call errors, exit `2`.

| Flag | What it does |
| --- | --- |
| `--function «Name»` | the function name as a flag instead of a word after the file |
| `--args '{…}'` | arguments as a JSON object by parameter names, for example `'{"н":21}'`. Together with word arguments it is a call error |
| `--max-steps N` | the evaluation step limit |
| `--max-depth N` | the call depth limit of the computed program. The compiler's own limit is `--depth-limit` |
| `--memory-limit N` | the memory limit; at the limit, exit `5` |
| `--cost` (`--цена`) | after the value, a line to the error stream: the step count, the peak memory of the process in bytes and the seconds, for example `цена прогона: шагов 16, пик памяти 24076288 байт, секунд 0.051376` |
| `--trust` (`--на-веру`) | run even if postconditions are not proved. The proofs are then not checked at all, and the output says so |
| `--unproven <word>` (`--недоказанное`) | what to do when postconditions are not proved: `refuse` — do not run (the default), `warn` — report and run, `allow` — the same as `--trust`. In Russian: `отказ`, `предупреждение`, `разрешение` |

### Argument checking

Arguments are checked against the declared types, then against the `требует`
preconditions. If the check fails, the function is not computed, exit `1`:

```bash
$ flang run docs/examples/rosetta/factorial.flang Факториал н=-3
доказано: утверждений 0
FLANG_TYPE: вызов функции «Факториал»: аргумент «н»: -3 вне неотрицательное
$ echo $?
1
```

The message says that the argument `н`, −3, is outside the type
`неотрицательное` (non-negative). A violated precondition gives the error
`FLANG_PRECONDITION` with the name of the precondition.

### An unproved program does not run

Before computing, `run` checks the proofs in everything the program uses, not
only in this file. The result is one line to the error stream:
`доказано: утверждений N` or `не доказано: …`. In the second case nothing is
computed, exit `3`. On `чётное.flang` from the [check](#check) section:

```bash
$ flang run чётное.flang Ответ 2>&1 | head -1
не доказано: утверждений 1: доказано 0, сетка 1, на веру 0 — запуск только по явному согласию: --на-веру
$ echo $?
3
$ flang run чётное.flang Ответ --unproven warn
не доказано: утверждений 1: доказано 0, сетка 1, на веру 0 — запуск по ключу --unproven warn
42
```

`сетка 1` means one postcondition is only tested. After that line the output
lists the unproved postconditions by name.

There are four ways to allow the run; the first one that is set wins:

1. the flag `--trust` or `--unproven`;
2. the environment variable `FLANG_UNPROVEN`;
3. the line `unproven = warn` in `.flangrc`
   ([settings guide](https://github.com/digitable-lol/flang/blob/main/docs/guide/settings.md#what-to-do-with-an-unproved-program));
4. the default, `refuse`.

The line before the value names what allowed the run. An unknown value is a
call error, exit `2`.

| Code | What it means |
| --- | --- |
| `0` | the value is printed |
| `1` | the arguments failed the check, a postcondition was violated, the step or depth limit ran out, or the program did not pass the type check |
| `2` | a call error |
| `3` | postconditions are not proved, the program was not started |
| `5` | the memory limit |

## emit

Generates code in a target language. All {{цели.поАнглийски}} targets are built
into `flang`. The directory from `--out` is created automatically, with the
subdirectories of the target.

```bash
flang emit <file.flang> --target c|cpp|go|rust|java|js|ts|elixir|python|csharp
                        [--out directory | --file name] [--cli|--no-cli] [--repl]
                        [--runtime directory] [--index-base 0|1]
                        [--max-steps N] [--max-depth N] [--no-check]
                        [--no-postconditions]
```

| Flag | What it does |
| --- | --- |
| `--target <target>` | `c`, `cpp`, `go`, `rust`, `java`, `js`, `ts`, `elixir`, `python`, `csharp`. Required |
| `--out directory` | write all files to the directory |
| `--file name` | print one of the target's files to standard output, for example `--file program.js`. An unknown name gives exit `2` and the list of names |
| `--cli`, `--no-cli` | whether to generate the command-line launcher |
| `--repl` | also generate an interactive shell. Target `c` only |
| `--protocol file` (`--протокол`) | target `c` only: also write a translation log — what each construct became and by which rule |
| `--freestanding` | target `c` only: C without libc — for an OS kernel, a boot loader and firmware; see [C without libc](c-without-libc.html) |
| `--runtime directory` | where the runtime sources of the target are |
| `--index-base 0\|1` | declare whether the program counts indexes from zero or from one |
| `--max-steps N` | the step limit written into the generated code |
| `--max-depth N` | the call depth limit written into the generated code |
| `--no-check` | do not run the proof kernel. Parsing, names, types and termination are checked anyway |
| `--no-postconditions` | do not generate run-time checks of postconditions. They are still proved; the header of the generated file reports the flag. Checks of preconditions and termination and the step and depth limits stay |

What is checked before generation:

- Without flags, `emit` makes the same checks as `flang check`, except the
  examples. On an error no file is written, exit `1`.
- With `--no-check`, postconditions are not proved. Each one stays in the code
  as a run-time check, so the code is larger and slower. A wrong proof is not
  detected this way: run `flang check` separately.
- `emit` does not run the examples and says so. Run `flang test`.

A program with processes is generated only for `c`, `elixir`, `js` and `ts`.
For the other targets `emit` ends with exit `1`.

| Code | What it means |
| --- | --- |
| `0` | generated, everything checked |
| `1` | the program did not pass the check; nothing is written |
| `2` | a call error: no such target, no file, a wrong flag value |
| `3` | generated, but not everything was checked; the output names what was skipped |

```bash
$ flang emit привет.flang --target c --out out
напечатано файлов 6, байт 630504, в out
проверено перед печатью — разбор, типы, завершаемость и ядро доказательств.
ПРИМЕРЫ НЕ ПРОГНАНЫ: …
flang test <файл>
$ ls out
Makefile  flang_cli.c  flang_runtime.c  flang_runtime.h  hello.c  hello.h
```

The output says: six files were written; the program was checked before
generation; the examples were not run.

File names:

| Module name | Files |
| --- | --- |
| in Latin letters: «Hello», «Report» | after the module name: `hello.c`, `report.c`; for Java, `Report.java` |
| in Cyrillic, «Привет» | `program.*`; the class in Java and C# is `FlangProgram`. The name is not transliterated |

The generated launcher checks arguments against the declared types the same way
`flang run` does.

An unknown target gives exit `2` and the list of targets:

```text insert output: emit docs/examples/cli/double.flang --target нету
$ flang emit docs/examples/cli/double.flang --target нету
flang emit: цели «нету» у этой сборки flang нет — целей здесь ДЕСЯТЬ — «c», «cpp», «go», «rust», «java», «js», «ts», «elixir», «python», «csharp».
Невтащенных целей больше нет: все десять живут в замыкании этой сборки, и
печатает их она сама, без Node.
$ echo $?
2
```

## ast

Prints the parsed program together with the imported modules as a JSON tree. It
is the same tree the code generator receives.

```bash
flang ast <file.flang> [--pretty]
```

| Flag | What it does |
| --- | --- |
| `--pretty` | two-space indentation |

Types and termination are not checked here: the tree shows what was read, not
what is correct. Exit `1` only on a parse error or a module that is not found.

```bash
$ flang ast привет.flang --pretty | head -8
{
  "flang": 1,
  "module": "Hello",
  "types": [],
  "functions": [
    {
      "name": "Удвоить",
      "total": true,
```

## tokens

Prints the token stream: what the lexer read, before parsing. It answers the
question of what a word becomes if you write it. A word in a comment, in a
string literal or inside a name in guillemets never becomes a keyword, so
`grep` does not help here.

```bash
flang tokens <file.flang> [--json] [--pretty]
flang tokens --keyword «phrase»
```

| Flag | What it does |
| --- | --- |
| `--json` | JSON: each token has `kind`, `value`, `text`, `quoted` and a `span` with line and column |
| `--pretty` | indented JSON; turns `--json` on |
| `--keyword «phrase»` | whether this is a keyword. Several words are checked as one phrase. No file is given with this flag |

On a lexer error (an unclosed quote, uneven indentation) the exit code is `1`.
The JSON is printed anyway: `tokens` is empty, `diagnostics` is filled.

```bash
$ flang tokens привет.flang | head -4
1:1	слово module
1:8	ёлочка Hello
1:15	/
3:1	слово total

$ flang tokens --keyword 'код символа'
«код символа» — ключевое слово, конструкция «charCode»

$ flang tokens --keyword 'элемент или беда'
«элемент или беда» — не ключевое слово языка: одним ключевым токеном лексер это не отдаёт
```

Each line is `line:column`, the token kind and its text. `слово` is a word,
`ёлочка` is a name in guillemets, `/` is the end of a line. The last two
answers read "is a keyword, construct «charCode»" and "is not a keyword".

## lint

Measures two values in the sources and compares them with the limits in
`.flangrc`:

| Value | `.flangrc` key | What is counted |
| --- | --- | --- |
| line length | `max-line-length` | characters, not bytes: `«Сумма»` is seven characters. The line break is not counted, a tab is one character |
| conditional depth | `max-conditional-depth` | how many `если` (if) and `разбор` (match) are nested in one another in a function body |

```
max-line-length = 120
max-conditional-depth = 2
lint = refuse
```

No key means no limit: a project without these lines has no findings.
`lint = refuse` (the default) makes a finding exit `1`; `lint = warn` makes it
exit `0`.

### Calling it

```bash
flang lint [<path>…] [--max-line-length N] [--max-conditional-depth N]
           [--warn | --refuse] [--tsv]
```

| Flag | What it does |
| --- | --- |
| `--max-line-length N` | the line length limit for this run |
| `--max-conditional-depth N` | the conditional depth limit for this run |
| `--warn`, `--refuse` | the same as `lint = warn` and `lint = refuse` |
| `--tsv` | one finding per line, tab-separated, without the summary line |

A path is a file or a directory; without a path the working directory is taken.
In a directory everything nested is walked, except names that start with a dot.
Files with the extensions `.flang`, `.fscript`, `.fp`, `.фп`, `.фланг` are
taken. A named file with another extension is skipped, and the output says so.

Precedence of settings: the command-line flag, the project's `.flangrc`, the
`.flangrc` in the home directory.

```bash
$ flang lint docs/examples/guide/ladder-before.flang docs/examples/guide/walk-tree.flang
flang lint: файлов 2; max-line-length 120: 1; max-conditional-depth 2: 1; не разобрано 0
docs/examples/guide/ladder-before.flang:17: глубина ветвлений 3 > 2 в «Цена доставки» (max-conditional-depth)
docs/examples/guide/walk-tree.flang:15: длина строки 206 > 120 (max-line-length)
$ echo $?
1
```

A finding names the file, the line, the measured value, the limit and the key:
conditional depth 3 > 2 in one file, line length 206 > 120 in the other. The
summary line goes to the error stream and counts files and findings.

| Code | What it means |
| --- | --- |
| `0` | no findings, or `warn` is in effect |
| `1` | there are findings, and `refuse` is in effect |
| `2` | a call error: unknown flag, a path that does not exist, a wrong value in `.flangrc` |
| `3` | no findings, but some files did not parse, and the depth in them was not measured |

The fields of `--tsv`:

```
length	<path>	<line>	<length>	<limit>
depth	<path>	<line>	<depth>	<limit>	<function>	<first line>	<last line>
unparsed	<path>
skipped	<path>
```

### What is counted

Depth is measured on the parse tree of the function body, not by indentation.
Every `если` and every `разбор` on the path from the body to a node adds a
level. The place does not matter: a condition, a branch, a call argument, the
value of a `пусть` (let). The depth of a function is the deepest path; the
finding points at the line of the deepest conditional.

`глубина.flang` has depth 2: the second `если` is in the `иначе` (else) branch
of the first.

```flang
модуль «Глубина»

тотальная функция «Выбор»
  принимает а: признак, б: признак
  возвращает число
  если а
    то 1
    иначе если б
      то 2
      иначе 3
```

| What | Is it counted |
| --- | --- |
| an `если` in the branch of another `если` | yes, one level deeper; a chain of five such branches has depth 5 |
| `или` (or), `и притом` (and) | no |
| examples, `требует`, `обеспечивает`, theorems | no, only the body is measured |
| a long string literal | yes, as a long line |

### What the grammar lets you break

| Where | How to break the line |
| --- | --- |
| a list | after `[` and after a comma |
| an expression in parentheses | before `иначе` |
| `если … то … иначе …` at body level | on three lines |
| a record, a variant with fields, a chain of calls | not possible: a line break ends the expression. Name a part with `пусть` or move it into a function |

## facts

Checks claims against data. A claim has the form "left operator right". The
left side is a fact, a field of a fact or a function of facts; the right side
is the same or a literal.

```bash
flang facts <file.flang> --claims '["…"]' [--facts facts.json] [--steps N] [--pretty]
```

| Flag | What it does |
| --- | --- |
| `--claims '[…]'` | what to check, as a JSON array of strings. Required |
| `--facts file` | the facts as a JSON object. Without the flag there are no facts |
| `--steps N` | the step limit. 10000 by default |
| `--pretty` | indented JSON |

| Code | What it means |
| --- | --- |
| `0` | every claim is confirmed |
| `1` | a claim is refuted or was not computed within the step limit; the result still goes to standard output |
| `2` | a call error: no file, no `--claims`, JSON that does not parse, modules that are not found |

A claim may call only functions with proved termination.

```bash
$ cat факты.json
{"н": 21}

$ flang facts привет.flang --facts факты.json --claims '["«Удвоить» от н равно 42"]' --pretty | head -7
{
  "ok": true,
  "results": [
    {
      "claim": "«Удвоить» от н равно 42",
      "holds": true,
      "why": "«Удвоить» от факта «н» = 42; требование «равно 42» выполнено",
```

`ok` says whether every claim is confirmed; `holds`, whether this one is; `why`
is the explanation in words.

## io

Runs a `план` (plan) — a program that works with files, processes, the network
or the terminal. The language has no other way to do that. The functions of a
plan do nothing themselves: each step returns an effect as data ("write this
file"). The host performs the effect and calls the plan again with the reply.
So the functions of a plan stay pure, and their examples need neither files nor
a network.

```bash
flang io <file.flang> [--plan 'Name'] [--max-orders N] [--seed N] [--in-dir]
                      [--max-steps N] [--timeout N] [--pretty] [--trust]
                      [--unproven refuse|warn|allow] [-- argument…]
```

| Flag | What it does |
| --- | --- |
| `--plan 'Name'` | which plan to run, if the file has several |
| `--max-orders N` | the limit on the number of effects per run. 10000 by default |
| `--max-steps N` | the evaluation step limit for one step of the plan |
| `--timeout N` | how many milliseconds a process started by the effect «Запустить процесс» may print nothing. The count starts at its last byte on stdout or stderr. 30000 by default. Longer than that, the host ends the process and replies «Сбой» with `FLANG_IO_TIMEOUT`. `0` or not a number is a call error |
| `--seed N` | the seed of the random number generator: the run becomes repeatable |
| `--in-dir` | forbid paths outside the directory of the input file |
| `--trust-roots file` | root certificates in PEM format for `https`; without the flag, the system ones |
| `--pretty` | indented JSON |
| `--trust` (`--на-веру`) | run a plan with unproved postconditions; the proofs are not checked, and the output says so |
| `--unproven <word>` (`--недоказанное`) | `refuse` (the default), `warn`, `allow` — as for [run](#run) |
| `--` | everything after it goes to the plan, not to `flang io`. The plan reads these arguments with the effect `«Прочитать доводы»`, as a list of strings, in order |

Rights are taken away one at a time. By default everything is allowed: running
a program through `flang io` is the consent to what it does.

| Flag | What it forbids |
| --- | --- |
| `--no-read`, `--no-write` | reading and writing files |
| `--no-net` | the network |
| `--no-spawn` | starting processes |
| `--no-clock`, `--no-random` | the clock and random numbers |
| `--no-env`, `--no-args` | environment variables and the arguments after `--` |
| `--no-screen` | the terminal |

`io` has no `--args` flag. Pass data after `--`.

| Code | What it means |
| --- | --- |
| `0` | the plan reached the end |
| `1` | the plan itself ended with an error («Провал»): it found a problem and named it |
| `2` | a call error, including a plan name that does not exist |
| `3` | a tool failed (for example, `--max-orders` ran out); or the plan answered «Не проверено» (not checked); or the plan's postconditions are not proved and the run is not allowed |

Like `run`, `io` first checks the proofs and prints one line to the error
stream.

### An example plan

`план.flang` writes one file:

```flang
модуль «План»

тип «Ход»
  вариант «Пишем»
  вариант «Ждём запись»

план «Записать привет»
  состояние «Ход»
  начинает с «Начало»
  обрабатывает «Дальше»

тотальная функция «Начало»
  возвращает «Ход»
  пример «план начинается с записи»
    ожидается вариант «Пишем»
  вариант «Пишем»

тотальная функция «После записи»
  принимает отклик: «Отклик»
  возвращает «Продолжение»
  пример «записано шесть байт»
    дано отклик равно вариант «Записано» с сколько равным 6
    ожидается вариант «Конец работы» с значение равным 6
  разбор отклик
    случай вариант «Записано» с сколько как сколько
      то вариант «Конец работы» с значение равным сколько
    случай любое
      то вариант «Провал» с код равным "FLANG_IO_ORDER" и сообщение равным "ждали подтверждение записи"

тотальная функция «Дальше»
  принимает ход: «Ход», отклик: «Отклик»
  возвращает «Продолжение»
  пример «первым делом пишется файл»
    дано ход равно вариант «Пишем»
    дано отклик равно вариант «Пока ничего»
    ожидается вариант «Сделать» с поручение равным (вариант «Записать файл» с путь равным "привет.txt" и содержимое равным "привет") и потом равным (вариант «Ждём запись»)
  разбор ход
    случай вариант «Пишем»
      то вариант «Сделать» с поручение равным (вариант «Записать файл» с путь равным "привет.txt" и содержимое равным "привет") и потом равным (вариант «Ждём запись»)
    случай вариант «Ждём запись»
      то «После записи» от отклик
```

```bash
$ flang io план.flang --pretty
доказано: утверждений 0
{
  "plan": "Записать привет",
  "result": 6,
  "orders": 1,
  "log": [
    {
      "поручение": {
        "variant": "Записать файл",
        …
```

`result` is the result of the plan, `orders` is the number of effects
performed. `log` is the journal: each effect (`поручение`) and the host's reply
to it (`отклик`).

Without the right to write, the plan receives an error reply and ends with exit
`1`:

```bash
$ flang io план.flang --no-write
доказано: утверждений 0
{"error":"ждали подтверждение записи","diagnostics":[{"code":"FLANG_IO_ORDER","message":"ждали подтверждение записи","severity":"error","span":{"line":7,"column":1}}]}
$ echo $?
1
```

The error text is the plan's own: "expected a confirmation of the write".

### The plan name

The plan name is written without guillemets, and a name with a space goes in
shell quotes. `--plan` takes the name exactly as typed:

```bash
$ flang io план.flang --plan «Записать привет»
flang io: непонятный ключ «привет»»
$ echo $?
2
$ flang io план.flang --plan 'Записать привет'
доказано: утверждений 0
{"plan":"Записать привет","result":6,"orders":1,"log":[…]}
$ echo $?
0
```

In the first call the shell split the name in two, and `flang io` answered
"unknown flag «привет»»".

No plan with that name is a call error, exit `2`:

```bash
$ flang io план.flang --plan Нету
доказано: утверждений 0
{"error":"не найден план «Нету»","diagnostics":[{"code":"FLANG_UNKNOWN_PLAN","message":"не найден план «Нету»","severity":"error"}]}
$ echo $?
2
```

### Terminal and network

| Effect | What the host does | Errors |
| --- | --- | --- |
| «Показать» (show) | draws the whole frame in the terminal (`/dev/tty`), not on stdout: stdout carries the result of the plan | without a terminal (output to a file or a pipe, CI, nohup) — `FLANG_IO_NO_SCREEN`; with `--no-screen` — `FLANG_IO_DENIED` |
| «Ждать событие» (wait for an event) | waits for a key no longer than «срок» milliseconds; 0 or no deadline means no limit. A key gives «Случилось» with «откуда» equal to «клавиатура», an expired deadline gives «Срок вышел» | the same |
| «Размер экрана» (screen size) | gives the width and the height in characters | the same |
| «Запросить» (request) over `https` | TLS 1.3; the chain to a root, the validity period, the host name and the signature are checked. Certificate revocation (OCSP, CRL) is not checked | a certificate error — `FLANG_IO_TLS_CERT`, others — `FLANG_IO_TLS` |
| «Открыть соединение» (open a connection) | TCP without encryption | |
| «Отправить датаграмму», «Принять датаграмму» (send, receive a datagram) | UDP over IPv4, octets as a list of numbers; the reply is «Записано», «Датаграмма» or «Срок вышел» | |

Key names: ввод, пробел, таб, возврат, выход, вверх, вниз, влево, вправо
(enter, space, tab, backspace, escape, up, down, left, right). Other keys
arrive as the character itself.

## lock

Prints the lock file of a program: a JSON that holds the dependencies
themselves, not links to them. For every imported module its whole source is
recorded; the address of a module is the `sha256` of that source.

```bash
flang lock <file.flang> [--pretty]
```

| Flag | What it does |
| --- | --- |
| `--pretty` | two-space indentation |

```text insert output: lock docs/examples/cli/double.flang
$ flang lock docs/examples/cli/double.flang
{"схема":2,"вход":"./double.flang","модули":[],"печать":"dcf9b0c54a6a814573047949d66a78d7e4706c67ae8873e637823fa799609779"}
```

`double.flang` imports nothing, so the list of modules (`модули`) is empty.
`печать` is the checksum of the whole lock file.

How the lock file is used:

- If `flang.lock` is next to the input file, every command takes modules from
  it and does not read the sources of the dependencies.
- A damaged lock file is not accepted: error `FLANG_LOCK`.
- A module can be imported by link:
  `использует «Логика» из "https://…/logic.flang"`. The first `flang check`
  downloads it and writes the source and the checksum to `flang.lock`. After
  that the network is not needed.
- There is no package install command and no package registry.

## package

Prints a package: the same content as a lock file, plus a name, a version, the
origin and the list of what is proved.

```bash
flang package <file.flang> [--pretty]
```

| Flag | What it does |
| --- | --- |
| `--pretty` | two-space indentation |

The name and the version are taken from the file `flang.package` next to the
input file, not from flags. Without it, exit `1`:

```bash
$ flang package привет.flang
FLANG_PACKAGE: рядом с привет.flang нет объявления flang.package: пакету нужны имя и версия, и берутся они оттуда, а не из вызова
$ echo $?
1
```

With `flang.package` the package is built:

```bash
$ cat flang.package
{"имя": "Hello", "версия": "1.0.0"}

$ flang package привет.flang | head -c 180
{"схема":2,"имя":"Hello","версия":"1.0.0","вход":"./привет.flang","модули":[{"имя":"Hello","путь":"./привет.flang","функций":1,"адрес":"1559eb8f0cba1cb40283f3dcef8bd82efdaeacf2c0466cc9
```

The keys are `имя` (name) and `версия` (version). A package is built only from
a program that passed the check. How to use it is in
[How to write packages](packages.html).

## new

Creates a directory with a ready package.

```bash
flang new <name> [--force]
```

| Flag | What it does |
| --- | --- |
| `--force` (`--силой`) | overwrite the directory if it already exists |

| What is created | Content |
| --- | --- |
| `<name>.flang` | a module with one function marked `тотальная` (total) and an example |
| `fspec/` | one proved specification and the checking program `guard.flang` |
| `flang.package` | the name and the version of the package |
| `README.md` | a description |

```bash
$ flang new проба
flang new: пакет «проба» создан в …/проба
  cd проба && flang check проба.flang
  flang io fspec/guard.flang --trust
$ ls проба
README.md  flang.package  fspec  проба.flang
```

The second command of the hint comes with `--trust`. In the program
`guard.flang` itself some postconditions are only tested, and without the flag
`flang io` does not start it: exit `3`. It checks the specifications of the
package the same way with the flag and without it.

| Code | What it means |
| --- | --- |
| `0` | the package is created |
| `1` | the directory already exists and `--force` is not given |
| `2` | an invalid name: with a space, a slash, quotes or guillemets, or a reserved word (a command name, `flang`, `fspec`). No file is created |

## run-script

Runs a short project command — a shell line under a name. It is written in
`.flangrc` as `script.<name> = <command>`, like `scripts` in `package.json`.

```bash
flang run-script [<name> [arguments…]]
```

| Call | What happens |
| --- | --- |
| without a name | the list of the project's short commands is printed |
| with a name | the command runs; everything after the name is passed to it |

```bash
$ cat .flangrc
script.hello = echo hello
script.fail = exit 7

$ flang run-script hello
hello
$ echo $?
0

$ flang run-script fail
$ echo $?
7

$ flang run-script missing
flang run-script: короткой команды «missing» в «…/.flangrc» нет. Вот какие есть:

  hello                              echo hello
  fail                               exit 7
$ echo $?
2
```

The last answer says there is no short command «missing» in this `.flangrc`
and lists the ones that exist.

The rules:

- The nearest `.flangrc` from the current directory upward is taken. The file
  in the home directory does not define short commands.
- The line is executed with `/bin/sh -c` in the directory of that file.
- If a name is written twice, the last line is taken.
- In a line of several commands joined with `&&`, the last one receives the
  arguments.
- The common flags `--depth-limit` and `--step-limit` before the name are taken
  by `flang` itself; they are not passed to the command.

| Code | When |
| --- | --- |
| the command's own code | the command started |
| `2` | there is no such name, or no `.flangrc` |
| `3` | the file could not be read, or `/bin/sh` did not start |

## repl

The interactive shell — the same as `flang` without arguments in a terminal. A
file given as the argument is loaded at start.

```bash
flang repl [<file.flang>] [--max-steps N] [--max-depth N]
```

| Flag | What it does |
| --- | --- |
| `--max-steps N` | the evaluation step limit |
| `--max-depth N` | the call depth limit |

| What is entered | What happens |
| --- | --- |
| a declaration ended by an empty line | it is checked the same way as in `flang check` and stays in the session; one that fails the check does not enter the session |
| an expression | it is checked and computed at once, by the same evaluator as `flang run` |
| `.помощь` | the list of shell commands |
| `.объявления` | what is declared in the session |

```bash
$ printf 'тотальная функция «Три»\n  возвращает число\n  3\n\n«Три» плюс 1\n\n.объявления\n' | flang repl
объявлено: тотальная функция «Три» — завершение доказано
4
1. тотальная функция «Три» — завершение доказано
```

The first line confirms the declaration, the second is the value of the
expression, the third is the answer to `.объявления`.

## lsp

The flang language server over standard input and output. Messages are JSON
with a `Content-Length` header, as the LSP specification requires. The editor
starts the server; started by hand, it waits for messages and prints nothing.

```bash
flang lsp [--stdio]
```

| Flag | What it does |
| --- | --- |
| `--stdio` | talk over standard input and output |

| Feature | What it does |
| --- | --- |
| diagnostics | the same checks as `flang check`: parsing, names, types, termination |
| completion | triggered after `«` and `.` |
| hover | the signature of a function |
| go to definition | |

Only protocol messages go to standard output; everything else goes to the error
stream.

One message is enough to check that the server works:

```bash
$ printf 'Content-Length: 107\r\n\r\n{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"processId":null,"rootUri":null,"capabilities":{}}}' | flang lsp --stdio
Content-Length: 311

{"jsonrpc":"2.0","id":1,"result":{"capabilities":{"positionEncoding":"utf-16","textDocumentSync":{"openClose":true,"change":1,"save":{"includeText":false}},"completionProvider":{"triggerCharacters":["«","."]},"hoverProvider":true,"definitionProvider":true},"serverInfo":{"name":"flang-lsp","version":"0.1.0"}}}
```

The reply lists the features of the server.

A known limitation: an error in an imported module goes to the editor's log and
is not underlined in the text of that module.

## Environment variables

| Variable | What it sets |
| --- | --- |
| `FLANG_LANG` | the language of messages, for example `en`; it takes precedence over the `language` key in `.flangrc` |
| `FLANG_UNPROVEN` | what `run` and `io` do with unproved programs: `refuse`, `warn`, `allow` |
| `FLANG_JOBS` | how many processes `check` uses for independent proofs; by default, one per core |
| `FLANG_CHECKER` | the path to the `checker` program for `check --proof` |
| `FLANG_RUNTIME_DIR` | where `emit` looks for the runtime sources of a target when `--runtime` is not given |
| `FLANG_OFFLINE` | `1` — do not use the network for modules imported by link; see [How to write packages](packages.html) |
| `FLANG_PROOF_CACHE` | whether to keep proof results between runs; see [The proof cache](verdict-cache.html) |

`FLANG_RECURSION_LIMIT` is not a variable but an error code: the step or depth
limit ran out.

## The full help text

Below is what the program itself prints: `flang --help` and `flang <command>
--help` for every command. The text is inserted from that output when the page
is built and compared with it on every check. The help is written in Russian.

```text insert output: --help
$ flang --help
flang 0.9.10 — язык, проверяемый до запуска: типы и доказанное завершение.

  flang                              оболочка: объявляй и считай сразу
  flang check <файл>                 разбор, типы, завершаемость, доказательства
  flang test <файл|каталог>          прогон примеров: один файл или целый каталог
  flang run <файл> --function «Имя»  вычислить одну функцию и напечатать значение
  flang emit <файл> --target «цель»  напечатать программу: c|cpp|go|rust|java|js|ts|elixir|python|csharp
  flang ast <файл>                   разобранная программа деревом в JSON
  flang tokens <файл>                поток токенов: чем каждое слово стало у лексера
  flang lint [<путь>…]               длина строк и глубина ветвлений против «.flangrc»
  flang facts <файл> --claims '[…]'  проверить утверждения на фактах
  flang io <файл>                    исполнить план: файлы, каталоги, процессы, сеть
  flang lock <файл>                  замок: сами зависимости, а не ссылки на них
  flang package <файл>               пакет: замок с именем, версией и ведомостью
  flang new <имя>                    новый пакет с нуля: модуль, fspec/, манифест
  flang run-script <имя>             короткая команда проекта из «.flangrc»
  flang repl [файл]                  та же оболочка, названная по имени
  flang lsp [--stdio]                языковой сервер для редактора (LSP)
  flang --mcp-mode                   служба для ИИ-помощника (MCP по стандартным потокам)

  flang --help                       эта справка
  flang --version                    версия
  flang --machine [<файл>]           постоянная этой машины: витков в секунду
  flang <команда> --help             все ключи команды

  --depth-limit N                    предел глубины вызовов САМОГО бинарника
                                     на этот прогон; годится при любой команде
                                     и поднимает заодно стек. Кириллицей:
                                     --предел-глубины
  --step-limit N                     предел ШАГОВ самого бинарника на этот
                                     прогон; годится при любой команде, печать
                                     включая. НЕ путать с «--max-steps N» у
                                     «emit»: тот впечатывается в вывод и своему
                                     прогону не говорит ничего. Кириллицей:
                                     --предел-шагов
  --memory-limit N                   предел ПАМЯТИ самого бинарника на этот
                                     прогон, байтами или с буквой K, M, G, T;
                                     0 — без предела. У check, test и run по
                                     умолчанию три четверти памяти машины. На
                                     пределе — остановка кодом 5 с именем
                                     функции и числом шагов. Кириллицей:
                                     --предел-памяти

Без доводов и без терминала на входе (конвейер, «--json») бинарник остаётся
прогонщиком: JSON на входе, JSON на выходе, по запросу на строку.

Здесь все 15 команд, и «flang lsp» среди них: отдельной команды «flang-lsp»
нет, редактор зовёт языковой сервер как «flang lsp».
Служба для ИИ-помощника отвечает НЕ «ок»: три вердикта — «доказано», «сетка N»
и «объявлено, не доказано» — уходят порознь. «flang --mcp-mode --help» — как её
прописать помощнику.
ЗАКОНЫ КАТЕГОРИИ бинарник СЧИТАЕТ САМ — на сетке, с названным числом
значений: что объявленное равенство есть эквивалентность, что композиция
его уважает, что она ассоциативна и что квадрат естественного
преобразования коммутирует. Это счёт, а не доказательство, и отчёт говорит
об этом словами.

СУДИТСЯ И УСТРОЙСТВО тех же объявлений, и моноид, монада, изоморфизм,
множества, функтор над категорией, объявленные свойства: нарушение —
замечание и код 1. ЧЕГО НЕТ: закона у стрелок без категории и у функтора
над ними — считать его не на чём; процесс, надзор и прогон сверены не до
конца.
Программу с такими объявлениями «flang check» НЕ пропускает молча: он
называет, чего не проверил, и отвечает кодом 2.

Подробности: man flang
```

### `flang check --help`

```text insert output: check --help
$ flang check --help
flang check <файл.flang> [--proof [--json] [--strict] [--record <файл>]]
                          [--fast] [--explain] [--step-limit N] [--depth-limit N]

Разбор, типы, завершаемость, ядро доказательства. Замечания с кодом и местом,
код возврата 1, если программа не прошла.

  --fast             только связывание, типы, исчерпываемость и
                     завершаемость. Ядро доказательств, законы категории и
                     прогон примеров НЕ ЗАПУСКАЮТСЯ, и об этом говорится
                     вслух: что пропущено, сколько обязательств и сколько
                     примеров не смотрели. Код возврата 4 — «часть проверок
                     не запускалась»; ноль остаётся за «спрошено всё».
                     Рядом с «--proof» не имеет смысла и отвергается:
                     ведомость — это ответ ядра. Кириллицей: --быстро
  --proof            ведомость: чем несётся обещание «тотальная» у каждой
                     функции и чем — каждое высказанное утверждение
  --json             вместе с --proof: ведомость машинным видом
  --strict           вместе с --proof: четыре исхода разъезжаются кодами.
                     0 — ДОКАЗАНО: утверждений хотя бы одно и у КАЖДОГО
                     вердикт «доказано»; 1 — ОПРОВЕРГНУТО; 3 — НЕ УДАЛОСЬ
                     ДОКАЗАТЬ (опора на сетку значений автора, на
                     недоказанную посылку или «объявлено, не доказано»);
                     2 — НЕ ПОДДЕРЖИВАЕТСЯ. Код 4 остаётся за «--fast».
                     Без ключа опора остаётся нулём и называется строкой.
                     Кириллицей: --строго
  --record <файл>    вместе с --proof: положить САМО доказательство в файл
                     строками, которые читает и человек, и сверщик
                     (flang/proof/checker.flang). Ключ пишется и кириллицей:
                     --записать; --record-version 2 — версия 2
  --step-limit N     ключ САМОГО бинарника (стоит где угодно в строке) —
                     поднять предел шагов ПРОВЕРЯЮЩЕГО на этот прогон.
                     Умолчание вшито при сборке (scripts/bootstrap-reprint.sh) и
                     ловит зацикливание; ключ поднимает его осознанно и
                     только там, где сказано. Исчерпание остаётся внятным:
                     FLANG_RECURSION_LIMIT с числом. Кириллицей: --предел-шагов
  --depth-limit N    поднять предел ГЛУБИНЫ вызовов на этот прогон. Ключ
                     общий у всех команд бинарника и поднимает заодно стек,
                     которым глубина и несётся. Не путать с «--max-depth» у
                     «emit»: тот кладёт число в НАПЕЧАТАННУЮ программу, а
                     этот — в текущий прогон. Кириллицей: --предел-глубины
  --independent      вместе с --proof: код 0, только если независимая
                     проверка повторила каждое доказанное; иначе код 3.
                     Для импортов создаёт записи по загруженным исходникам.
                     Кириллицей: --независимо
  --strict без --proof: код 3, если недоказанное есть, а
                     ложного нет (без ключа код 0)
  --explain          подробный вид. У отказа доказательства — перечень
                     правил, которые пробовало ядро; у --proof — полный
                     отчёт вместо короткого; совпадения имён с файлами
                     каталога, которые программа не ввозит.
                     Кириллицей: --подробно
  --memory-limit N   предел памяти прогона (умолчание — три четверти памяти
                     машины); на пределе — код 5 с именем функции и числом
                     шагов. Кириллицей: --предел-памяти

ПУСТАЯ ВЕДОМОСТЬ ПОД «--strict» — НЕ УСПЕХ. Ноль под ключом требует хотя бы
одного обязательства: у программы без единого утверждения и закона прибор не
проверил ничего, и ответ ей — ПРОВЕРЕНО ВПУСТУЮ, код 3. «Доказано ноль из
нуля» — тишина, а не доказательство, и код 0 значил бы «ничего не нашли».
Умолчание тут не тронуто: без ключа такая программа по-прежнему ноль.

Категорную поверхность бинарник СУДИТ: устройство (концы стрелок, замкнутость
категории, полнота связи) — правилами, законы (моноид, монада, изоморфизм,
равенство морфизмов, множества, функтор над категорией, объявленные свойства)
— на сетке, а где умеет, ядром. Нарушение — замечание и код 1. НЕ СОСЧИТАН
закон у стрелок без категории и у функтора над ними: такая программа получает
названный пробел и код 2 — и у check, и у --proof; «замечаний нет» читалось бы
как «проверено», а это неправда. Замечание старше пробела: с ним код 1.
Печать такую программу ПЕЧАТАЕТ, но называет тот же пробел и уходит кодом 3:
файлы есть, ручаться за них целиком нельзя. Процесс, надзор и прогон сверены
не до конца: check называет это и отвечает кодом 2, --proof и печать — нет.

ОДИН ЗАЗОР, который бинарник не умеет даже НАЗВАТЬ, и потому назван здесь:
мост из FTS («.fts»-модели, законы поверх них) он не принимает вовсе.
Уточнённые числовые типы («сотых», «тысячных») он судит: смешение масштабов —
замечание FLANG_SCALE и код 1.

Полного списка несосчитанного в этой справке нет: бинарник называет его сам,
на каждой программе поимённо, в потоке ошибок и рядом с кодом 2.

FLANG_OUTPUT=human    короткий отчёт, по умолчанию в терминале
FLANG_OUTPUT=classic  прежний отчёт, по умолчанию при перенаправлении

ПРЕДУПРЕЖДЕНИЯ FLANG_DEPRECATED — места, смысл которых изменится: «число» в
позиции типа станет точной дробью (сохранить двоичное — «число с плавающей
точкой»), «делить на» над целыми даст точную дробь (целое частное — «делить
нацело»). Код возврата они не меняют, и с --proof --strict тоже. check
печатает их число, --explain — места.
  --silence FLANG_DEPRECATED   не печатать их вовсе. Кириллицей: --заглушить
```

### `flang test --help`

```text insert output: test --help
$ flang test --help
flang test <файл.flang | каталог | маска> [--no-check] [--json]
                                          [--max-steps N] [--max-depth N]

Прогон примеров, объявленных внутри функций. Сначала проверяет программу теми
же проверками, что и check: «пример сошёлся» на программе с ошибкой типов не
значит ничего.

Довод, не кончающийся на «.flang», и всякий довод со звездой или вопросом —
это НАБОР файлов, а не один файл:

  flang test flang/stdlib/                весь каталог, вглубь
  flang test 'examples/**/*.flang'  по маске (кавычки — от оболочки)

У набора печатается каждый не прошедший пример и каждый не взятый файл, а
прошедшие — числом. Код возврата 0 — взяты все файлы и сошлись все примеры;
1 — что-то не сошлось или файл не взят; 2 — кривой вызов.

  --no-check      не проверять — смотреть на поведение примеров, пока
                  программа ещё в правке
  --json          машиночитаемый итог одной строкой
  --ledger        ведомость: по строке на файл, для сверки диффом
  --max-steps N   предел шагов вычислителя
  --max-depth N   предел глубины
  --memory-limit N  предел памяти прогона (умолчание — три четверти памяти
                  машины); на пределе — код 5 с именем функции и числом шагов.
                  Кириллицей: --предел-памяти

У не сошедшегося примера называются ОБЕ стороны: ожидалось и получено.
Длинное значение обрезается на 200 знаках, и длина полного сказана числом.

Примеры, объявленные при морфизмах теорката, прогоняются здесь же и входят в
счёт «примеров N»: не сошедшийся даёт код 1.
```

### `flang run --help`

```text insert output: run --help
$ flang run --help
flang run <файл.flang> «Имя» [аргументы] [--max-steps N] [--max-depth N]
                       [--trust] [--unproven refuse|warn|allow] [--cost]

Вычисляет ОДНУ функцию и печатает значение. Аргументы — литералы языка:
по порядку (flang run м.flang «Ф» 9 0 9), по имени (низ=0 н=9) или
вперемешку. Чего не хватило, flang спросит по имени и типу, если ввод и
вывод — терминал; в трубе — отказ FLANG_TYPE, код 1. Типы сверяются ДО
вычисления.

ПЕРЕД ВЫЧИСЛЕНИЕМ СЧИТАЕТСЯ ВЕРДИКТ и одной строкой уходит в поток ошибок:
«доказано: утверждений N» либо «не доказано: …». Судится ЗАМЫКАНИЕ — всё,
что связано, а не один файл. Недоказанная программа не считается вовсе:
код 3 (ADR-0045). Запустить её всё же — «--trust» на один прогон либо ключ
«unproven» в «.flangrc» — раз и навсегда.

  --function «Имя»   то же имя функции ключом
  --args '{…}'       аргументы объектом JSON по именам параметров, вроде
                     '{"н":10}'; варианты — {"variant":"Имя","fields":{…}}.
                     Вместе со словами-аргументами не пишется
  --max-steps N      предел шагов вычислителя
  --max-depth N      предел глубины ВЫЧИСЛЯЕМОЙ программы. Предел самого
                     бинарника — другой счётчик и другой ключ:
                     «--depth-limit N»
  --memory-limit N   предел памяти прогона (умолчание — три четверти памяти
                     машины); на пределе — код 5 с именем функции и числом
                     шагов. Кириллицей: --предел-памяти
  --cost             после значения одной строкой в поток ошибок: шагов
                     вычислителя (тот же счётчик, что у «--max-steps»), пик
                     памяти процесса в байтах и секунды всего прогона.
                     Кириллицей — «--цена»
  --trust            считать недоказанную: вердикт не считается вовсе, и об
                     этом говорится своей строкой. Кириллицей — «--на-веру»
  --unproven СЛОВО   что делать с недоказанной, все три исхода сразу:
                     refuse — не запускать (умолчание), warn — сказать и
                     запустить, allow — запустить, вердикта не считая (то же,
                     что «--trust»). Кириллицей — «--недоказанное отказ |
                     предупреждение | разрешение»

ТО ЖЕ РАЗ И НАВСЕГДА — ключ «unproven» в «.flangrc»
(docs/guide/settings.ru.md): «unproven = warn». Старшинство: ключ команды
старше переменной среды FLANG_UNPROVEN, та старше «.flangrc», а он —
умолчания «refuse». Значения, которого нет, файл молча не проглатывает:
отказ словами и код 2. Запись до 0.7.22, «недоказанное = отказ», читается
по-прежнему, и одной строкой сказано, какой английской её заменить.
```

### `flang emit --help`

```text insert output: emit --help
$ flang emit --help
flang emit <файл.flang> --target c|cpp|go|rust|java|js|ts|elixir|python|csharp
                        [--out каталог | --file имя] [--cli|--no-cli] [--repl]
                        [--runtime каталог] [--index-base 0|1]
                        [--max-steps N] [--max-depth N] [--no-check]
                        [--no-postconditions] [--freestanding]

Печатает программу без Node — во все десять целей. Каталог из «--out»
заводится сам, вместе с промежуточными и с подкаталогами, которых просит цель
(у Go путь файла — это имя пакета).

  --out каталог     записать все файлы в каталог
  --protocol файл   рядом с C напечатать протокол перевода (только у цели «c»,
                    ADR-0030): что во что перешло и по какому правилу; его
                    переигрывает flang/translation/matcher.c. Кириллицей —
                    --протокол
  --file имя        один файл на стандартный вывод
  --cli | --no-cli  печатать ли прогонщик
  --repl            напечатать ещё и человеческий вход (только цель «c»)
  --runtime каталог где лежат исходники рантайма цели
  --max-steps N     предел шагов, ВПЕЧАТЫВАЕМЫЙ в напечатанную программу
                    («#define FL_MAX_STEPS»). Своему прогону печати он не
                    говорит ничего — для него «--step-limit N»
  --max-depth N     предел глубины, ВПЕЧАТЫВАЕМЫЙ в напечатанную программу
                    («#define FL_MAX_DEPTH»). Своему прогону печати он не
                    говорит ничего — для него «--depth-limit N»
  --no-check        не гонять ядро доказательств. Насколько быстрее —
                    зависит от модуля, и РАЗНИЦА ОГРОМНА: числа ниже.
                    Напечатанное толще. ЧТО ЭТИМ НЕЛЬЗЯ — ниже, отдельным
                    абзацем: в ствол напечатанное так НЕ ГОДИТСЯ
  --no-postconditions  не печатать сторожей постусловий В КОД. Судятся они
                    по-прежнему: это ключ печати, а не проверки. Напечатанное
                    заметно быстрее и говорит о ключе своей шапкой — числа и
                    условия ниже, отдельным абзацем


ПЕЧАТАЕТСЯ ТОЛЬКО ПРОВЕРЕННОЕ. Перед печатью программа судится той же дорогой,
что и «flang check»: разбор, связывание, типы, завершаемость и ядро
доказательств. Замечание — печать отменена и код 1, ни файла не записано.
ЧЕГО ЭТА СБОРКА НЕ СОСЧИТАЛА, она называет: закон у стрелок без категории и у
функтора над ними. Такая программа ПЕЧАТАЕТСЯ, но несосчитанное зовётся
поимённо, а код 3. О процессах, сверенных не до конца, говорит «flang check».
Коды: 0 напечатано и пробелов нет, 1 не прошло проверку, 2 неверен вызов,
3 напечатано, но проверено не всё.
ПРИМЕРЫ не прогоняются: их считает вычислитель на самом языке, и на самых
больших программах дерева он в предел шагов этой сборки не укладывается.
Вместе с ними не ищется и контрпример к постусловию или утверждению. Примеры
прогоняет «flang test <файл>», контрпример находит «flang check».
«--no-check» СНИМАЕТ РОВНО ЯДРО ДОКАЗАТЕЛЬСТВ, и больше ничего. Разбор,
связывание, типы и завершаемость судятся и с ним, и печать при замечании
по-прежнему отменяется кодом 1. Имя ключа шире его дела: написание занято у
«flang test», и второе заводить не стали — потому дело и
названо здесь, а не оставлено на догадку.
СКОЛЬКО ОН ЭКОНОМИТ — ЧИСЛО НЕ ОДНО, и разброс больше самой экономии;
«вдвое» неправда в обе стороны. Замер 30 августа 2026 на этом дереве, круг
«печать + сборка», по два прогона:
  flang/self/builtins.flang   148,8 → 18,9 с   в 7,9 раза быстрее
  flang/self/cli.flang         13,1 →  7,5 с   в 1,8 раза
  flang/self/lexer.flang        6,5 →  6,9 с   КЛЮЧ ВРЕДИТ
Цена ядра растёт с числом ДОКАЗЫВАЕМЫХ постусловий, а не с размером файла:
у lexer.flang ядро стоит 4 % печати, у builtins.flang — 95 %. А сборка с
ключом идёт ДОЛЬШЕ, потому что сторожей в напечатанном больше. Где ядро
дёшево, ключ проигрывает — не берите его по привычке, померьте.
ОТДЕЛЬНЫЙ СЛУЧАЙ — где ядру не хватает миллиарда шагов: distributed.flang и
bounded.flang без ключа не печатаются ВОВСЕ («ядро доказательства
прекращено» через 110 с), с ключом печатаются за 4,4 с.
ЧЕГО ОН НЕ ДАЁТ — а это важнее того, что даёт:
  * НАПЕЧАТАННОЕ ЭТИМ КЛЮЧОМ НЕ ГОДИТСЯ В СТВОЛ. Отпечаток семени не сойдётся
    («scripts/seed-fingerprint»), а собранный из такого семени двоичный толще
    и поведёт СЛЕДУЮЩУЮ печать медленнее — то есть беда переезжает дальше
    самого семени. Перепечатка семени идёт БЕЗ этого ключа, всегда;
  * доказательств никто не проверял. Ложное доказательство ядро ловит, а без
    ядра оно проходит молча — прогоните «flang check», прежде чем верить;
  * быстрее становится ПЕЧАТЬ, а не напечатанное. Постусловия уезжают в код
    все до одного, включая доказанные, которые печать с ядром снимает: список
    снимаемых считает то самое ядро. Напечатанное толще и на работе медленнее
    (замер: сторожей на «flang/stdlib/lists.flang» 67 против 29), но не
    слабее — лишний сторож стережёт то, что и так верно.
Это средство разработчика, а не замена перепечатке. Двоичный говорит всё то же
самое ВСЛУХ после каждой печати с ключом, чтобы ключ, уехавший в скопированный
рецепт, не стал привычкой за день.

«--no-postconditions» СНИМАЕТ СТОРОЖЕЙ В НАПЕЧАТАННОМ КОДЕ, А НЕ ПРОВЕРКУ.
Постусловие остаётся в исходнике, остаётся обещанием и судится этой же
командой: разбор, типы, завершаемость и ядро доказательств идут как обычно, и
замечание по-прежнему отменяет печать кодом 1. «flang check» и «flang test»
ключа не знают вовсе — они считают постусловия ВСЕГДА.
ЗАЧЕМ. Постусловие пересчитывается на КАЖДОМ возврате. Замер 2 сентября 2026,
раскладка терминального экрана (19 функций, 25 обещаний, цель go, кадр целиком,
«go test -benchtime 200x -count 5», медиана пяти, AMD EPYC 7742):
  кадр  80×24     42,6 мс со сторожами →  6,00 мс без них   в 7,1 раза
  кадр 200×50    100,0 мс              → 14,6 мс            в 6,9 раза
  выделений на кадре 200×50: 151 226 → 29 354
  напечатанного кода на Go: 1862 строки → 1303, сторожей rt.Post 23 → 0
Кадр перерисовывается не только по такту, но и на каждое нажатие клавиши и на
каждый SIGWINCH; 15 мс не видно, 100 мс видно. На программе, которую зовут раз
в час, ключ не нужен — померьте, прежде чем брать.
СВЕРЕНО, ЧТО СНЯТИЕ НЕ МЕНЯЕТ ЗНАЧЕНИЙ: 1119 входов на трёх функциях той же
раскладки, печать с ключом против печати без него — расхождений нет. И то, что
печатает ключ, совпало БАЙТ В БАЙТ с печатью исходника, из которого строки
«обеспечивает» вырезаны руками.
ВСЕ ВОСЕМЬ ЦЕЛЕЙ ВЕДУТ СЕБЯ ОДИНАКОВО: постусловия снимаются с разобранной
программы до того места, где цели расходятся, — печатнику про ключ знать
нечего.
НАПЕЧАТАННОЕ ГОВОРИТ О КЛЮЧЕ САМО. В шапку каждого файла кладётся заметка:
ключ, число снятых сторожей и то, что обещания проверяются на воротах, а не
здесь. Молча отдать облегчённый код нельзя — тот, кто взял его в руки, обязан
узнать об этом из него. Без заметки остаются два файла, где её негде
поставить: «go.mod» (шапки нет вовсе) и «flang.csproj» (XML-комментарий не
терпит двух дефисов подряд, а имя ключа их содержит).
ЧЕГО КЛЮЧ НЕ СНИМАЕТ: предусловия, сторожа убывания у тотальных функций,
пределы шагов и глубины, разбор отказов надзора.
ПЕРЕПЕЧАТКОЙ СЕМЕНИ ЭТО НЕ ПОЛЬЗУЮТСЯ: компилятор собирают со сторожами,
довод тот же, что у «--no-check».

«--freestanding» (только у цели «c») генерирует C без libc — для ядра ОС,
загрузчика и прошивки. Код собирается «cc -ffreestanding -nostdlib» и не
вызывает ни одной внешней функции: только <stdint.h>, <stddef.h> и
<stdbool.h>, ни потоков, ни файлов, ни выделения памяти. Слова u8, u16, u32
и u64 становятся uint8_t … uint64_t, признак — bool, запись — структурой C,
сумма типов — структурой с меткой; число переводится, только пока оно целое.
Функция, в которой ошибки быть не может, возвращает ответ прямо; остальные
возвращают код (FL_FS_OK или причину), а ответ кладут в последний аргумент.
Рядом с исходником ложится заголовок .h с прототипами. Строки, списки,
дробные числа, рекурсия, планы и процессы не поддержаны: на них генерация
останавливается с ошибкой FLANG_FREESTANDING_UNSUPPORTED и называет функцию.

РАНТАЙМ ЦЕЛИ уезжает в вывод ДОСЛОВНО, поэтому читается с диска: от двух
файлов у go, rust, js и python до шести у java и csharp, у cpp четыре (три
из них рантайм «c»). Ищутся они в
«--runtime», затем в $FLANG_RUNTIME_DIR, затем рядом с установленным flang
(share/flang/<цель>); в дереве исходников это flang/src/emit/<цель>. Полный
перечень имён — man flang.

СВЕРХУ УЖЕ СКАЗАНО, ЧТО ПЕЧАТАЕТСЯ ТОЛЬКО ПРОВЕРЕННОЕ, и это правда: типы и
завершаемость печать судит и при замечании отменяется. Проверено прогоном
25 августа 2026: функция, объявленная как «число», с телом-строкой даёт
FLANG_TYPE, «печать отменена», код 1 и ни одного файла.

НЕДОСТИЖИМОЕ цель «c» НЕ отбрасывает — напечатанного просто больше, работает
так же; все прочие цели отбрасывают.

ГРАНИЦА ВХОДА: напечатанный прогонщик сверяет аргументы объявленным типам до
вызова, во всех десяти целях.

Невтащенных целей больше нет: все десять живут в замыкании этой сборки, и
печатает их она сама, без Node.
```

### `flang ast --help`

```text insert output: ast --help
$ flang ast --help
flang ast <файл.flang> [--pretty]

Печатает разобранную и СВЯЗАННУЮ программу деревом в JSON — то же самое, что
видит печать в целевой язык. Связывание здесь не украшение: без него у
программы с «использует … из "…"» дерево вышло бы неполным, и первым признаком
стала бы не ошибка команды, а несобирающийся напечатанный код.

  --pretty   с отступами в два пробела

Проверок типов и завершаемости здесь нет НАМЕРЕННО: дерево — это то, что
прочитано, а не то, что признано годным. Отказывает команда только на том, из
чего дерева не выходит вовсе, — на разборе и на связывании.
```

### `flang tokens --help`

```text insert output: tokens --help
$ flang tokens --help
flang tokens <файл.flang> [--json] [--pretty]
flang tokens --keyword «фраза»

Печатает поток токенов — то, что прочитал ЛЕКСЕР, до разбора и до связывания.
Вопрос, ради которого команда есть, один: чем станет это слово, если его
написать. Грепом он не решается — ломает программу не текст, а токен: слово в
комментарии, слово внутри строкового литерала и имя в ёлочках ключевым словом
не становятся никогда.

  --json      машинный вид: те же ключи, что у «flang ast» — kind, value, text,
              quoted и span со строкой и столбцом
  --pretty    с отступами в два пробела; машинный вид включает сам
  --keyword «фраза»   ключевое ли это слово: имя конструкции или отказ. Фраза
              из нескольких слов проверяется как фраза — «код символа» лексер
              отдаёт ОДНИМ токеном, а «элемент или беда» тремя, и формой языка
              вторая не является

Связывания здесь нет, в отличие от «flang ast»: токены файла от подключений не
зависят вовсе. Отказ бывает там же, где отказал сам лексер, — незакрытый
литерал, рваный отступ; тогда код 1, а машинный вид всё равно печатается, с
пустым tokens и заполненным diagnostics.
```

### `flang lint --help`

```text insert output: lint --help
$ flang lint --help
flang lint [<путь>…] [--max-line-length N] [--max-conditional-depth N]
                     [--warn | --refuse] [--tsv]

Меряет исходники и планы flang двумя мерами: длину строки в знаках и
глубину ветвлений в теле функции. Каталог обходится целиком, кроме имён с
точкой в начале; без путей — рабочий каталог. Файл не исходник — пропущен.

  --max-line-length N        предел длины строки в знаках
  --max-conditional-depth N  предел глубины: сколько «если» и «разбор»
                             вложено друг в друга в теле функции
  --warn                     назвать нарушения и ответить нулём
  --refuse                   назвать нарушения и ответить единицей
  --tsv                      машинный вид: строка на находку, поля через
                             табуляцию, без итоговой строки

Те же пределы — ключи «.flangrc»: max-line-length, max-conditional-depth и
lint = refuse|warn. Ключ команды старше файла проекта, файл проекта старше
файла дома. Предела нет нигде — мера не применяется.

Коды: 0 — нарушений нет или сказано «warn»; 1 — нарушения есть; 2 — плохой
вызов, нет пути или негодное значение в «.flangrc»; 3 — нарушений нет, но
часть файлов не разобралась, и глубина в них не измерена.
```

### `flang facts --help`

```text insert output: facts --help
$ flang facts --help
flang facts <файл.flang> --claims '["…"]' [--facts факты.json] [--steps N] [--pretty]

Проверяет утверждения на фактах — то, ради чего язык написан. Утверждение
имеет вид «<что-то> <оператор> <что-то>»; слева бывает факт, поле факта или
вызов функции от фактов, справа — то же самое или литерал.

  --facts файл    факты JSON-объектом (без ключа — фактов нет)
  --claims '[…]'  что проверять, JSON-массивом строк
  --steps N       предел шагов вычисления (по умолчанию 10000)
  --pretty        JSON с отступами

КОД 1 ЗДЕСЬ ЗНАЧИТ «ОПРОВЕРГНУТО», а не «сломалось»: вердикт всё равно уходит
в stdout, и код нужен, чтобы на нём падал CI. Код 2 — отказ вызова: не назван
файл, не разобран JSON, не связалась программа.

Вызов зовётся ТОЛЬКО у функции, чьё завершение доказано: нетотальная даёт
отказ до всякого вычисления. Упирание в предел шагов — тоже ответ, «не
досчитали за отведённый бюджет», а не сбой инструмента.
```

### `flang io --help`

```text insert output: io --help
$ flang io --help
flang io <файл.flang> [--plan «Имя»] [--max-orders N] [--seed N] [--in-dir] [--pretty]
                      [--timeout МС] [--trust] [--unproven refuse|warn|allow] [-- довод…]

Исполняет ПЛАН — единственное место языка, где программа встречается с миром.
Встречается не сама: каждый шаг возвращает ОПИСАНИЕ действия, а делает его
хозяин. Поэтому все функции плана остаются тотальными и проверяются обычными
примерами — без файлов и без сети.

  --plan «Имя»    какой план исполнять, если их несколько
  --max-orders N  предел поручений за прогон (по умолчанию 10000)
  --seed N        семя случайности: прогон становится повторимым.
                  «Случайное число» без семени берёт /dev/urandom;
                  «Случайные октеты» берут его всегда, а под семенем
                  отказывают кодом FLANG_IO_ENTROPY
  --in-dir        запретить пути за пределы каталога входного файла
  --trust-roots Ф связка корней PEM для «https»; без ключа — системная
  --max-steps N   предел шагов вычисления на один виток
  --timeout МС    срок ТИШИНЫ процесса из «Запустить процесс», миллисекундами
                  (по умолчанию 30000): отсчёт от последнего байта в stdout
                  или stderr, а не от запуска. Молчит дольше — хозяин убивает
                  его и отвечает «Сбой» с кодом FLANG_IO_TIMEOUT. Свой срок
                  плана (поручение «Запустить процесс с пределом»)
                  этого срока НЕ отменяет: ждут оба, бьёт тот, что раньше
  --pretty        JSON с отступами
  --trust         исполнить недоказанный план: вердикт не считается вовсе, и
                  об этом говорится своей строкой. Кириллицей — «--на-веру»
  --unproven СЛОВО  что делать с недоказанным: refuse — не исполнять
                  (умолчание), warn — сказать и исполнить, allow — то же, что
                  «--trust». Кириллицей — «--недоказанное отказ |
                  предупреждение | разрешение». Раз и навсегда — ключ
                  «unproven» в «.flangrc» (docs/guide/settings.ru.md)
  --              ГРАНИЦА: всё, что стоит после этого отдельного довода, —
                  доводы ПЛАНА, а не ключи команды. Их отдаёт поручение
                  «Прочитать доводы» списком строк, в том же порядке и без
                  разбора. Ключи самого «flang io» в этот список не попадают
                  никогда, имени программы и имени файла плана в нём нет.
                  Нет «--» в строке — список пуст

Полномочия сужаются по одному: --no-read, --no-write, --no-net, --no-clock,
--no-random, --no-spawn, --no-env, --no-args, --no-screen. Умолчание —
«можно всё»: запуск программы этой командой и есть согласие на её действия.

КОДЫ ВОЗВРАТА — контракт. 0 — план дошёл до конца; 1 — ПРОГРАММА СДАЛАСЬ
САМА («Провал»), то есть нашла беду и назвала её; 2 — кривой вызов; 3 —
сломался инструмент ЛИБО программа сказала «Не проверено», то есть смотреть
ей было нечем. Первое и второе различает не код отказа, а то, КТО принял
решение; второе и третье — то, ЧТО решено: «нашёл беду» против «не смог
посмотреть». Тройкой же отвечает и ОТКАЗ ЗАПУСКА недоказанного плана: перед
работой считается вердикт о замыкании и одной строкой уходит в поток ошибок
(ADR-0045); «--trust» («--на-веру») его пропускает, «--unproven warn»
предупреждает и работает, а сказать это раз и навсегда можно ключом
«unproven» в «.flangrc». Негодное значение там — код 2, а не тишина.

Среду и доводы хозяин читает сам: «Прочитать переменную среды» отдаёт РОВНО
названную переменную («Значение среды»), а незаданную — отдельным откликом
«Переменной среды нет», а не пустой строкой; пустое имя — отказ FLANG_IO_ENV.
Среды целиком не отдаётся: вместе с ней уехали бы ключи и пароли, которых
план не спрашивал. Запрет — --no-env и --no-args, отказом FLANG_IO_DENIED.

ЭКРАН ДВОИЧНОГО — УПРАВЛЯЮЩИЙ ТЕРМИНАЛ (/dev/tty), и место у него ОДНО, оно
зовётся «экран»; всякое другое имя — отказ FLANG_IO_PLACE. «Показать» кладёт
«текст» целым кадром: очистка, потом текст. Пишется кадр в терминал, а НЕ в
stdout — там вердикт плана, и смешивать их нельзя. На первом «Показать»
хозяин уходит на запасной экран терминала и прячет курсор, а при завершении
прогона — удачном ли, по отказу ли — возвращает как было.

«Ждать событие» переводит терминал в посимвольный режим и ждёт нажатия не
дольше «срока» миллисекунд; срок 0 или неназванный — без предела. Пришла
клавиша — «Случилось» с «откуда» равным «клавиатура»; вышел срок — «Срок
вышел». Имена клавиш: ввод, пробел, таб, возврат, выход, вверх, вниз, влево,
вправо; прочее приходит самим знаком. CTRL-C ПРОДОЛЖАЕТ УБИВАТЬ ПРОГРАММУ и
в ожидании тоже: выход человеку программа не отнимает.

«Размер экрана» отдаёт «Экран» с «ширина» и «высота» — знаков в строке и
строк на экране. Нулевой или нечитаемый размер — отказ, а не 80×24: кадр по
выдуманной ширине рисуется молча и неверно.

Терминала нет — вывод уведён в трубу или в файл, CI, nohup — и все три
поручения отвечают FLANG_IO_NO_SCREEN, ровно как отвечали всегда.

«https» у «Запросить» исполняет САМ ДВОИЧНЫЙ: клиент TLS 1.3 на языке
(flang/stdlib/tls-client.flang), напечатанный в C и собранный в него; curl
не нужен. Беда сертификата — FLANG_IO_TLS_CERT, прочая — FLANG_IO_TLS, код
клиента первым словом. Корни — --trust-roots <PEM>, иначе системная связка.
ОТЗЫВ СЕРТИФИКАТА НЕ ПРОВЕРЯЕТСЯ. «Открыть соединение» — голый TCP.
UDP (IPv4): «Отправить датаграмму» и «Принять датаграмму» (ADR-0101).
```

### `flang lock --help`

```text insert output: lock --help
$ flang lock --help
flang lock <файл.flang> [--pretty]

Печатает ЗАМОК программы — JSON, в котором лежат САМИ зависимости, а не ссылки
на них: у каждого импортированного модуля записан его исходник целиком, а
адресом ему служит sha256 по этому исходнику. Склада нет вовсе — скачивать
неоткуда, потому что всё уже в замке; сжатия в формате нет тоже.

  flang lock программа.flang > flang.lock

Если рядом с входным файлом лежит flang.lock, все команды берут импорты ИЗ НЕГО
и исходников зависимостей не читают вовсе — их может не быть на диске. Замок
самозаверен печатью: испорченный замок — отказ FLANG_LOCK, а не тихая сборка из
чего попало. Обновляется замок целиком: в нём лежит код, а не хеш.

  --pretty   с отступами в два пробела

Входного модуля в грузе нет: замок отвечает на вопрос «из чего собрана эта
программа», а сама программа лежит рядом с ним.
```

### `flang package --help`

```text insert output: package --help
$ flang package --help
flang package <файл.flang> [--pretty]

Печатает ПАКЕТ — тот же груз, что в замке, плюс имя, версия, источник и
ведомость доказанного. Имя и версию команда берёт из объявления flang.package
рядом со входным файлом, а не из ключей вызова: ключ живёт в истории оболочки,
а объявление живёт в репозитории и попадает в «git diff».

  flang package strings.flang > strings.flang-package

Подключается пакет одной строкой и без новых слов в языке:

  использует «Строки» из "strings.flang-package"

Исходников зависимостей при этом на диске нет, склада нет, сети не надо: код уже
в файле. Испорченный пакет — отказ FLANG_PACKAGE. Двух версий одной библиотеки в
программе по-прежнему не бывает; два пакета, привезшие один путь с разным
содержимым, — тоже FLANG_PACKAGE, а не молчаливый выбор первого.

  --pretty   с отступами в два пробела

Пакет собирается ТОЛЬКО ИЗ ПРОВЕРЕННОГО: пакет — это обещание, а обещать за
непроверенное нельзя.
```

### `flang new --help`

```text insert output: new --help
$ flang new --help
flang new <имя> [--force]

Создаёт каталог <имя>/ с готовой структурой пакета одной командой: базовый
модуль с тотальной функцией и примером, каталог fspec/ с одной доказанной
спекой и стражем guard.flang, манифест flang.package и README.

  flang new проба
  cd проба
  flang check проба.flang
  flang io fspec/guard.flang --trust

«--trust» нужен стражу, а не спеке: сам guard.flang доказан не весь (часть его
гарантий стоит на сетке), и без согласия «flang io» его не запускает — код 3.

Имя пакета — без пробела, косой черты, обратной косой черты, кавычек и
гильемет, вне списка зарезервированных слов (имена команд бинарника,
«flang», «fspec») и не «.»/«..». Недопустимое имя — отказ FLANG_NEW,
код 2, и ни один файл не создаётся.

  --force   переписать каталог, если он уже существует. Кириллицей: --силой.
            Без ключа существующий каталог — отказ
            FLANG_NEW, код 1: команда не переписывает чужую работу молча.

Образец fspec/ команда берёт рядом с собой (<каталог двоичного>/../fspec)
или из FLANG_FSPEC_TEMPLATE_DIR; не нашла ни того ни другого — отказ
FLANG_NEW, код 1, и каталог не заводится вовсе.
```

### `flang run-script --help`

```text insert output: run-script --help
$ flang run-script --help
flang run-script [<имя> [доводы…]]

Короткая команда проекта: имя, за которым стоит строка оболочки. Записана она
в файле настроек «.flangrc» строкой «script.<имя> = <команда>»:

  script.site:build = node docs/site/build.mjs

  flang run-script                   перечень: имя и команда каждой
  flang run-script site:build        исполнить
  flang run-script version 0.7.23    доводы после имени уезжают команде

Файл — ближайший «.flangrc» от рабочего каталога вверх, по правилу остальных
настроек; файл дома коротких команд не даёт. Команду исполняет «/bin/sh -c» в
каталоге этого файла, и код возврата — её собственный. Одноимённых строк две —
берётся последняя. У строки из нескольких команд через «&&» доводы достаются
последней.

Имени в файле нет — код 2 и перечень; файла нет — код 2; оболочка не
запустилась — код 3.
```

### `flang repl --help`

```text insert output: repl --help
$ flang repl --help
flang repl [<файл.flang>] [--max-steps N] [--max-depth N]

Интерактивная оболочка — то же самое, что голая команда «flang» на терминале.
Объявления накапливаются в сессии, выражения вычисляются сразу, «.помощь»
показывает команды. Файл в аргументе загружается в сессию при запуске.

Выражение считает вычислитель внутри этого же двоичного — тот, что у
«flang run»: ни компилятора C, ни lib/ и include/ рядом ему не нужно.
```

### `flang lsp --help`

```text insert output: lsp --help
$ flang lsp --help
flang lsp [--stdio]

Языковой сервер flang по стандартному вводу-выводу: рамки Content-Length, тело
JSON, как требует спецификация LSP. Запускается редактором, а не человеком —
вручную он будет молча ждать сообщений.

Работает слоем на самом flang («flang/self/lsp.flang») и умеет: диагностику
той же дорогой, что «flang check» — разбор, связывание, типы, завершаемость, —
дополнение, наведение с подписью и переход к объявлению.

Ограничение одно, и оно названо: у программы с «использует» беда
импортированного модуля уходит в журнал редактора, а не подчёркивается в его
буфере. «Место» (self/types.flang) поля файла не имеет, поэтому файл беды
называется тогда и только тогда, когда исходник один.

Печатать в stdout что-либо, кроме сообщений протокола, нельзя: редактор читает
оттуда рамки. Всё человеческое уходит в stderr.
```

## Next

- [Diagnostics reference](diagnostics.html) — every `FLANG_…` code and how to fix it.
- [Language reference](language.html) — what to write in the file.
- [How to write packages](packages.html) — what to do with the output of `lock` and `package`.
