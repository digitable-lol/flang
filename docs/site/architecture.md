# How flang is built

The flang compiler is written in flang. To build it on a machine that has no flang installation, the repository includes [C output from the compiler](https://github.com/digitable-lol/flang/tree/4dc93ca88a76ade227efc9db8bedc4e5d7f04994/bootstrap). A C99 compiler and `make` are enough to get started. The resulting executable can read its own source.

## What happens to a program

Suppose a function must return one. The clause `обеспечивает «ответ» результат равен 1` states that requirement. Here is what each command does with the program.

| Command | What it does | Implementation |
| --- | --- | --- |
| `flang check` | Parses the file, checks types and analyzes termination. | [Parser](https://github.com/digitable-lol/flang/blob/4dc93ca88a76ade227efc9db8bedc4e5d7f04994/flang/self/parser.flang), [types](https://github.com/digitable-lol/flang/blob/4dc93ca88a76ade227efc9db8bedc4e5d7f04994/flang/self/types.flang), [termination](https://github.com/digitable-lol/flang/blob/4dc93ca88a76ade227efc9db8bedc4e5d7f04994/flang/self/totality.flang) |
| `flang check --proof` | Reports whether flang [proved the requirement](proofs.html) for every valid input. | [Obligations](https://github.com/digitable-lol/flang/blob/4dc93ca88a76ade227efc9db8bedc4e5d7f04994/flang/self/obligations.flang), [proof records](https://github.com/digitable-lol/flang/blob/4dc93ca88a76ade227efc9db8bedc4e5d7f04994/flang/self/proof-record.flang) |
| `flang run` | Evaluates the function with the interpreter. | [Interpreter](https://github.com/digitable-lol/flang/blob/4dc93ca88a76ade227efc9db8bedc4e5d7f04994/flang/self/interpret.flang) |
| `flang emit --target c` | Generates C source, including the code that handles flang values. You can build a library and call it from an application. | [C generator](https://github.com/digitable-lol/flang/blob/4dc93ca88a76ade227efc9db8bedc4e5d7f04994/flang/self/emit-c.flang), [runtime](https://github.com/digitable-lol/flang/tree/4dc93ca88a76ade227efc9db8bedc4e5d7f04994/flang/src/emit/c) |

The generators are written in flang. Each target has its own runtime needs. For example, C needs a memory layout and lifetime management for list values. In JavaScript, the available file operations depend on whether the program runs in a [browser](https://github.com/digitable-lol/flang/blob/4dc93ca88a76ade227efc9db8bedc4e5d7f04994/flang/src/emit/js/flang_host_browser.js) or in [Node.js](https://github.com/digitable-lol/flang/blob/4dc93ca88a76ade227efc9db8bedc4e5d7f04994/flang/src/emit/js/flang_host_node.js).

## Who checks the proofs?

With `--proof --independent`, a [separate C program](https://github.com/digitable-lol/flang/blob/4dc93ca88a76ade227efc9db8bedc4e5d7f04994/flang/proof/checker/checker.c) replays the steps in the proof record. You can build this checker separately from the compiler. Replay checks a property of the source program. Extending that result to the generated C also requires showing that translation preserves the meaning of the function.

Developers use [Lean](https://github.com/digitable-lol/flang/tree/4dc93ca88a76ade227efc9db8bedc4e5d7f04994/flang/proof/lean) to formalize rules and prove properties of models. Running flang does not require Lean. The mathematics library has its own [type theory kernel](https://github.com/digitable-lol/flang/tree/4dc93ca88a76ade227efc9db8bedc4e5d7f04994/flang/tt/kernel) for checking expressions and proofs in `.ttsrc` files. The [274 category theory modules](https://github.com/digitable-lol/flang/tree/4dc93ca88a76ade227efc9db8bedc4e5d7f04994/flang/tt/library/category) use this format.

## Source files in 0.9.8

| Component | Files | Lines |
| --- | ---: | ---: |
| All `.flang` programs, including tests and examples | 2,421 | 427,258 |
| Of those, the [compiler](https://github.com/digitable-lol/flang/tree/4dc93ca88a76ade227efc9db8bedc4e5d7f04994/flang/self) | 71 | 158,355 |
| Of those, the [standard library](https://github.com/digitable-lol/flang/tree/4dc93ca88a76ade227efc9db8bedc4e5d7f04994/flang/stdlib) | 66 | 65,609 |
| Build and test scripts in `.fscript` | 352 | 186,168 |
| Type theory libraries and tests in `.ttsrc` | 521 | 64,325 |
| Models and proofs in `.lean` | 182 | 62,612 |
| Compiler output in `compiler_flang.c` and `compiler_flang.h` | 2 | 1,373,936 |

The [release counts](https://github.com/digitable-lol/flang/blob/4dc93ca88a76ade227efc9db8bedc4e5d7f04994/scripts/site/release-body.fscript#L232-L269) include comments and blank lines. The two C files contain a generated version of the same compiler. This accounts for most of the C code in the repository.

[Measure checking and execution time](performance.html)
