# What is proved in flang itself

The compiler, the standard library and the examples use the same proof kernel
as user programs. The source inventory counts {{корпус.файлов}} flang files.
Function and proof counts below come from the most recent full analysis.
These measurements run separately, so they may cover different revisions.

## Termination checks for {{корпус.тотальных}} of {{корпус.функций}} functions

| Termination check | Functions | Run-time check |
| --- | ---: | --- |
| No recursion | {{носители.композиция}} | no |
| Recursion on a part of the argument: a list tail, a field | {{носители.структура}} | no |
| `неотрицательное` goes down by 1 | {{носители.точныйШаг}} | no |
| `число` goes down by a constant | {{носители.постоянныйШаг}} | yes |
| A declared measure (`убывает`) | {{носители.мера}} | yes |

For large floating-point numbers, subtracting one can round back to the same
value. The final two rows include functions with run-time checks. A declared
measure alone does not establish termination. See
[Declared measures and termination](trust.html#declared-measures-and-termination).

The remaining {{корпус.обычных}} functions have no `total` declaration.

## Postconditions and statements

The report groups {{утверждения.высказано}} claims by outcome.

| Outcome | Claims |
| --- | ---: |
| Proved | {{утверждения.доказано}} |
| Proved under an additional assumption | {{утверждения.приУсловии}} |
| Refuted | {{утверждения.отвергнуто}} |

The remaining claims either passed only on examples or lack a test and a proof. See
[Reading a proof report](how-proofs-work.html) for the diagnostic wording.

## Independent checks

A compiler proof and an independent replay are counted separately.
[Proof checking](trust.html) shows how to require independent replay and
interpret a partial result.

## The compiler's own code is not checked in full

`flang check` stops a check that went over the step limit, with the code
`FLANG_RECURSION_LIMIT`. On the largest files of the compiler this happens
before all tests and proofs are checked. The key `--step-limit N` raises the
limit.

If the compiler cannot check all the laws of a category or process declaration,
it lists the incomplete checks and exits with code 2.

## How to check it yourself

| What | Command |
| --- | --- |
| The proof report of one file | `flang check <file> --proof` |
| The same as JSON | `flang check <file> --proof --json` |
| Code 0 only if everything is proved | `flang check <file> --proof --strict` |
| Code 0 only if the independent check repeated every proof | `flang check <file> --proof --independent` |

## Next

- [What you are trusting](trust.html) — what stands behind the word «доказано».
- [Known limitations](limits.html) — what the language cannot do.
- [Comparison on classic lemmas](mathematics.html) — what the kernel takes from
  75 lemmas of Coq and Lean textbooks.
