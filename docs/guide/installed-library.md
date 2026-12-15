[Back to README](../../README.md) · [Documentation index](../README.md)

# Standard library and runtime lookup

The `flang check` command looks for standard library modules imported by
name. The `flang emit` command also needs the runtime source files for
the target language. If modules cannot be found after installation,
check the location of the executable and the environment variables.

## Installation directory

The compiler uses `argv[0]` or searches `PATH` to locate the executable,
then resolves symbolic links. Below, `<root>` is the parent of the
directory containing that executable. For example, the root for
`/usr/local/bin/flang` is `/usr/local`.

## A module named without a path

`использует «Lists»` is resolved by the name on the module's first line. Places, in order:

1. the directory of the file that writes `использует`;
2. every directory above it, while the directory holds at least one `.flang` and stays
   inside the file's tree (`FLANG_MODULE_ROOT` sets another limit);
3. each directory in `FLANG_MODULE_DIR` (colon separated);
4. `<root>/flang/stdlib`, `<root>/flang/core`;
5. `<root>/share/flang/stdlib`, `<root>/share/flang/core`.

Two files with the same module name are both taken and the link step reports
`FLANG_IMPORT_AMBIGUOUS` with both paths. No match anywhere gives
`FLANG_IMPORT_NOT_FOUND … ни рядом с файлом, ни выше по каталогам, ни в библиотеке компилятора`.

## Runtime sources of an emit target

`flang emit --target <t>` takes the runtime of target `<t>` from the first of:

1. `--runtime <dir>`;
2. `$FLANG_RUNTIME_DIR`;
3. `<root>/flang/src/emit/<t>`;
4. `<root>/share/flang/<t>`.

`cpp` and `ts` look one level higher (`<root>/share/flang`), because they read files of
other targets as well. A copy that carries the `Сгенерировано flang` header is refused:
only the hand-written sources are runtimes.

## What each way of installing puts there

| Install | Binary | Library | Runtimes |
|---|---|---|---|
| clone, `make -C bootstrap` | `bootstrap/flang` | `flang/stdlib` (place 4) | `flang/src/emit/<t>` (place 3) |
| prebuilt tarball, `install.sh`, deb, rpm, AUR | `bin/flang` | `share/flang/stdlib` | `share/flang/<t>` |
| Homebrew (`flang-package`, `flang`) | `Cellar/…/bin/flang` | `Cellar/…/share/flang/stdlib` | `Cellar/…/share/flang/<t>` |
| asdf (prebuilt or C archive) | `installs/flang/<v>/bin/flang` | `…/share/flang/stdlib` | `…/share/flang/<t>` |
| `make install PREFIX=<p>` | `<p>/bin/flang` | `<p>/share/flang/stdlib` | `<p>/share/flang/<t>` |

The C source archive has a `runtime/` directory with source files for
supported targets and a `stdlib/` directory. The `make install` command
installs these under `<p>/share/flang`. When installing from a checkout,
the files come from `flang/src/emit/` and `flang/stdlib/`.

For an older installation without `share/flang`, point
`FLANG_MODULE_DIR` at `<checkout>/flang/stdlib` and use
`--runtime <checkout>/flang/src/emit/<target>` for the runtime.

## How it is checked

- `bootstrap/flang run-script install-parity:check` runs the same calls on every install
  listed in a settings file. Its path is the first argument; the default is
  `install-parity.txt`, and the tree has no such file. Three calls work on a file outside the
  tree that imports `«Lists»` (`check`, `run`, `emit --target c`). The first install must pass
  them, so an install without `share/flang/stdlib` is refused with a line carrying its name
  (`ОТКАЗ | <install> | …`) even when every install is broken the same way.
- `scripts/release/release-in-c.fscript` installs the C archive into a prefix and prints
  such a file into C and JavaScript from there.
- The Homebrew formulas check and print the same file in `brew test`.
