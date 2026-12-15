# What a proof covers

Run `flang check file --proof` to compare the number of claims proved
by the kernel with the number replayed independently. These counts
can differ. Add `--independent` to require replay of every proof.
Combine `--strict` with `--proof` to reject files that have no claims.

The result concerns the flang source under the language model. Applying
it to a running program requires additional evidence. The following
checks address different parts of that argument.

## Generating C

The generator `flang/self/emit-c.flang` produces C source.
The tool `flang/translation/matcher.c` checks its structure.
[Translation validation](translation-validation.md) compares the C
function with its [reference semantics in Lean](reference-semantics.md).
The scope of agreement depends on the comparison method.

| Method | Scope of agreement |
| --- | --- |
| Exhaustive enumeration of a finite domain | Every input in that domain. |
| Symbolic comparison | Matching decision trees under the stated assumptions for supported expressions. |
| Sampling | Only the inputs that were compared. |

Checking one program cannot establish the correctness of the generator
on arbitrary inputs. Parsing, the C runtime
`flang/src/emit/c/flang_runtime.c`, the host and the C compiler introduce
additional assumptions. Results for C do not carry over to other targets.

[ADR-0163](adr/0163-the-printed-c-is-validated-function-by-function-against-the-reference.md)
describes translation validation.
[ADR-0124](adr/0124-the-c-print-is-checked-per-program-by-structure-and-by-contract.md)
proposes checking function and runtime contracts with CBMC and using
CompCert. Those steps are part of the design. Running `flang emit` alone
does not perform them.

## Processes and scheduling

The scheduler affects the order in which messages are handled.
Replaying a schedule checks only that sequence of events.
The code in `flang/concurrency/temporal/` implements the bounded search
of a finite model described in
[ADR-0165](adr/0165-always-properties-of-a-finite-process-model-are-explored-to-a-bound-and-never-called-proved.md).
A log lets you replay a counterexample. Absence of a violation up to
the search bound leaves longer executions unresolved.

[ADR-0125](adr/0125-properties-over-time-are-invariants-and-measures-and-finite-models-are-explored.md)
describes proofs of invariants and progress properties. A claim that
an event eventually occurs needs explicit assumptions about scheduling
fairness and responses from the environment.

## Categories and algebraic laws

How a law is checked depends on the form of the claim.

- For [declarations in a program](site/categories.md), inspect each
  law in the report. The kernel can prove monad laws, for instance,
  while checking inverse morphisms uses values from examples only.
- For [abstract category theorems](flang/category-proofs.ru.md)
  (in Russian), the checker validates steps in a path equality.
  An example in one category cannot establish a result for all categories.

Check how the declaration was translated into a claim, which type the
claim concerns and which steps were replayed. Associativity of integer
addition, for example, does not imply associativity of rounded binary64
addition. See [ADR-0126](adr/0126-category-laws-close-in-two-works-and-the-remainder-is-named.md).

## Independent checking and semantics

The [C checker](flang/proof/checker/README.md) matches a proof record
to its source and replays supported steps. A separate implementation
in Lean is in `flang/proof/checker/second/`. Run the following commands
from the repository root.

```sh
bootstrap/flang run-script checker:second
bootstrap/flang run-script lean-soundness:check
bootstrap/flang run-script lean:reference
```

The first command compares the checkers on a collection of records.
Known disagreements are listed in
`flang/proof/tables/second-checker-disagreements.tsv`.
The second checks theorem coverage for the checking rules.
The third compares reference evaluation with compiler results.

Agreement on a corpus cannot detect errors shared by both implementations.
Theorems about the model have assumptions of their own. In particular,
the connection between the model and the source program and the accuracy
of record parsing need separate justification. See the
[trusted base](flang/proof/checker/trusted-base.md) and
[ADR-0136](adr/0136-a-reference-semantics-in-lean-is-the-yardstick-for-the-checker-and-the-print.md).
