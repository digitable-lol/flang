[Back to README](../README.md) · [Documentation index](README.md) · [По-русски](python-to-flang.ru.md)

# Translating Python functions to flang

The translator accepts a subset of Python and produces a flang module.
Run `flang check` on the result to check the generated program. Compare
its output with Python on representative inputs to test whether the
translation preserves the behaviour of the source. These checks serve
different purposes. Neither proves equivalence for all inputs.

## Translate a function

Run this command from the root of a source checkout with a built
compiler. Only the comparison tests need `python3`.

```sh
bootstrap/flang run flang/foreign/python/browser.fscript --function "«Translate program»" \
  --args '{"source": "def square(x: int) -> int:\n    return x * x\n", "name": "square"}'
```

The command returns a JSON object with four fields.

| Field | Contents |
| --- | --- |
| `unit` | The flang module as source text. |
| `verdicts` | One entry per function with its declaration and any reason for omitting `тотальная`. |
| `code` | The diagnostic code, or an empty string on success. |
| `why` | The diagnostic message, or an empty string on success. |

The keyword `тотальная` requests a termination check. To inspect what
the compiler established, save the contents of `unit` as a flang file
and run `flang check` with `--proof`.

## Examples

### Calling another function

The second function below uses the first one twice.

```python
def square(x: int) -> int:
    return x * x


def sum_of_squares(a: int, b: int) -> int:
    return square(a) + square(b)
```

The generated module contains both functions.

```flang
тотальная функция «square»
  принимает «x»: число
  возвращает число
  «x» умножить на «x»

тотальная функция «sum_of_squares»
  принимает «a»: число, «b»: число
  возвращает число
  («square» от «a») плюс («square» от «b»)
```

The translator puts identifiers in guillemets (`«…»`), so Python names
can coincide with flang keywords. Both `int` and `float` map to `число`.

### Recursion without a lower bound

The base case below is unreachable for a negative initial value of `n`.

```python
def countdown(n: int) -> int:
    if n == 0:
        return 0
    return countdown(n - 1)
```

Each recursive call subtracts one. With `n = -1` the next values are
`-2` and `-3`. The translator emits a plain `функция` declaration and
explains the missing bound in a comment.

```flang
примечание "Без «тотальная»: вызов на строке 4 уменьшает «n», но проверка перед ним не ограничивает «n» снизу (нужна вида n <= 0): на части входов рекурсия не кончается, поэтому перевод пишет «функция», а не «тотальная функция»"
функция «countdown»
  принимает «n»: число
  возвращает число
  если «n» равен 0
    то 0
    иначе «countdown» от («n» минус 1)
```

Changing the test to `if n <= 0:` gives a base case for negative
arguments as well. The translator then emits `тотальная функция`.

### Accumulating a result in a `for` loop

```python
def total(xs: list[int]) -> int:
    s = 0
    for x in xs:
        s += x
    return s
```

The translator turns the loop into a fold over the list. The function
`«total loop 3»` takes the current sum and one element and returns the
new sum.

```flang
тотальная функция «total»
  принимает «xs»: список число
  возвращает число
  пусть «s» равно 0
  пусть «s 3» равно (свёртка «xs» начиная с «s» как «s so far» и «x» → «total loop 3» от «s so far» и «x»)
  «s 3»

тотальная функция «total loop 3»
  принимает «s»: число, «x»: число
  возвращает число
  пусть «s 4» равно «s» плюс «x»
  «s 4»
```

Values in flang are immutable. Each assignment introduces a new name.
For example, `«s 4»` is the value of `s` assigned on line 4. A loop
that updates several variables passes a record through the fold.

## Supported Python syntax

| Python | flang |
|---|---|
| `def f(a: int, b: list[int]) -> bool:` | `функция «f»` with the same parameters. Missing parameter and return types default to `int` |
| `int`, `float` | `число` |
| `bool`, `True`, `False` | `признак`, `да`, `нет` |
| `str` | `строка` |
| `list[T]`, `[a, b]` | `список T`, `[a, b]` |
| `return`, `if` / `elif` / `else`, `a if c else b` | the value of the branch, `если … то … иначе` |
| `x = …`, `x += …`, `a, b = b, a + b`, `xs: list[int] = []` | `пусть` with a new name |
| `for x in xs`, `for i in range(…)`, `for c in text` | a fold and a function for one iteration |
| `while c:` | a recursive function with a declared measure (below) |
| `[f(x) for x in xs if c]` | `отобразить` and `отфильтровать` |
| recursion | a recursive call with a termination analysis |
| `+ - * / // % **`, comparisons, `and or not`, `in` | flang operations and small helper functions |
| `len abs min max sum sorted range str float list` | `длина` and helper functions |
| `xs[i]`, `xs[-1]`, `xs[a:b]`, `text[i]` | `элемент`, `голова`, `хвост`, helper functions |

