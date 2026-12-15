# Business rule catalogue

The `fspec/` directory stores business rules as function postconditions.
The compiler checks a rule against its implementation. A separate program
compares the set of rules with a saved snapshot. For a worked example,
see [one business rule](fspec.html). For the language syntax,
see the [flang specification](../spec.html).

## Check a single rule

The [first module](fspec/spec/01-discount-cap.flang) sets an upper bound
on a discount. Run the commands on this page from the repository root.

```flang
модуль «Спека 1: потолок скидки»

тотальная функция «Потолок скидки»
  принимает сумма: число
  возвращает число
  обеспечивает «скидка не больше 30» результат не больше 30
  обеспечивает «zh: 折扣不超过 30» результат не больше 30
  обеспечивает «en: discount is at most 30» результат не больше 30
  пример «потолок»
    дано сумма равно 1000
    ожидается 30
  30
```

```sh
flang check fspec/spec/01-discount-cap.flang --proof
```

The compiler proves three postconditions and the independent checker replays
all three proofs. The names are in Russian, Chinese and English. Each
postcondition states the same formula.

### Is the condition strong enough?

Save the following example as `stub.flang` and run `flang check stub.flang --proof`.

```flang
модуль «Заглушка»

тотальная функция «Потолок скидки»
  принимает сумма: число
  возвращает число
  обеспечивает «скидка не больше 30» результат не больше 30
  0
```

The check also passes for a function that always returns zero. Both
implementations satisfy the upper bound. If the discount must depend on
the order amount, add a postcondition that expresses that relationship.
An example with a specific amount can check an individual calculation.

## Review a change to the rules

Each line of [`snapshot.txt`](fspec/snapshot.txt) contains four fields
for one claim — file, function, claim name and proof goal.

```text
01-discount-cap.flang :: Потолок скидки :: скидка не больше 30 :: результат не больше 30
```

The catalogue checker, `guard.flang`, matches the first three fields and
compares the text of the goal. It checks in both directions to detect
removals, additions and replacements. Raising the cap from 30 to 1000
under the same name triggers a report. A reviewer still has to decide
whether weakening the requirement is acceptable.

Translated claim names use a language tag followed by `: `. The supported
tags are `ar`, `de`, `en`, `es`, `fr`, `hi`, `ja`, `pt` and `zh`. Keep function
and parameter names unchanged. The checker detects mismatched formulas and
unknown tags. It cannot assess the wording of a translation.

### Dependencies between modules

The [urgency markup rule](fspec/spec/03-urgency-markup.flang) imports
the discount calculation from the preceding module.

```flang fragment
модуль «Спека 3: наценка за срочность»
  использует «Спека 2: промо» из "./02-promo.flang"
```

The `flang check --proof` report lists the postconditions of the input
file. For instance, the report for `03-urgency-markup.flang` includes the
markup condition. To check the discount limit, inspect the report for the
module that defines the discount function.

```sh
flang check fspec/spec/02-promo.flang --proof
flang check fspec/spec/03-urgency-markup.flang --proof
```

The `specs:check` command reads each file's proof report separately.
For dependencies between files in the same catalogue, include the relative
path in the `использует` declaration as shown above. A selective import
with `только` must keep the functions with proved rules in scope. A local
function with the same name needs its own proof.

The catalogue requires a proof of every claim. An empty catalogue, a file
without claims or a condition checked only on examples fails the check.
If `check --proof` exits with code 3, use its report to locate the unproved
condition, then check it again after your changes.

## Add a rule

1. Create a numbered file in `fspec/spec/`. Declare the module with
   `модуль «Спека N: …»` and import any dependencies with `использует`.
2. Give the condition a name with `обеспечивает «имя» …`. Add examples
   for boundary values and run `flang check <file> --proof`.
3. Try an incorrect implementation. If it still satisfies the condition,
   consider strengthening the condition and repeat the check.
