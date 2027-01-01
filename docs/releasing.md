# Как выпустить версию

Подготовьте версию в отдельной ветке от `dev`. После проверки перенесите
тот же коммит в `main` и поставьте аннотированную метку `vX`.
Именно отправка метки запускает публикацию на GitHub.

В командах ниже замените `X` на номер версии без префикса `v`, например
`0.8.0`. Допустимы номера вида `X.Y.Z` и `X.Y.Z-rc.N`.

## Что нужно до начала

- Все изменения для выпуска включены в `dev`, проверки прошли.
- Рабочее дерево чистое. Команды выполняются из корня репозитория.
- Установлен GitHub CLI. Проверьте авторизацию командой `gh auth status`.
- Уберите `FLANG_PROOF_CACHE` из окружения командой `unset FLANG_PROOF_CACHE`.
  При выпуске доказательства проверяются заново. Действие
  `.github/actions/release-without-cache` завершает проверку с кодом 1,
  если переменная установлена.
- Для архива нужны GNU tar и GNU gzip. В macOS установите их командой
  `brew install gnu-tar gzip`.
- Для проверки компилятора в GitHub Actions нужен исполнитель с метками
  `self-hosted` и `big-memory`. В настройках репозитория должна быть
  задана переменная `BIG_MEMORY_RUNNER=yes`.

Homebrew и asdf используют отдельные репозитории `digitable-lol/homebrew-tap`
и `digitable-lol/asdf-flang`. Проверки `homebrew-formula:check` и
`asdf-plugin:check` сверяют их содержимое с основным репозиторием.
Инициализируйте подмодули и соберите компилятор.

```sh
git submodule update --init packaging/homebrew-tap packaging/asdf-plugin
make -C bootstrap
```

## 1. Версия и заметка

```sh
git fetch origin && git switch -c a/release-X origin/dev
bootstrap/flang run-script version X
sed -i 's/"выпуск.версия": "[^"]*"/"выпуск.версия": "X"/' docs/site/numbers.json
bootstrap/flang run-script seed:refresh
```

Команда `version` меняет номер в файлах проекта. Поле `выпуск.версия`
в `docs/site/numbers.json` обновляется отдельно. В примере используется
GNU sed. В macOS с системным `sed` после `-i` нужен пустой аргумент `''`.
Команда `seed:refresh` обновляет версию в `bootstrap/flang_repl.c`
и пересобирает компилятор. Проверьте, что `bootstrap/flang --version`
показывает `flang X`.

Добавьте заметку в начало объекта `выпуски` в `docs/release-notes.json`. Подготовьте
обе версии текста, `ru` и `en`, по [шаблону заметки](templates/release-notes.md).
Из этих данных собираются описание выпуска на GitHub и страница «Выпуски».
Просмотрите изменения перед коммитом.

```sh
git commit -am "chore(release): version X and its release notes"
```

## 2. Хеш архива и отпечаток компилятора

```sh
sh scripts/bootstrap-reprint.sh --otpechatok
bootstrap/flang run-script release:archive
bootstrap/flang run-script release:formula
rm -rf output/release-c
git commit -am "chore(release): sha256 of the X archive"
```

Запускайте `--otpechatok` сразу после шага 1 на чистом дереве. В этом
случае `scripts/seed-fingerprint` содержит хеш коммита с изменением версии.
При вызове `seed:refresh` дерево ещё содержит незакоммиченные правки,
поэтому записать хеш этого коммита невозможно.

`release:archive` создаёт `output/flang-X-c.tar.gz` тем же способом, что
и GitHub Actions. `release:formula` записывает SHA-256 полученного архива
в `packaging/homebrew/flang.rb`. Удалите рабочий каталог `output/release-c`
после сборки. Иначе при отправке ветки проверка коротких команд найдёт
там вторые экземпляры файлов с объявлениями.

Воспроизводимость архива зависит от инструментов и их параметров.

| Инструмент | Параметры | Назначение |
| --- | --- | --- |
| GNU tar | `--sort=name --format=ustar --owner=0 --group=0 --numeric-owner --mtime=@0` | Фиксируют порядок записей, формат, владельца, группу и время. |
| GNU tar | `--mode=u=rwX,go=rX,a-st` | Нормализует права доступа независимо от `umask` и унаследованных битов setgid и sticky. |
| GNU gzip | `-9n` | Задаёт уровень сжатия и исключает имя файла и метку времени. |