The generated module includes any helper functions it uses, such as
`«Python remainder»` and `«Python range»`.

## Diagnostics

| Python input | Code | Reason or correction |
| --- | --- | --- |
| `class` | `FLANG_PYTHON_CLASS` | Use functions with explicit parameters. The translator has no model for mutable objects. |
| Module variables, `global`, `nonlocal` | `FLANG_PYTHON_GLOBAL` | Pass values as parameters. |
| `try`, `raise`, `assert` | `FLANG_PYTHON_EXCEPTION` | The translator cannot reproduce Python exception handling. |
| `print`, `input`, `open`, `with` | `FLANG_PYTHON_IO` | Move I/O outside the translated function. |
| `import` | `FLANG_PYTHON_IMPORT` | The translator reads one program without imports. |
| `while` without a recognised measure, `break`, `continue`, `return` inside a loop | `FLANG_PYTHON_LOOP` | Use a supported loop condition and return the final accumulator after the loop. |
| `xs.append(…)`, `xs[i] = …`, `del` | `FLANG_PYTHON_MUTATION` | Construct a new list. |
| Unsupported type annotation | `FLANG_PYTHON_TYPE` | Use a type from the table above. |
| A path without `return` | `FLANG_PYTHON_RETURN` | Python would return `None`. Return a value on every path. |
| Tuple values, dictionaries, `None`, `lambda`, methods, keyword arguments | `FLANG_PYTHON_CONSTRUCT` | These constructs have no translation. |
| Undefined name | `FLANG_PYTHON_NAME` | Check parameters and local definitions. |
| Invalid syntax, indentation, string or number | `FLANG_PYTHON_SYNTAX`, `FLANG_PYTHON_INDENT`, `FLANG_PYTHON_STRING`, `FLANG_PYTHON_NUMBER` | Check the source location in the message. |

In this example, `append` changes the list in place.

```python
def doubled(xs: list[int]) -> list[int]:
    result: list[int] = []
    for x in xs:
        result.append(2 * x)
    return result
```

The translator reports `FLANG_PYTHON_MUTATION` on line 4. Replace
`result.append(2 * x)` with `result = result + [2 * x]` to build a new list.

## Differences in behaviour

- **Integer precision.** Python integers have arbitrary precision. The
  flang type `число` represents every integer from −2⁵³ to 2⁵³ exactly.
  Outside that range, a calculation can lose precision even when the
  inputs fit. The translator does not use the arbitrary-precision type
  `точное целое со знаком`.
- **Floor division and remainder.** Python rounds `//` towards negative
  infinity. Its `%` result has the sign of the divisor, while the
  remainder in flang has the sign of the dividend. The translator
  supplies helpers for Python semantics.
- **Signed zero.** Equality in flang distinguishes `-0` from `0`.
  For products that can have a negative sign, the translator adds
  `плюс 0` to convert a negative zero to zero.
- **Number formatting.** The translator supports `str(…)` on integers.
  Python formats `3.0` and `True` as written. The corresponding flang
  values would print as `3` and `да`.
- **Indexing errors.** An invalid index stops the translated function.
  An unguarded `xs[0]` or a computed index in `xs[i]` or `text[i]` can
  prevent a `тотальная` declaration. The translator does not infer that
  `range(len(xs))` bounds the index. This affects `trace`,
  `position_of_largest` and `is_palindrome` from the `reverse` example.
  Computed indices use `«Python item»` or `«Python character»`.

## Termination of recursive functions

The translator recognises several ways to reduce a recursive call.

| Recursive argument | Condition or measure |
| --- | --- |
| `xs[1:]` | The caller has checked that the list is nonempty. |
| `n - 1` or another positive decrement | A preceding test such as `if n <= 0: return …` gives a lower bound. |
| `a % b` in place of `b` | Euclid's algorithm uses `b · b` as its measure. |
| A filtered tail, as in quicksort | The length of the list decreases. |

If the translator cannot justify a `тотальная` declaration, it emits
`функция` with a comment naming the reason. This propagates to callers.
Examples include binary search with `low` and `high`, the Collatz
sequence and the countdown above. An ordinary function may terminate
for every input even when the translator cannot establish a bound.

## Termination of `while` loops

A loop becomes a recursive function. It takes all variables the loop
reads or updates and returns the updated ones. A measure tracks
progress towards termination. The translator recognises two patterns.

- A counter changes by a constant step towards a bound. For `i += 1`
  under `i < n` the measure is `n - i`. A descending counter can use
  `i -= 2` under `i >= 0`.