4. Run `flang io fspec/snapshot.flang`. This overwrites `fspec/snapshot.txt`.
   Review the changes with `git diff -- fspec/snapshot.txt`.
5. Run the catalogue check and its test suite.

```sh
flang run-script specs:check
flang run-script specs:forgery
```

`specs:check` runs `guard.flang` with `--на-веру` (`--trust`).
`specs:forgery` checks that the program catches known errors, including
an omitted function in a selective import, a changed condition under its
original name and contradictory rules in different files.

## Contradiction examples

The table gives the exit code of `flang check <file> --proof` for each
[experiment](fspec/experiments). Check paired files separately in the
order shown.

| program | what is written in it | code |
|---|---|---:|
| `contradiction-without-example.flang` | two incompatible `обеспечивает` on one function, no example | 1 |
| `contradiction-one-function.flang` | the same plus the author's example | 1 |
| `contradiction-in-requirements.flang` | two incompatible `требует` and a caller | 1 |
| `contradiction-delivery-window.flang` | "no longer than three days" and "no faster than seven" | 1 |
| `contradiction-money-rounding.flang` | "the total is a whole rouble" and "the total has fifty kopecks" | 1 |
| `contradiction-return-defect.flang` | two return rules in one function | 1 |
| `contradiction-tax-theorem.flang` | "the rate is at most 20" and "at least 27", a theorem under each | 1 |
| `contradiction-weight-requirements.flang` | `требует` "heavier than ten" and "lighter than five", and a caller | 1 |
| `theorem-on-false.flang` | an attempt to prove a false statement | 1 |
| `false-claim-strict-discount.flang` | "a discount strictly lowers the price" — false on a zero order | 1 |
| `false-claim-not-a-number.flang` | the same, the price declared `число`: false on NaN | 1 |
| `false-claim-negative-zero.flang` | "reversing a zero payment is zero" — false on minus zero | 3 |
| `spec-legacy.flang` + `spec-new-feature.flang` | the new rule contradicts the imported rule | 0 and 1 |
| `conflict-cap-legacy.flang` + `conflict-cap-heir.flang` | the new rule requires at least 50 and imports the earlier rule | 0 and 1 |
| `conflict-rights-legacy.flang` + `conflict-rights-heir.flang` | the new rule denies guests read access | 0 and 1 |
| `silent-drop-legacy.flang` + `silent-drop-heir.flang` | a selective import (`только`) drops one rule | 0 and 0 |
| `superseded-cap-30.flang` + `replacement-cap-45.flang` | one rule replaces another without importing it | 0 and 0 |

Exit code 1 indicates an error in these examples. In
`contradiction-without-example.flang`, the compiler detects a violation
at amount 0 even without a user example. Exit code 3 leaves the question
open. For the negative zero example, try adding that input to the tests.

In the last two rows both checks return 0. Checking a single file cannot
tell you which rule disappeared when a module was replaced. Comparing
against the snapshot can.

## Catalogue files

| Path under `fspec/` | Purpose |
|---|---|
| [`spec/*.flang`](fspec/spec) | Rules and examples |
| [`policy.flang`](fspec/policy.flang) | Acceptance criteria |
| [`guard.flang`](fspec/guard.flang) | Comparison of source files, compiler reports and saved conditions |
| [`snapshot.txt`](fspec/snapshot.txt) | Saved conditions |
| [`snapshot.flang`](fspec/snapshot.flang) | Snapshot generator |
| [`forgery.flang`](fspec/forgery.flang) | Test catalogues with known errors |
| [`clarifications.flang`](fspec/clarifications.flang) | Questions for the author when a proof fails |
| [`experience/`](fspec/experience) | A requirement and two possible clarifications |
| [`experiments/`](fspec/experiments) | Contradictions and boundary cases |
| [`settings.txt`](fspec/settings.txt) | Paths to the compiler and rule directory |

See also [proof coverage](what-is-proved.html),
[postcondition forms](what-the-kernel-accepts.html)
and [diagnosing a failed proof](proof-refused.html).
