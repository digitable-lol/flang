# Installing

For DEB and RPM, download the package for your processor and run the command in the download directory.

| Platform or method | [flang {{выпуск.версия}}](https://github.com/digitable-lol/flang/releases/tag/v{{выпуск.версия}}) |
| --- | --- |
| [Homebrew](https://github.com/digitable-lol/homebrew-tap/blob/main/Formula/flang-package.rb) on macOS and Linux | `brew install digitable-lol/tap/flang-package` |
| [Script](https://github.com/digitable-lol/flang/blob/main/install.sh) without sudo | `curl -fsSLo flang-install.sh https://raw.githubusercontent.com/digitable-lol/flang/main/install.sh && sh flang-install.sh` |
| Prebuilt packages | Linux on x86_64 and aarch64, macOS on Apple Silicon and Intel. The script checks [SHA256SUMS](https://github.com/digitable-lol/flang/releases/download/v{{выпуск.версия}}/SHA256SUMS) and installs `~/.local/bin/flang`. |
| Version and directory | To install in a different directory, run the downloaded script with these settings. `FLANG_VERSION={{выпуск.версия}} PREFIX="$HOME/opt/flang" sh flang-install.sh` |
| Windows | Run `wsl --install` in PowerShell as an administrator to install [WSL](https://learn.microsoft.com/en-us/windows/wsl/install). Open Ubuntu and use a Linux command above. |
| Debian, Ubuntu | DEB for [amd64](https://github.com/digitable-lol/flang/releases/download/v{{выпуск.версия}}/flang-package_{{выпуск.версия}}_amd64.deb) or [arm64](https://github.com/digitable-lol/flang/releases/download/v{{выпуск.версия}}/flang-package_{{выпуск.версия}}_arm64.deb) · `sudo apt install ./flang-package_{{выпуск.версия}}_$(dpkg --print-architecture).deb` |
| Fedora | RPM for [x86_64](https://github.com/digitable-lol/flang/releases/download/v{{выпуск.версия}}/flang-package-{{выпуск.версия}}-1.x86_64.rpm) or [aarch64](https://github.com/digitable-lol/flang/releases/download/v{{выпуск.версия}}/flang-package-{{выпуск.версия}}-1.aarch64.rpm) · `sudo dnf install ./flang-package-{{выпуск.версия}}-1.$(uname -m).rpm` |
| [asdf](https://github.com/digitable-lol/asdf-flang) {#asdf} | Add the plugin once with `asdf plugin add flang https://github.com/digitable-lol/asdf-flang.git`. In your project directory, run `asdf install flang {{выпуск.версия}} && asdf set flang {{выпуск.версия}}` to save the version in `.tool-versions`. |
| [Source](https://github.com/digitable-lol/flang/tree/v{{выпуск.версия}}/bootstrap) with `git`, `cc` and `make` | `git clone --depth 1 --branch v{{выпуск.версия}} https://github.com/digitable-lol/flang.git && make -C flang/bootstrap install PREFIX="$HOME/.local"` |

Prebuilt packages include the [flang command](cli.html), the [standard library](stdlib.html),
[man flang](https://github.com/digitable-lol/flang/blob/main/packaging/flang.1) and the [independent proof checker](how-proofs-work.html).
On macOS they also include `lib/libcompiler_flang.a` and the [C headers](https://github.com/digitable-lol/flang/tree/main/bootstrap) in `include/`.

## Checking the install

If you installed into `~/.local`, add `export PATH="$HOME/.local/bin:$PATH"` to `~/.zshrc` or `~/.bashrc` and open a new terminal.

```bash
command -v flang
flang --version | head -n 1
```

```text title="Example output on Linux"
/home/alex/.local/bin/flang
flang {{выпуск.версия}}
```

If the command is missing or starts another program, [check your PATH](troubleshooting.html#installing-and-building).

## From source

When you run `make install`, the following paths are relative to `PREFIX`.

- `bin/flang` is the executable.
- `lib/libcompiler_flang.a` and `include/` let you call flang from C.
- `share/flang/stdlib/` contains the [standard library](stdlib.html).
- `share/flang/<language>/` contains the support code for each target.

Installing from a clone omits `man flang` and `libexec/flang/checker`.

If `make` is unavailable, you can build the executable alone after `git clone`.

```bash
cd flang/bootstrap
cc -std=c99 -O2 -o flang flang_cli.c flang_repl.c \
  flang_runtime.c compiler_flang.c -lm -lpthread
./flang --version | head -n 1
```

## Uninstalling

- The script prints the removal command on the final line, marked `to uninstall`.
- Homebrew — `brew uninstall flang-package`.
- asdf — `asdf uninstall flang {{выпуск.версия}}`.
- Debian and Ubuntu — `sudo apt remove flang-package`.
- Fedora — `sudo dnf remove flang-package`.
- Source — `make -C flang/bootstrap uninstall PREFIX="$HOME/.local"` with the original `PREFIX`. The headers in `include/` remain.
