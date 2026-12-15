[Back to README](../../README.md) · [Documentation index](../README.md)

# Porting a Python function to flang

Porting Python's `bisect_left` to flang requires explicit types,
preconditions and an expected result. The binary search example below
distinguishes assumptions uncovered during the port from properties
that the compiler can prove afterwards.

## 1. Scope of the check

The `flang check` command analyses the new flang implementation.
Comparison with the original requires a separate check, such as running
both implementations on identical inputs. The translators for subsets
of [C](c-into-flang.md) and [Python](../python-to-flang.md) use this approach.

## 2. The original Python function

The function `bisect_left` from the CPython standard library, Lib/bisect.py — the insertion
point for a value in a sorted list. It was chosen because it is short, pure (no I/O),
everyone knows it by heart, and it lives in someone else's tree, not ours.

The structure of the source (cut down to what was translated; the `key` branch is covered
separately in section 6):

```python
def bisect_left(a, x, lo=0, hi=None, *, key=None):
    """Return the index where to insert item x in list a, assuming a is sorted."""
    if lo < 0:
        raise ValueError('lo must be non-negative')
    if hi is None:
        hi = len(a)
    while lo < hi:
        mid = (lo + hi) // 2
        if a[mid] < x:
            lo = mid + 1
        else:
            hi = mid
    return lo
```

The result of the translation is
[`docs/examples/usage/lvalue.flang`](../examples/usage/lvalue.flang).

## 3. Implicit assumptions in the original function

Five of them are minor; the sixth is the main one.

**1. The loop is written as recursion.** `while lo < hi` in the translation is a recursive
function, and its termination has to be justified. What decreases here is not a list but a
difference, so the author names it: `убывает верх минус низ плюс 1`. The compiler does not
prove this decrease and checks it at runtime, in two places. Today the language has the form
`цикл … пока` with an `убывает` line; it is rewritten into the same kind of function
([What loops and classes are rewritten into](surface-sugar.md)).

**2. There are no default values.** `lo=0`, `hi=None` — the language has no such thing. The
result is two functions: «Место слева в отрезке» with explicit bounds, and «Место слева»,
which passes `0` and `длина элементы`. Along the way it became visible that `hi=None` in the
source does not mean "the bound is unknown" but "the bound is the end of the list", and that
the signature gave no way to tell these two meanings apart.

**3. There are no exceptions.** `raise ValueError('lo must be non-negative')` becomes a
**precondition**: `требует «низ неотрицателен» низ не меньше 0`. An exception is checked on
every call. A precondition is proved on the caller's side during the check; in the emitted C
only the by-name entry, through which outside values arrive, checks it.

**4. Indexing from the other end.** In Python `a[mid]` counts from zero; in flang
`элемент N в список` counts from one. It became `пусть номер равно середина плюс 1` and
`элемент номер в элементы`. This is a place where the foreign code and the translation
silently diverge if you miss it. One more thing: past the end of the list `a[mid]` raises
`IndexError` in Python, while a total function cannot look past the end at all, so the
index is first compared with the length of the list and checked to be whole, and only
then is the item taken.

**5. There is no integer division.** `(lo + hi) // 2` does not translate into a single
operator; it became `(сумма минус (сумма остаток от 2)) делить на 2`. The integer overflow
known from binary search in the Java standard library does not occur here: the language's
numbers are not machine integers. They have a limit of their own: these are IEEE-754 numbers,
exact up to 2⁵³−1.

**6. The source states that the list is sorted nowhere except the docstring.** This is the
main finding.

`bisect_left` works correctly only on a sorted list. The CPython code checks exactly one
condition — `lo < 0`. That the list is sorted is neither checked nor declared: it is the words
`assuming a is sorted` in a docstring, which the interpreter does not check. On an unsorted
list the function returns a wrong number without an error.

The translation had to name it:

```flang
тотальная функция «Неубывающий»
  принимает элементы: список числа
  возвращает признак
  …

тотальная функция «Место слева»
  принимает элементы: список числа, цель: число
  возвращает число
  требует «список неубывающий» («Неубывающий» от элементы) равен да
  …
```

The precondition is written, and the file passes the check (exit code 0). Section 4 shows
what came of it at call sites.

## 4. Checking preconditions at call sites

[`docs/examples/usage/lvalue-with-call.flang`](../examples/usage/lvalue-with-call.flang)
calls «Место слева» with a sorted list of literals:

```flang
тотальная функция «Куда встанет цена»
  принимает цена: число
  возвращает число
  пример «между сотней и пятью сотнями»
    дано цена равно 300
    ожидается 1
  «Место слева» от [100, 500, 900] и цена
```

```
$ bootstrap/flang check docs/examples/usage/lvalue-with-call.flang
FLANG_PRECONDITION_CALL … строка 70, столбец 3: вызов «Место слева» в функции
«Куда встанет цена» не снимает предусловие «список неубывающий» …
docs/examples/usage/lvalue-with-call.flang: не проверено — замечаний 1
```

Exit code 1. `не снимает` means "does not prove". The same error comes on the unsorted list
`[900, 100, 500]`. The check **rejects the correct call just as it rejects the wrong one**:
the kernel does not evaluate `«Неубывающий» от [100, 500, 900]`. It compares statements by
their form, and a precondition written as a call to your own function fits none of its rules.