Если вместо GNU tar доступен только bsdtar или вместо GNU gzip выбран
Apple gzip, команда завершится с ошибкой. Строка `сжато: …` указывает
использованный архиватор.

Для выпуска 0.7.41 SHA-256 совпал на Linux с GNU tar 1.35 и GNU gzip 1.14,
на `ubuntu-latest` с GNU gzip 1.14 и на `macos-latest` с GNU tar и gzip 1.15
из Homebrew. Apple gzip 479 дал другой хеш для того же коммита.

## 3. Запрос слияния

```sh
git push origin a/release-X
gh pr create --base dev --title "chore(release): version X"
gh pr checks --watch
```

Задание «Install path» собирает архив и сравнивает его SHA-256 с хешем
в формуле. Слияние допускается после успешных проверок. Во время
подготовки выпуска возможны следующие предупреждения.

| Проверка | Условие | Результат |
| --- | --- | --- |
| `published-check` | Для `X` ещё нет метки | Предупреждение допустимо, если номер увеличен на один шаг и есть заметка о выпуске. |
| «Docs site» | В начале списка одна заметка без метки | Страница собирается без этой заметки. |
| «Install path» | В репозитории формул Homebrew пока предыдущая версия | Формула готовых пакетов обновляется после публикации. |

Включите ветку в `dev` с помощью fast-forward, чтобы сохранить хеши
коммитов.

```sh
git push origin a/release-X:dev
```

Если хеши коммитов изменились при слиянии, ссылка в
`scripts/seed-fingerprint` может перестать указывать на предка `dev`.
В таком случае выполните на вершине `dev`
`sh scripts/bootstrap-reprint.sh --perekommit`, проверьте изменение одной
строки и зафиксируйте его отдельным коммитом. Проверки должны пройти
для нового коммита.

## 4. Проверка перед меткой

Проверяйте именно тот коммит, на котором собираетесь поставить метку.

```sh
git fetch origin && git switch --detach origin/dev
gh run list --commit "$(git rev-parse HEAD)"
sh flang/test/обход-self.sh --trusted-result
bootstrap/flang run-script release:preflight X
```

Для каждого процесса CI, запущенного на этом коммите, нужен хотя бы один
успешный запуск. Проверка рассматривает последние 100 запусков для SHA,
исключая запуски по расписанию.

Для задания `self-examples-big-memory` действуют дополнительные условия.
Сценарий `flang/test/обход-self.sh --trusted-result` ищет успешный результат
в `binary.yml` для текущего SHA. Учитываются запуски `push` и
`workflow_dispatch` из `dev` или `main` в самом репозитории. Задание должно
завершиться успешно на исполнителе с метками `self-hosted` и `big-memory`.
Пропущенного задания или проверки только в PR недостаточно. Если подходящий
результат уже есть для `dev`, ждать повтора после переноса того же коммита
в `main` не нужно. Если результата нет, запустите `binary.yml` на `dev`
или `main` с нужным коммитом. Проверка входит и в `release:preflight`,
и в `release.yml` для метки. Подробнее см. описание `binary.yml`
в [списке заданий CI](ci-inventory.md).

`release:preflight` выполняет 15 проверок. Перед отправкой метки убедитесь,
что выполнены все условия.

- Номер версии допустим и совпадает в файлах проекта, в настройках и
  в выводе `bootstrap/flang --version`.
- Рабочее дерево чистое. Отпечаток компилятора указывает на коммит-предок.
- В `docs/release-notes.json` есть русская и английская версии заметки.
  В поле `замеры` записаны результаты [сравнения двух версий](benchmarks/README.md)
  на одной машине. Проверьте таблицу в `output/release-body.md`.
  Документация прошла проверку терминологии.
- Метки `vX` ещё нет. Коммит находится в истории `dev` и включает
  все изменения из `main`.
- Есть успешные результаты CI для этого коммита.
- Репозиторий формул Homebrew и плагин asdf обновлены до предыдущей версии.
  Проверка состояния опубликованных версий допускает подготовку новой.
- SHA-256 заново собранного архива совпадает с формулой.

При успехе команда возвращает код 0 и сообщение `выпуск X готов к метке`.
Иначе в отчёте указаны ошибки и способы их исправить. Проверка терминологии
и повторная сборка архива выполняются после остальных проверок. Ориентир
по времени — пять минут для первых проверок и ещё пятнадцать для последних
двух.

