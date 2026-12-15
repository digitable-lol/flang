# Reference semantics in Lean

The implementation in `flang/proof/lean/Binary64.lean` and
`flang/proof/lean/Semantics/` defines the behaviour of the supported
flang expressions in Lean 4. You can run it on the syntax tree produced
by `flang ast` and compare the result with the interpreter or generated C.

[ADR-0136](adr/0136-a-reference-semantics-in-lean-is-the-yardstick-for-the-checker-and-the-print.md)
describes the intended relationship between this definition and the
proof checker. The theorems below cover parts of that relationship.

## Numbers: `Binary64.lean`

A number is a binary64 value: not-a-number, a signed infinity, or a signed finite value counted
in units of 2⁻¹⁰⁷⁴ (so the subnormals and both zeros are ordinary values). One function,
`«округлить»`, rounds an exact non-negative rational to the nearest value with ties to even and
turns everything at or above 2¹⁰²⁴ into infinity. Addition, subtraction, multiplication, division
and remainder compute the exact result and round it once; comparison and `Object.is` equality
follow IEEE 754 and the language. `«вБиты»` and `«изБит»` convert to and from the 64-bit pattern.

Proved about the rounding, without `sorry` and on the three standard axioms:

| theorem | statement |
|---|---|
| `«окрЕд-моно»` | rounding is monotone on non-negative rationals |
| `«окрЕд-точно»`, `«окрЕд-сетка»` | a value on the binary64 grid rounds to itself |
| `«окрЕд-дважды»` | rounding twice is rounding once |
| `«окрЕд-отношение»` | equal rationals round alike, whatever the fraction |

Lean's own `Float` is opaque, so it is used only as an oracle: `Semantics/Run.lean hardware N`
draws operands from random bit patterns, the subnormal range, the overflow edge and integers
near 2⁵³ and compares every operation and `Float.ofInt` with the hardware bit for bit.

## The model rounds in binary64

`Model.lean` keeps rounding abstract: every rule theorem holds for any rounding that is exact on
small integers and monotone. Its instance is now `«Двойная»`, built from `«окр64»`, the binary64
rounding of an integer with overflow to infinity; both properties are proved. The coarse instance
is gone, and the counterexamples of `Rules.lean`, `Term.lean` and `Consistency.lean` are computed
in binary64 by the kernel.

`Semantics/Numbers.lean` ties the model to the reference through `«вД64»`, the embedding of a model
number into binary64:

| theorem | statement |
|---|---|
| `«окр64-это-д64»` | the model rounding of an integer is the binary64 rounding |
| `«вД64-неБольше»`, `«вД64-меньше»`, `«вД64-равен»` | order and equality are those of binary64 |
| `«вД64-отр»` | negation is binary64 negation |
| `«вД64-плюс»` | addition is binary64 addition unless both summands are minus zero |
| `«умножить-кон-кон»` | a non-zero product of finite numbers is the binary64 product |
| `«остаток-кон-кон»` | the remainder of finite numbers is the binary64 remainder unless it is a zero with the sign of a negative dividend |

What the model still does not distinguish is the sign of a zero sum: `«знак-нуля-суммы»` shows
`−0 + −0`. Equality is `Object.is`, so such a zero is not equal to `0` in the language while the
model says it is. The language makes a zero product, quotient and remainder `+0`, and so does the
reference, so `0 × −5` and `−5 остаток от 5` agree with the model.

## The language core: `Semantics/Eval.lean`

Values are numbers, strings, flags, nothing, lists, records and variants; a function value is the
variant tagged with the function name, as in the interpreter. An exact integer is a list of
numbers, its digits in base 2²², exactly as at run time. The expression tree is the one `flang ast`
prints: literal, name, binary operation, `если`, `пусть`, call, `разбор` with the patterns `пусто`,
head and tail, variant, literal and `любое`, `свёртка`, `отобразить`, `отфильтровать`, list,
record, constructor, field, the built-in forms and function references with application.

`«выч» P n ρ e` evaluates `e` in the environment `ρ` with `n` units of fuel; fuel bounds the depth
of evaluation, so the definition is total. A call evaluates the arguments, binds them to the
parameters in a fresh environment, evaluates the body and checks every postcondition, as the
interpreter does. A call where the totality analysis marked a descent of a declared measure and
the kernel did not prove it first checks the measure, as the print does: the measure at the
callee's arguments is smaller than the caller's, not below zero and whole, or the call refuses
with `FLANG_MEASURE`. A zero product, quotient or remainder is `+0`. A run ends with a value, an error with its code, out of fuel, or outside the
reference (exact fractions, `хеш256`).

## Theorems about evaluation

| theorem | statement |
|---|---|
| `«топливо-моно»` | an answer other than out of fuel stays the same with more fuel |
| `«подст-верна»` | substituting values for names equals evaluating in an environment with those values |
| `«окружение-неважно»` | only the free names of an expression matter |
| `«подстВыр-верна»` | substituting argument expressions is sound when no binder captures their names |
| `«развёртка-доводами»` | a call that evaluates to `v` can be replaced by its body with the argument expressions put in place of the parameters: the result is `v` again |
| `«развёртка-без-подстановки-ложна»` | unfolding without putting the arguments in place changes the value |
| `«развёртка-с-захватом-ложна»` | unfolding where a binder of the body captures an argument name changes the value |
| `«обход-верен»` (`Semantics/Walk.lean`) | the tree the symbolic walk builds from an expression of literals, names, binary operations, `если`, `пусть`, calls, forms, patterns, fields, lists, folds, filters and maps gives the value of `выч` whenever `выч` gives a value |
| `«обходСлучаев-верен»` | the tree of a match over variant and list patterns gives the value of `разобрать` |
| `«дерево-функции-верно»` | the tree of a function with preconditions and postconditions gives the answer of the reference — a value or the refusal of a condition — whenever the expressions of the function evaluate without error on the input |
| `«смысл-C-верен»` (`Semantics/Bridge.lean`) | a C tree that reads back into the tree of a function means the answer of the reference on the same inputs |

`«развёртка-доводами»` is the reference form of the unfolding move of the checker: it needs the
count of arguments to match, the free names of the body to be its parameters, and no argument
name to be bound inside the body. The last two theorems show that each condition is needed.

## Comparing implementations

From a repository checkout with Lean and a built compiler, run

```sh
bootstrap/flang run-script lean:reference
```

The plan `flang/proof/lean/reference.fscript` runs the following checks.

1. Build `Binary64.lean`, `Semantics/Eval.lean` and `Semantics/Json.lean`.
2. Read the files in `flang/proof/examples` using `flang ast`. For each
   accepted file, evaluate the examples in Lean and compare their values
   with the expected results.
3. Evaluate generated numeric expressions at the limits of binary64
   in both implementations. Compare the formatted values exactly.
4. Compare the binary64 operations with hardware results.

Any disagreement fails the check. The Lean crosscheck workflow also
runs this plan. See [translation validation](translation-validation.md)
for comparisons with generated C.

## Outside the theorems

- The model world is not yet built from the reference: the checker's acceptance is proved in
  every world of the model, and the facts that tie a world to a program are still assumed.
- The unfolding of the model (`«развёртка?»`, `«развернутьВызов?»`) is proved on model terms;
  the translation of model terms into the reference tree, which would carry it over, is not written.
- The moves of the record (`ход …`) have no theorem in either semantics.
- Exact fractions and hashing are outside the reference.
- The sign of a zero sum is not modelled.
- Reading the text of a record and of the `flang ast` output is trusted.