- Integer division reduces a variable by a constant factor of at least
  two. In the example below, `x //= 10` reduces the measure `x`.

```python
def is_palindrome(x: int) -> bool:
    if x < 0 or (x % 10 == 0 and x != 0):
        return False
    rev = 0
    while x > rev:
        rev = rev * 10 + x % 10
        x //= 10
    return x == rev or x == rev // 10
```

The generated function declares the measure with `убывает`.

```flang
тотальная функция «is_palindrome loop 5»
  принимает «rev»: число, «x»: число
  возвращает «is_palindrome loop 5 state»
  убывает «x»
  если «x» больше «rev»
    то
      пусть «rev 6» равно («rev» умножить на 10) плюс («Python remainder by nonzero» от «x» и 10)
      пусть «x 7» равно «Python floor division by nonzero» от «x» и 10
      «is_palindrome loop 5» от «rev 6» и «x 7»
    иначе запись «is_palindrome loop 5 state» с «rev» равным «rev» и «x» равным «x»
```

For this program, `flang check --proof` returns 3. The compiler
accepts the declared measure but cannot prove that it decreases.
At runtime each iteration checks the new value of `x`. Failure to
decrease stops execution with `FLANG_MEASURE`. If the translator
cannot recognise a loop pattern at all, it reports `FLANG_PYTHON_LOOP`.

## Division by zero

The translation depends on what the translator knows about the divisor.

- **A nonzero literal.** Expressions like `n % 10`, `n // 10` and
  `x / 2` need no zero check. The first two use
  `«Python remainder by nonzero»` and `«Python floor division by nonzero»`.
- **An expression over unchanged parameters.** Outside a loop, a division
  such as `a // b`, `a % b` or `a / b` adds a postcondition to the function.
  The same restriction applies to any conditions that guard the division.
- **Other expressions.** The helper `«Python floor division»`,
  `«Python remainder»` or `«Python division»` checks the divisor at
  runtime. These helpers and their callers omit `тотальная`. Examples
  include `mean`, which divides by an iteration count, and `is_prime`,
  which takes a remainder with a loop variable.

For `return a // b` on line 2 the translator emits this postcondition.

```flang
  обеспечивает «обязательство 1 · строка 2: делитель в a // b не ноль» если («b») больше 0 то да иначе ((«b») меньше 0)
```

The proof checker finds the counterexample `a = 0, b = 0`.
A division guarded by `if`, `and`, `or` or a conditional expression
includes its branch condition in the postcondition. For `b != 0`
the generated test has the form `если не («b» равен 0) то (…) иначе да`.

## Compare the translation with Python

From the repository root, with `python3` on `PATH`, run the corpus tests.
Use `FLANG_TMP` to choose where to write temporary files.

```sh
bootstrap/flang run-script foreign-python:demo
```

The test reads `flang/foreign/python/corpus` and checks the following
results. The counts refer to the examples in that directory.

| Check | Expected result |
| --- | --- |
| Translation and `flang check` | 25 programs accepted by the test, including the division cases below. |
| Declarations and reasons in `corpus/expected.tsv` | 39 functions declared `тотальная` and 11 ordinary functions. |
| Calls in `corpus/inputs.tsv` | The 153 calls agree with `reference.py`. If both executions fail, the test counts a match. |
| Intentionally altered translations | All 61 variants produce a detectable difference. |
| Unsupported programs in `corpus/refused` | All 10 programs produce the expected diagnostic code. |

For the `division` program, `flang check` exits with code 1. The test
accepts a failed division postcondition only if the corresponding
function raises `ZeroDivisionError` in Python on a test input. This
applies to `floor_div`, `remainder` and `ratio`. A successful test run
therefore does not imply a successful `flang check` for each program.

The test uses `flang run --trust` for translations with unproved
measures. Runtime checks of the measure and postconditions still
apply. To test its ability to detect mistakes, the comparison also
runs altered translations. Depending on the source, it drops an
`if` branch, increments a literal or swaps the operands of an
operation where order matters.

## Build the browser translator

```sh
bootstrap/flang run-script playground:python
```

This compiles the translator from flang to JavaScript and writes
`docs/site/out/playground/python.js`. The browser needs no Python
interpreter. In **Python → flang** mode the playground calls
`translateForPage(source)`. Each generated module includes a function,
its callees and their helpers. The WebAssembly compiler checks each
module with `flang check /playground.flang --proof`.

[Translator design](adr/0058-a-foreign-language-enters-through-an-untrusted-translator.md)
· [Translating C](guide/c-into-flang.md)
· [Checking foreign code](guide/foreign-code.md)
