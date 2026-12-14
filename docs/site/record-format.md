# The proof record and the independent check

Use `flang check --proof --record` to save a proof record.
A separate C program reads that file alongside the source and checks the
recorded steps independently.

## Getting a record

Save the [example with three postconditions](how-proofs-work.html)
as `tri.flang` and run the command in the same directory.

```bash
flang check tri.flang --proof --record tri.proof
```

The command creates `tri.proof` and exits with code 3. Of the three
postconditions, one is proved, one is tested only and one is unproved.
The file contains results for all three.

```text
запись доказательства 1
исходник tri.flang
…
ядро 2
утверждений 3
…
утверждение «сдача не отрицательна» функции «Сдача» строка 7
  вид postcondition
  вердикт доказано
  теоремы нет
  правило «неотрицательность по построению»
  …
    вывод 1 Н3 ⟨цена не меньше 0⟩ строка 4
    …
конец утверждения
…
конец записи
```

The header identifies the format version, source file and checksums.
Each claim has a separate block. The proved claim includes an inference
rule and its steps. Ellipses indicate omitted text.

The [format specification](https://github.com/digitable-lol/flang/blob/dev/docs/flang/proof/record-format.md)
defines the grammar.

## Checking a record

From the repository root, build the C checker and give it the source
and the proof record.

```bash
make -C flang/proof/checker
flang/proof/checker/сверщик tri.flang tri.proof
```

The checker returns 0 because it replayed one proof out of one. This is
consistent with the compiler returning 3. The compiler asks whether every
postcondition has a proof. The checker verifies the proofs that exist.

| Checker exit code | Meaning |
| --- | --- |
| 0 | The record matches the source and all available proofs replayed. |
| 1 | The record or a proof step is invalid, or the source has changed. |
| 3 | Some proofs could not be replayed, or there were none to replay. |

To test rejection, change the first premise in a copy of the record.
Rule `Н3` establishes a lower bound of zero. It cannot establish a bound of five.

```bash
sed 's/цена не меньше 0/цена не меньше 5/' tri.proof > forged.proof
flang/proof/checker/сверщик tri.flang forged.proof
```

The checker exits with code 1. The original `tri.proof` stays intact.

When `checker` is available, `flang check --proof` includes the independent
result in its report. Set `FLANG_CHECKER` to specify the executable path.
Run `flang run-script checker:second` in a repository clone to compare
the C and Lean 4 checkers.

## The version number and what it promises

The first line of a record names the format version:
`запись доказательства 1`. The checking program refuses a record with any other
number. The kernel number (`ядро 2` in the header) is a different thing: it
speaks of the inference rules, not of the shape of the text, and is not
promised here.

Until the version number changes:

- The header lines stand in the same order and start with the same words:
  `исходник`, `строк`, `знаков`, `отпечаток`, `ядро`, `утверждений`,
  `отпечаток256`, `отпечаток раскрытия` (in a file with sugar), `тотальностей`, `законов`.
- Every kind of line and every block reads the way it read. A line is not
  renamed, removed or given another meaning.
- A version 1 record issued earlier is read by a program built later.

The number changes on a removed or renamed line, a different order of header
lines, a different meaning of a value, or a different way to compute the
fingerprints. A new kind of line or block does not change the number but changes
the fingerprints written below.

Run `flang run-script record-format:check` in a repository clone
to compare both format fingerprints with the values below.

- **The printer fingerprint** is the SHA-256 of the set of line kinds in fresh
  records of five reference programs of the tree. A new kind of line or block
  moves it; a different source does not.
- **The reader fingerprint** is the SHA-256 of the closed list of line
  templates by which the C program refuses an unknown line.

If a fingerprint disagrees with the written one, the check fails with the words
«смена формата записи без записи в журнал» (the record format changed without
a journal entry).

## Version 2

The command `flang check --proof --record file --record-version 2` writes the same
record as version 2. The content is the same; the words change:

- the first line is `proof record 2`;
- the frame words («утверждение», «вердикт», «строка», «доказано» …), the names
  of inference rules, the short names of rules (`Разв2` → `Unfold2`) and the names
  of built-in operations are written as keys that belong to no natural language;
- a formula in angle brackets `⟨…⟩` is written in signs (`=` `≠` `<` `≤` `>` `≥`
  `+` `−` `·` `/` `∧` `∨` `¬` `⊤` `⊥` `∀` `∃` `ℕ`) and concept keys (`result`,
  `if`, `length` …) — the same for a Russian, an English and a Chinese program.
  The author's names stay as written; a name that would look like a key is put in
  guillemets.

The `checker` program reads both versions: it translates version 2 back into
version 1 and checks it as usual. Russian forms are chosen by position (`равно`
after `дано`, `равным` when a record is built, the genitive of a type after
`список` and `от`). Where the author wrote another form of the same word, version
2 does not match the program while version 1 does: of the 250 programs `checker`
is tested on, two (the author wrote `равно` where `равен` is expected); the other
248 get the same answer for both versions. The record is bound to the program the
same way as version 1: line and character counts and fingerprints of the source
text.

## Fingerprints of version 1

Format version 1 is recognised today by two fingerprints:

```
запись доказательства 1
printer fingerprint 50f33cdf7bb8346ed2a78955a88b346f1277f36ca53c9c8ae982638beacfc3ab
reader fingerprint 54a82e1f14c1be38c78cc2339089c61513001ce426060617e30f8e41a6cd7f38
```

A new kind of line or block changes the fingerprints, not the version number.

Next: [Diagnostics reference](diagnostics.html) — the second promise outward: the
`FLANG_*` codes do not appear or vanish silently.
