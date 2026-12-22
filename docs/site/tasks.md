# What can I build with flang?

Which discount can a cashier grant? Where should a short link redirect?
Which register should a driver update after an interrupt? In each case a function
can take data and make a decision that you can check in isolation. A database,
browser or device also needs a way to act on that decision.

## From a requirement to a running program

| Task | What you can run | What to check separately |
| --- | --- | --- |
| Specify discounts | A [User Story](user-stories.html) with a cashier role and examples | Whether rules agree under the same conditions |
| Calculate refunds | The [order workshop](learning.html) with a postcondition on the amount | Whether the contract covers cases such as partial refunds |
| Give rules their own syntax | A [domain-specific language](dsl.html) for discounts and order transitions | Malformed rules and incomplete transition tables |
| Call a function from an existing application | A [static C library, JavaScript module or Python module](embedding.html) | Type conversion and error handling at the [integration boundary](integration.html) |
| Serve HTTP requests | The [URL shortener](shortener.html) with request handling, counters and a log | Retries, failed writes and peak load |
| Recover data after a crash | A [write-ahead log](wal.html) and [PostgreSQL and SQLite examples](database.html) | File system durability and dropped connections |
| Process events concurrently | [Processes and supervision](processes.html) with message passing | Event ordering and state recovery after a restart |
| Choose an algorithm | [Search a list](algorithms.html) or [select packs for an order](genetic.html) | Sorted input for search and solution quality for a heuristic |
| Check a mathematical claim | The [category theory map](category-map.html) with links to definitions and theorems | The hypotheses and [assumptions](trust.html) behind a particular result |

In the [two-card example](playground.html#example=story-cards), a customer
requests 20% off. A regular card caps the discount at 10%, while a gold card
allows 20%. The rules are compatible because their conditions differ. Promising
both amounts to a regular cardholder for the same request would be inconsistent.
The repository includes an experimental [story set checker](https://github.com/digitable-lol/flang/blob/4dc93ca88a76ade227efc9db8bedc4e5d7f04994/docs/story-set-check.md).

## Browsers and WebAssembly

The [Hailstones app](browser-app.html) computes the next term of a Collatz
sequence in flang. The compiler emits JavaScript. The page passes events
to the program and updates the display. This approach works if you already
have a JavaScript interface.

The [WebAssembly example](https://github.com/digitable-lol/flang/blob/4dc93ca88a76ade227efc9db8bedc4e5d7f04994/docs/examples/web/wasm/README.md)
starts with generated C. A WebAssembly toolchain builds the module that the browser
loads. The example explores invalid input and deep recursion. Stack limits depend
on the build and runtime environment.

## Firmware and embedded software

In an eight-slot ring buffer, the index after 7 is 0.
The [index function](https://github.com/digitable-lol/flang/blob/4dc93ca88a76ade227efc9db8bedc4e5d7f04994/flang/proof/probes/c-without-libc/programs/index.flang)
takes a nonnegative index below 8. The compiler proves that its result is also
below 8. A queue handler can use the function while the caller decides when
to read data from the device.

Run the following [freestanding C](c-without-libc.html) commands from the
repository root. They require flang, a C compiler and `nm`.

```bash
flang emit flang/proof/probes/c-without-libc/programs/index.flang \
  --target c --freestanding --out ring
cc -std=c99 -O2 -ffreestanding -c ring/indeks_kolca.c -o ring/index.o
nm -u ring/index.o
```

The last command printed nothing in the tested x86-64 build. This object had
no unresolved symbols. Repeat that check with your board's compiler. Copying a
large structure can introduce a dependency on `memcpy` or `memset`.
The header `indeks_kolca.h` declares the functions and `flang_freestanding.h`
lists the error codes.

This mode supports booleans, unsigned words from `u8` to `u64`, bounded
integers, records and variants. If your program uses variable-length lists,
strings, recursion or processes, choose the regular runtime or isolate a
function that uses fixed fields.

## Device drivers and OS kernels

The [UART model](https://github.com/digitable-lol/flang/blob/4dc93ca88a76ade227efc9db8bedc4e5d7f04994/docs/examples/driver/README.md)
takes the port state and an event, then computes a new state and a list
of register writes. The [MSI model](msi-driver.html) reproduces the logic
of the NetBSD driver for the JH7110 PCIe interrupt controller. Both examples
run without a board.

```bash
flang test docs/examples/driver/uart.flang
flang test docs/examples/driver/msi/msi.flang
flang test docs/examples/driver/msi/msi-words.flang
```

Version 0.9.8 passed all 7 UART examples, 42 MSI examples and 9 bit operation
examples. Of the 98 postconditions in the full MSI model, the kernel proved
35 unconditionally. Another 60 depend on assumptions and 3 passed checks on
sample inputs. The regular C output kept 65 postcondition checks and six separate
checks that the recursion measure decreases. The 65 checks include two proved
properties without examples, which the
[generator retains](https://github.com/digitable-lol/flang/blob/4dc93ca88a76ade227efc9db8bedc4e5d7f04994/flang/self/bootstrap/compiler.flang#L513-L539).

The full models use lists, so `--freestanding` rejects them. You can isolate
[MSI bit operations](https://github.com/digitable-lol/flang/blob/4dc93ca88a76ade227efc9db8bedc4e5d7f04994/docs/examples/driver/msi/msi-words.flang)
in a module that operates on `u32` values. Platform code handles register
access, hardware interrupts and synchronization.

For kernel work, the [memory allocator model](allocator.html) shows how
allocation and release change the free ranges. CPU startup, page management
and context switching require platform implementations. Version 0.9.8
includes no complete NetBSD port.

The [host boundary](host-boundary.html) explains how to separate calculations
from external actions. The [optimization chapter](optimization.html)
compares the cost of two implementations of the same function.
