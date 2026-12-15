[Back to README](../../README.md) · [Documentation index](../README.md)

# Organizing a flang project

The [library catalogue example](../examples/library-api) supports book
search, loan decisions and late fees. You can test all three operations
with local data. In a deployed application the HTTP server would read
a request, load data from storage and call the flang functions. This
example implements the functions only.

## Choose an entry module

For each request, identify the input a function needs and the result
it should return. For example, «Заявка принята» (request accepted) takes
an ISBN and returns a Boolean. The `Library API` entry module exposes
this function alongside catalogue search and summary functions.

| File under `docs/examples/library-api/` | Module | Responsibility |
|---|---|---|
| [`lib/api.flang`](../examples/library-api/lib/api.flang) | Library API | Functions called by the application |
| [`lib/catalog.flang`](../examples/library-api/lib/catalog.flang) | Catalog | Filter and summarize books, build catalogue entries |
| [`lib/fine.flang`](../examples/library-api/lib/fine.flang) | Fine | Compute late fees |
| [`lib/isbn.flang`](../examples/library-api/lib/isbn.flang) | ISBN | Check the ISBN and compute a book key |
| [`lib/loan.flang`](../examples/library-api/lib/loan.flang) | Loan | Determine whether a loan is allowed |
| [`lib/query.flang`](../examples/library-api/lib/query.flang) | Query | Parse query parameters |
| [`stdlib/text.flang`](../examples/library-api/stdlib/text.flang) | Project text | Operate on lists of strings |

A change to the late fee schedule belongs in `Fine` and its examples.
A change to check digit validation belongs in `ISBN`. These rules can
change independently, which makes separate modules useful.

## Import dependencies

To import a neighbouring module, use the name on the first line of its
file. This project's entry module imports four others.

```flang fragment
модуль «Library API»
  использует «Catalog»
  использует «Query»
  использует «Fine»
  использует «Loan»
```

By default the importing module sees all public names. Use `exports`
(`экспортирует`) to limit a module's public interface. Use `only` (`только`)
to import specific names. The `Query` module imports three functions from
the project library.

```flang fragment
модуль «Query»
  использует «Project text» из "../stdlib/text.flang" только «Первая часть», «Хвост через», «Непустые»
```

The path is relative to `query.flang`. This project's `stdlib/` directory
contains functions independent of book catalogue types. The name
`Project text` distinguishes the local module from the language's
standard library modules.

The `only` list specifies the names available in the importing module.
If an imported function calls a helper, the compiler resolves it in the
original module. You can omit that helper from the list.

If the final program needs two functions with the same name from different
modules, the compiler reports `FLANG_DUPLICATE_NAME`. Rename one function
and update its callers. For `FLANG_IMPORT_AMBIGUOUS`, check the module names
themselves for collisions.

## Check the project

Run these commands from the repository root.

```sh
flang check docs/examples/library-api/lib/api.flang
flang test docs/examples/library-api/lib/api.flang
flang check docs/examples/library-api/lib/api.flang --proof
flang check docs/examples/library-api/lib/fine.flang --proof
```

The `test` command runs 70 examples including those from dependencies.
The scope of `check --proof` is narrower. The report shows zero postconditions
for `api.flang` because that file declares none of its own. In `Fine` the
compiler proves the postcondition «Штраф ограничен» (the fine is capped).
To check contracts in CI, run `check --proof` separately for every module
that declares them.

## Call a function

The `run` command checks postconditions in dependencies. Four of them have
only been tested in this project, so the call exits with code 3 without
`--trust`. To run this example without checking proofs, use the following
command.

```sh
flang run docs/examples/library-api/lib/api.flang --function '«Заявка принята»' --args '{"код":"978-5-17-118366-0"}' --trust
```

The function returns `true`. Change the final digit to 1 to get `false`.
This pair of inputs also makes a useful integration test.

## Generate code for the application

To call these functions from JavaScript, generate code from the entry
module. Run `flang test` as a separate step before code generation.

```sh
flang emit docs/examples/library-api/lib/api.flang --target js --out out
```

The `out` directory contains the generated module and files for running it.
For details on calling flang from other languages, see the
[integration guide](../site/embedding.md). For the organization of the
compiler itself, see the [repository layout](../repository-layout.md).