The conclusion: **an implicit requirement can always be named, but it can be proved at call
sites only if it is written as an inequality or an equality over numbers, strings and
lists.** A domain predicate is, today, written down and checked at runtime, but calls are not
checked against it. More on this in
[Requirements and specifications](business-requirements.md), section 5.

## 5. Compiler results

The translation without the preconditions on the index range
([`lvalue.flang`](../examples/usage/lvalue.flang)):

```
$ bootstrap/flang check docs/examples/usage/lvalue.flang --proof
модуль «Place on the left»: функций 3, завершение доказано у 2, без доказательства завершения: 1
постусловие «место не левее низа» функции «Место слева в отрезке» — проверено только на тестах (примеров 1)
постусловие «место не правее верха» функции «Место слева в отрезке» — проверено только на тестах (примеров 1)
…
docs/examples/usage/lvalue.flang: доказано не всё — доказано 0, проверено только на тестах 2, не доказано 0, ложно 0 (постусловий и утверждений 2); независимая проверка повторила 0 из 0 — код возврата 3
…
```

With `--explain` the detailed report names the method for each function: «Неубывающий» —
"доказано структурой" (proved by structure), «Место слева» — "доказано композицией" (by
composition), «Место слева в отрезке» — "объявленной мерой … спуск ядром не выведен — на
веру": the decrease is accepted without proof and checked at runtime.

With `--strict` the same command exits with code **1**. The `FLANG_NOT_TOTAL` warning about
the built-in operation `элемент` ("the index may fall outside the list") becomes an error
under that flag, and the report is not printed. `bootstrap/flang test` on the same file:
«примеров 7, прошло 7, не прошло 0», exit code 0.

The outcome in numbers:

| | count |
|---|---:|
| functions translated | 3 |
| termination proved | 2 of 3 (structural 1, composition 1); for the third the decrease is declared and checked at runtime |
| postconditions proved for all inputs | **0 of 2** |
| postconditions tested only on the author's examples | 2 of 2 |
| runtime checks of the decrease | 2 places |

Both postconditions — "the result is not left of the low bound" and "the result is not right
of the high bound" — are written, checked at runtime and remain unproved. The termination of
the binary search itself is not proved either: it is checked on every recursive call.

### Adding slice bounds

Add the three preconditions on the index range that the source assumes (`низ не меньше 0`,
`верх не больше длины`, `низ не больше верх`), and the file no longer passes the check:

```
$ bootstrap/flang check docs/examples/usage/lvalue-with-slice.flang
FLANG_PRECONDITION_CALL … строка 46 … не снимает предусловие «низ неотрицателен»
FLANG_PRECONDITION_CALL … строка 46 … не снимает предусловие «низ не правее верха»
FLANG_PRECONDITION_CALL … строка 47 … не снимает предусловие «верх не дальше конца списка»
FLANG_PRECONDITION_CALL … строка 47 … не снимает предусловие «низ не правее верха»
… не проверено — замечаний 4
```

Exit code 1, four errors
([`lvalue-with-slice.flang`](../examples/usage/lvalue-with-slice.flang)).
The kernel does not infer the invariant that binary search maintains on every step, and the
recursive calls do not prove the function's own precondition. Today the choice is: leave
these preconditions out, and then the program says no more about them than the source, or
write them, and then the file fails the check.

## 6. Errors that went undetected

The `key=None` branch of `bisect_left` takes a **function as a parameter**. The expectation
was that it would not translate. It does:
`ключ: функция из числа в число`, applied as `ключ от (элемент … в элементы)`.
[`lvalue-by-key.flang`](../examples/usage/lvalue-by-key.flang):
«функций 4, из них с доказанным завершением 4 … замечаний нет», exit code 0;
`flang test` — «примеров 8, прошло 8, не прошло 0», exit code 0.

A function declared by name can be passed as a parameter. What cannot be done is passing a
function that arrives as data (for example, parsed from a settings file), or writing an
anonymous function in place of an argument of your own function.

## 7. The resulting contract

Before: one runtime check (`lo < 0`) and a phrase in the docstring. After: six named items,
each written in the code:

| item | how it is written | what happens to it | was it in the source |
|---|---|---|---|
| the list is non-decreasing | `требует «список неубывающий»` | not proved at call sites (section 4) | only in the docstring |
| the low bound is non-negative | `требует «низ неотрицателен»` | recursive calls do not prove it, code 1 (section 5) | `raise ValueError` at runtime |
| the high bound is not past the end of the list | `требует «верх не дальше конца списка»` | same, code 1 | nowhere |
| the low bound is not right of the high bound | `требует «низ не правее верха»` | same, code 1 | nowhere |
| the result lies between the low and high bounds | two `обеспечивает` | tested only, checked at runtime | nowhere |
| the function terminates on every input | `тотальная` + `убывает` | not proved: the decrease is checked at runtime | nowhere |

Of the six items, **none is proved**. All six are now **written in the code**, not only in a
docstring, and some of them are checked at runtime.

## 8. Review a port

1. Identify permitted inputs and the expected result. For a list search,
   specify the ordering and the slice bounds.
2. Test both implementations with an empty list, repeated values and
   boundary indices.
3. Check each precondition at its call sites. Distinguish run-time checks
   from proofs obtained before execution.
4. Save discrepant cases as tests and compare proof reports after a fix.

See [requirements and contracts](business-requirements.md),
[known limits](limits.md) and [coding guidelines](how-to-write-flang.md).
