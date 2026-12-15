[Back to README](../../README.md) · [Documentation index](../README.md)

# Working on the flang compiler

The compiler is written in flang. The `bootstrap/` directory contains
generated C99 source for the compiler. To build it from a checkout,
you need `sh`, `make` and a C compiler.

## Build a local compiler

Run these commands from the repository root. The first command retrieves
the submodules used by the packaging and release checks.

```sh
git submodule update --init
make -C bootstrap
bootstrap/flang --version
```

Using the path `bootstrap/flang` selects your local build even when another
version is on `PATH`. To check proofs independently, also run
`make -C flang/proof/checker`.

## Test the build on a sample program

```sh
file=docs/examples/leetcode/035-search-insert-position.flang
bootstrap/flang check "$file"
bootstrap/flang test "$file"
bootstrap/flang run "$file" --function "Место вставки" --args '{"элементы":[1,3,5,6],"цель":5}'
```

The program finds the insertion position for a value in a sorted list.
All five examples should pass. The last command returns `2`, the zero-based
index of 5. For a proof report, run `bootstrap/flang check "$file" --proof`.

## After changing the compiler

Running `make` alone does not incorporate changes to `flang/self/`.
Regenerate the C sources first. Read the
[rebuild procedure](../reprint-runs-start-from-a-clean-tree.md) and
[time and memory requirements](../reprint-cost.md) before starting.
A full regeneration and verification can take several hours.

```sh
sh scripts/bootstrap-reprint.sh --bystro
sh scripts/bootstrap-reprint.sh
make -C bootstrap
sh scripts/bootstrap-reprint.sh --check
```

The `--bystro` option compares the inputs and identifies changes.
Running the script without options updates `bootstrap/`. After the build,
`--check` regenerates the sources and checks that the files are identical.
Include the source changes and the corresponding generated output in the
same revision. See [bootstrapping](bootstrap-circle.md) for details.

## Other checks

```sh
bootstrap/flang run-script
bootstrap/flang run-script docs:changed
bootstrap/flang run-script site:check
bootstrap/flang run-script stdlib:changed
```

With no script name, `run-script` lists the project's commands.
`docs:changed` checks the inserted examples and output in modified pages.
Building and checking the site requires Node.js.
`stdlib:changed` checks affected standard library modules and their dependants.

See the [repository layout](../repository-layout.md)
and [commit message conventions](../commit-messages.md).
