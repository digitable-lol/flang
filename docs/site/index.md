# flang documentation

flang is a statically typed functional language. A function can specify
which inputs it accepts and what must hold about its result. The compiler
runs the examples and tries to prove the result satisfies the specification
for every permitted input.

[Install flang](install.html) · [First program](getting-started.html) · [Practical guide](learning.html) · [Language reference](language.html)

## User Story

A customer requests 40% off, but the card allows up to 30%.
[Write a checkout rule](user-stories.html) and [test four purchases](playground.html#example=story-cases).

## Sum a list

Save this program as `sum.flang` or run it in the browser.

```flang
module «Example»

total function «Sum»
  accepts items: list of nat
  returns number
  ensures «the sum is not negative» result is at least 0
  example «one, two, three»
    given items equals [1, 2, 3]
    expected 6
  match items
    case empty
      then 0
    case head h and tail t
      then h plus («Sum» of t)
```

[Open the example in the playground](playground.html#text=bW9kdWxlIMKrRXhhbXBsZcK7Cgp0b3RhbCBmdW5jdGlvbiDCq1N1bcK7CiAgYWNjZXB0cyBpdGVtczogbGlzdCBvZiBuYXQKICByZXR1cm5zIG51bWJlcgogIGVuc3VyZXMgwqt0aGUgc3VtIGlzIG5vbi1uZWdhdGl2ZcK7IHJlc3VsdCBpcyBhdCBsZWFzdCAwCiAgZXhhbXBsZSDCq29uZSwgdHdvLCB0aHJlZcK7CiAgICBnaXZlbiBpdGVtcyBlcXVhbHMgWzEsIDIsIDNdCiAgICBleHBlY3RlZCA2CiAgbWF0Y2ggaXRlbXMKICAgIGNhc2UgZW1wdHkKICAgICAgdGhlbiAwCiAgICBjYXNlIGhlYWQgaCBhbmQgdGFpbCB0CiAgICAgIHRoZW4gaCBwbHVzICjCq1N1bcK7IG9mIHQpCg)

The `check` command checks types, termination and postconditions. Set
`FLANG_LANG=en` for English summaries. Some diagnostics remain in Russian.
An ellipsis (`…`) marks omitted output.

```bash
FLANG_LANG=en flang check sum.flang
```

```text
module «Example»: functions 1, with termination proved 1; types 0
FLANG_DEPRECATED warnings: 1 …
sum.flang: verified — proved 1, only tested 0, not proved 0 (postconditions and statements: 1); no problems found
```

The check exits with code 0. The `FLANG_DEPRECATED` warning refers to
the `number` type. Add `--explain` to locate the declaration.

| Declaration | Result |
| --- | --- |
| `total` | The recursion terminates. Each call processes a shorter list. |
| `ensures` | The sum is non-negative. The empty list sums to zero, and adding a non-negative item preserves the bound. |
| `example` | The function returns 6 for `[1, 2, 3]`. |

Pass the arguments as a JSON object. The key `items` matches the parameter
name in the `accepts` clause.

```bash
flang run sum.flang --function Sum --args '{"items": [1, 2, 3]}'
```

```text
доказано: утверждений 1
6
```

The first line reports one proved claim. The second line is the result.

Replace `plus` with `minus` and run `FLANG_LANG=en flang check sum.flang` again.

```text
…
FLANG_EXAMPLE: пример «one, two, three» функции «Sum»: FLANG_PROPERTY: нарушено свойство «the sum is not negative» функции «Sum»
…
sum.flang: not verified — problems found: 1
```

The recursive call on `[2, 3]` returns −1. The example exposes a postcondition
violation and the compiler exits with code 1. Restore `plus` before running
the program.

## Interpret the results

A file can pass `check` with unproved postconditions. Run
`flang check sum.flang --proof` to see which claims were proved, which
were only tested and which proofs an independent checker could replay.

[Proof checking](trust.html) · [Category theory](categories.html) ·
[Comparison on classic lemmas](mathematics.html)

## Run and compile

Functions operate on immutable values. For I/O, they return descriptions of
actions such as reading a file. The `flang io` command performs the actions
and passes the results back to the program.

`flang emit` generates code for {{цели.поАнглийски}} languages — {{цели.список}}.
See [Installation](install.html) to install flang {{выпуск.версия}} and
check your version with `flang --version`.

## Start here

| Task | Documentation |
| --- | --- |
| Write a function and run tests | [Your first program](getting-started.html) |
| Check an order, diagnose a bug and prove a refund amount | [Practical guide](learning.html) |
| Learn the syntax | [Language tour](tour-functions.html) and [language reference](language.html) |
| Find a function or command | [Standard library](stdlib.html) and [command line](cli.html) |
| Study category theory | [Graph, module index and practice](category-map.html) |
