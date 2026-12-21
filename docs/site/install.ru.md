# Установка

Для DEB и RPM скачайте пакет для своего процессора и запустите команду в каталоге загрузки.

| Система или способ | [flang {{выпуск.версия}}](https://github.com/digitable-lol/flang/releases/tag/v{{выпуск.версия}}) |
| --- | --- |
| [Homebrew](https://github.com/digitable-lol/homebrew-tap/blob/main/Formula/flang-package.rb) на macOS и Linux | `brew install digitable-lol/tap/flang-package` |
| [Скрипт](https://github.com/digitable-lol/flang/blob/main/install.sh) без sudo | `curl -fsSLo flang-install.sh https://raw.githubusercontent.com/digitable-lol/flang/main/install.sh && sh flang-install.sh` |
| Готовые сборки | Linux на x86_64 и aarch64, macOS на Apple Silicon и Intel. Скрипт проверяет [SHA256SUMS](https://github.com/digitable-lol/flang/releases/download/v{{выпуск.версия}}/SHA256SUMS) и устанавливает `~/.local/bin/flang`. |
| Версия и каталог | Для установки в другой каталог запустите скачанный скрипт с параметрами `FLANG_VERSION={{выпуск.версия}} PREFIX="$HOME/opt/flang" sh flang-install.sh`. |
| Windows | Установите [WSL](https://learn.microsoft.com/ru-ru/windows/wsl/install) командой `wsl --install` в PowerShell от имени администратора. Откройте Ubuntu и выполните команду для Linux. |
| Debian, Ubuntu | DEB для [amd64](https://github.com/digitable-lol/flang/releases/download/v{{выпуск.версия}}/flang-package_{{выпуск.версия}}_amd64.deb) или [arm64](https://github.com/digitable-lol/flang/releases/download/v{{выпуск.версия}}/flang-package_{{выпуск.версия}}_arm64.deb) · `sudo apt install ./flang-package_{{выпуск.версия}}_$(dpkg --print-architecture).deb` |
| Fedora | RPM для [x86_64](https://github.com/digitable-lol/flang/releases/download/v{{выпуск.версия}}/flang-package-{{выпуск.версия}}-1.x86_64.rpm) или [aarch64](https://github.com/digitable-lol/flang/releases/download/v{{выпуск.версия}}/flang-package-{{выпуск.версия}}-1.aarch64.rpm) · `sudo dnf install ./flang-package-{{выпуск.версия}}-1.$(uname -m).rpm` |
| [asdf](https://github.com/digitable-lol/asdf-flang) {#asdf} | Один раз подключите плагин командой `asdf plugin add flang https://github.com/digitable-lol/asdf-flang.git`. В каталоге проекта выполните `asdf install flang {{выпуск.версия}} && asdf set flang {{выпуск.версия}}`. Версия сохранится в `.tool-versions`. |
| [Исходники](https://github.com/digitable-lol/flang/tree/v{{выпуск.версия}}/bootstrap) с `git`, `cc` и `make` | `git clone --depth 1 --branch v{{выпуск.версия}} https://github.com/digitable-lol/flang.git && make -C flang/bootstrap install PREFIX="$HOME/.local"` |

В готовых сборках есть [команда flang](cli.html), [стандартная библиотека](stdlib.html),
[man flang](https://github.com/digitable-lol/flang/blob/main/packaging/flang.1) и [независимая проверка доказательств](how-proofs-work.html).
На macOS они также содержат библиотеку `lib/libcompiler_flang.a` и [заголовки C](https://github.com/digitable-lol/flang/tree/main/bootstrap) в `include/`.

## Проверка установки

Для установки в `~/.local` добавьте `export PATH="$HOME/.local/bin:$PATH"` в `~/.zshrc` или `~/.bashrc` и откройте новый терминал.

```bash
command -v flang
flang --version | head -n 1
```

```text title="Пример вывода в Linux"
/home/alex/.local/bin/flang
flang {{выпуск.версия}}
```

Если команда не найдена или запускает другую программу, [проверьте PATH](troubleshooting.html#установка-и-сборка).

## Из исходников

Команда `make install` создаёт в каталоге `PREFIX` следующие файлы и каталоги.

- `bin/flang` — исполняемый файл.
- `lib/libcompiler_flang.a` и `include/` нужны для вызовов из C.
- `share/flang/stdlib/` — [стандартная библиотека](stdlib.html).
- `share/flang/<язык>/` содержит код для сборки сгенерированных программ.

В установку из клона `man flang` и `libexec/flang/checker` не входят.

Если `make` нет, после `git clone` соберите только команду `flang`.

```bash
cd flang/bootstrap
cc -std=c99 -O2 -o flang flang_cli.c flang_repl.c \
  flang_runtime.c compiler_flang.c -lm -lpthread
./flang --version | head -n 1
```

## Удаление

- Скрипт показывает команду удаления в последней строке `to uninstall`.
- Homebrew — `brew uninstall flang-package`.
- asdf — `asdf uninstall flang {{выпуск.версия}}`.
- Debian и Ubuntu — `sudo apt remove flang-package`.
- Fedora — `sudo dnf remove flang-package`.
- Исходники — `make -C flang/bootstrap uninstall PREFIX="$HOME/.local"` с тем же `PREFIX`. Заголовки в `include/` останутся.
