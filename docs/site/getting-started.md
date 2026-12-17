# Your first program

Write a function that doubles a non-negative integer, test it with a single
input and prove a bound for all valid inputs. [Install flang](install.html)
before running the commands.

## Write

File `hello.flang`:

```flang
module «Hello»

total function «Twice»
  accepts n: nat
  returns number
  ensures «the doubled value is at least the original» result is at least n
  example «twice two»
    given n equals 2
    expected 4
  n plus n
```

What each part does:

| Part | Familiar name | What the compiler does with it |
| --- | --- | --- |
| `total` | termination declaration | checks termination, which follows here from the absence of recursion |
| `accepts` / `returns` | parameter and result types | checks them before anything runs |
| `ensures` | postcondition | tries to prove it for every input; the name in `«…»` is required, messages refer to the postcondition by it |
| `example` | a unit test inside the function | runs it on every check |
| last line | the function body | — |

Names of modules, functions and tests are written in guillemets `«…»`. The
quotes `"` and `'` do not work for names: guillemets are how the compiler
tells your name from a keyword.

## Check

By default, the compiler reports results in Russian. Set `FLANG_LANG=en`
to get English summaries from `check`. The output below is abbreviated.

```bash
FLANG_LANG=en flang check hello.flang
```

```text
module «Hello»: functions 1, with termination proved 1; types 0
FLANG_DEPRECATED warnings: 1 …
hello.flang: verified — proved 1, only tested 0, not proved 0 (postconditions and statements: 1); no problems found
```

The compiler proved termination and the postcondition. It exited with code 0.
The warning refers to `number`. Add `--explain` to see which declaration uses it.

### Why the parameter has the type `nat`

Change `accepts n: nat` to `accepts n: number` and check again.

```bash
FLANG_LANG=en flang check hello.flang
```

```text
…
FLANG_BOUND_ON_NAN in file hello.flang, line 6, column 3: postcondition «the doubled value is at least the original» of function «Twice» is FALSE …
…
hello.flang: not verified — problems found: 1
```

The check exits with code 1. The floating-point type `number` includes NaN.
Adding NaN to itself produces NaN, and the comparison `NaN >= NaN` is false.
Negative numbers would also violate the bound. Restore `nat`, which accepts
integers from 0 to 2⁵³−1.

## Run the tests

```bash
flang test hello.flang
```

```text
hello.flang: примеров 1, прошло 1, не прошло 0
```

Exit code 0. The line reads "1 test, 1 passed, 0 failed".

## Run a function

```bash
flang run hello.flang --function Twice --args '{"n": 21}'
```

```text
доказано: утверждений 1
42
```

The compiler reports one proved postcondition. The function returns 42
and the command exits with code 0. By default, `run` rejects programs with
unproved postconditions.

On the command line the function name is written without guillemets. `--args`
takes a JSON object whose keys are the parameter names from the `accepts` line.
Each argument is checked against the declared type before the computation:

```bash
flang run hello.flang --function Twice --args '{"n": -3}'
```

```text
доказано: утверждений 1
FLANG_TYPE: вызов функции «Twice»: аргумент «n»: -3 вне неотрицательное
```

Exit code 1. The second line reads "argument «n»: -3 is outside `nat`". The
function was not computed.

## See what is proved

```bash
FLANG_LANG=en flang check hello.flang --proof
```

```text
…
module «Hello»: functions 1, termination proved for 1
постусловие «the doubled value is at least the original» функции «Twice» — доказано
total: postconditions and statements 1 — proved 1, only tested 0, not proved 0
hello.flang: verified — proved 1, only tested 0, not proved 0, false 0 (postconditions and statements: 1); the independent check replayed 0 of 1 — exit code 0
```

The individual result still appears in Russian. The word `доказано` means
the compiler proved the bound for every `nat`. The example tested only 2.

The independent checker replayed zero of the proofs in this file. To require
independent verification, add `--independent`. See [Proof checking](trust.html)
for the difference and [Your first proof](first-proof.html) for a case that
needs a precondition.

## Code in another language

The command `flang emit hello.flang --target c --out ./out` generates a C
project from the program; `make -C ./out` builds it. There are
{{цели.поАнглийски}} target languages: {{цели.список}}. Step by step:
[Generating C and JavaScript](emit-walkthrough.html).

## Next

[Practical guide](learning.html) continues with two problems. Check an order and calculate a refund.

- [Your first proof](first-proof.html) — the compiler finds a bug, you fix it
  and write a proof
- [Language tour](tour-functions.html) — the language in order, six pages with
  exercises
- [Which construct to use when](which-construct.html) — what to write instead
  of enum, Optional, Result, map, filter, reduce