## 5. Метка

Убедитесь, что `dev` по-прежнему указывает на проверенный коммит.
Обновите `main` и проверьте хеш ещё раз. При расхождении вернитесь
к шагу 4. Следующий блок прерывается при первой ошибке.

```sh
(
  set -e
  git fetch origin
  test "$(git rev-parse HEAD)" = "$(git rev-parse origin/dev)"
  git push origin origin/dev:main
  git fetch origin
  test "$(git rev-parse HEAD)" = "$(git rev-parse origin/main)"
  git tag -a vX -m "flang X" origin/main
  git push origin vX
)
```

В списке запусков найдите отправленную метку `vX` и скопируйте
идентификатор соответствующего запуска в переменную `run_id`.

```sh
gh run list --workflow release.yml --commit "$(git rev-parse HEAD)"
gh run watch "$run_id" --exit-status
```

`release.yml` проверяет, входит ли коммит метки в историю `main` и
является ли `main` предком `dev`. До публикации архива сценарий
проверяет результат `self-examples-big-memory` для этого коммита,
номер версии и SHA-256 архива.

Дождитесь окончания всех заданий. Архив исходников появляется на GitHub
раньше готовых пакетов. Сценарий собирает пакеты для Linux (x86-64 и
AArch64) и macOS (Intel и Apple silicon), создаёт `deb` и `rpm`, публикует
`SHA256SUMS` и подписанные сведения о происхождении сборок. При наличии
секрета `HOMEBREW_TAP_TOKEN` он также обновляет формулу в
`digitable-lol/homebrew-tap`.

## 6. После выпуска

Обновите указатель подмодуля и сгенерированные страницы отдельным
запросом на слияние в `dev`.

```sh
git fetch origin --tags
git switch -c a/release-X-pages origin/dev
bootstrap/flang run-script release:tap X
bootstrap/flang run-script releases:page
bootstrap/flang run-script changelog:build
bootstrap/flang run-script changelog:page
git commit -am "chore(release): the tap and the pages follow X"
git push origin a/release-X-pages
gh pr create --base dev --title "chore(release): the tap and the pages follow X"
gh pr checks --watch
```

`release:tap` получает `SHA256SUMS` опубликованной версии и строит формулу
Homebrew. Если её содержимое изменилось, команда создаёт и отправляет
коммит в репозиторий формул. Если GitHub Actions уже опубликовал ту же
формулу, повторного коммита не будет. В обоих случаях сценарий добавляет
указатель подмодуля в индекс основного репозитория.

После слияния этого запроса обновите локальные ссылки и перенесите в
`main` проверенную версию `dev`.

```sh
git fetch origin
git push origin origin/dev:main
bootstrap/flang run-script release:check
```

`release:check` проверяет наличие выпуска и архива на GitHub, совпадение
SHA-256 с формулой и текущую версию в репозитории формул Homebrew.

## Проверить скачанный файл

Сопоставьте имя и хеш файла с `SHA256SUMS`. Происхождение архива можно
проверить через GitHub CLI.

```sh
gh attestation verify flang-package-X-linux-x86_64.tar.gz --repo digitable-lol/flang
```

Проверьте в результате репозиторий, файл `release.yml`, метку и коммит.
Для такой проверки при установке задайте `FLANG_VERIFY_PROVENANCE=1`.

## Если запуск выпуска завершился ошибкой

Сначала определите, создал ли GitHub выпуск. Восстановление зависит от
шага, который прервался.

- **Check release order.** Если коммит метки отсутствует в `main`,
  проверьте историю обеих веток. Только если выпуск ещё не опубликован
  и метка поставлена ошибочно, удалите её на сервере командой
  `git push origin :refs/tags/vX` и локально командой `git tag -d vX`.
  Исправьте порядок веток и вернитесь к шагу 4.
- **Require self examples on dev or main at this commit.** Найдите
  успешный запуск из шага 4 для SHA метки. При необходимости выполните
  `binary.yml` на доверенной ветке с этим SHA и повторите задание выпуска.
- **Check archive hash.** Сравните архив с формулой, проверьте версии
  GNU tar и GNU gzip. Если нужна правка формулы в репозитории, подготовьте
  новую версию с шага 1.
- **После Upload release archive.** Если выпуск уже создан, сохраните
  метку. Устраните причину сбоя и повторите только неудачные задания
  командой `gh run rerun --failed "$run_id"`.
