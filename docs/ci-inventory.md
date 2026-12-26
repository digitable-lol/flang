# Перечень проверок CI: файлы работ и их работы

В каталоге `.github/workflows/` 16 файлов и 95 заданий. Матрицы разворачивают
одно задание в несколько запусков. Чтобы посмотреть состояние запусков для
ветки или текущего коммита, выполните

```sh
gh run list --branch dev --limit 20
gh run list --commit "$(git rev-parse HEAD)"
```

Команда `bootstrap/flang run-script` без аргументов показывает именованные
команды из `.flangrc`.

## Когда запускается проверка

Рабочая ветка проходит `Binary` и `macOS build` при открытии и обновлении
запроса на слияние. Чтобы проверить ветку до открытия запроса, укажите её
имя в переменной `branch`.

```sh
gh workflow run binary.yml --ref "$branch"
gh workflow run build-macos.yml --ref "$branch"
```

После слияния GitHub проверяет коммит в `dev`. Только в доверенных ветках
`dev` и `main` выполняются задания на машине с большой памятью. Для выпуска
нужен успешный результат `self-examples-big-memory` на том же коммите.
Условия собраны в [руководстве по выпуску](releasing.md).

Таблицы описывают файлы в репозитории. Состояние сценариев в GitHub
можно посмотреть командой `gh workflow list --all`. При разборе задержки
запишите номер запуска в `run_id` и сравните время создания задания, время начала и время завершения.

```sh
gh run list --commit "$(git rev-parse HEAD)" --limit 100
gh api "repos/{owner}/{repo}/actions/runs/$run_id/jobs?per_page=100" \
  --jq '.jobs[] | [.name, .status, .created_at, .started_at, .completed_at] | @tsv'
```

## Как читать таблицы

- **работа** — ключ работы в файле; **имя в интерфейсе** — её `name`, под этим
  именем она видна в запросе на слияние.
- **где идёт** — значение `runs-on`. `self-hosted, big-memory` — свой раннер с
  большой памятью; он объявляется переменной репозитория `BIG_MEMORY_RUNNER=yes`.
- **срок** — `timeout-minutes`; прочерк значит, что срок не задан и действует
  предел GitHub.
- **условие** — `needs` и `if` работы дословно. Прочерк значит, что работа идёт
  при каждом запуске файла.

Расписания записаны в формате cron, время UTC.

## Что проверяется до CI

Три хука из `.githooks/` включаются командой `git config core.hooksPath .githooks`:

| хук | что запускает |
|---|---|
| `commit-msg` | `.githooks/commit-msg.fscript`, план «Commit message»: правила из [`commit-messages.md`](commit-messages.md) |
| `pre-commit` | `.githooks/no-growth.fscript` и `.githooks/lint-growth.fscript`, планы «Staged», по файлам в индексе |
| `pre-push` | `.githooks/pre-push.fscript`: 31 проверка |

## `binary.yml` — Binary

Сценарий запускается на запросах, при обновлении `main` или `dev`, по любой метке и вручную.
На ветках пропускаются изменения только в `docs/tasks/**` и `.ai/**`.
В сценарии 29 заданий.

Два задания собирают компилятор и статическую библиотеку для Linux.
Одна сборка использует флаги CI, другая — параметры Makefile. В пределах
одного запуска 18 заданий получают первую сборку и 6 вторую. Две проверки
на собственных машинах с большой памятью собирают компилятор у себя.
При выпуске и ручном запуске обе сборки на Linux выполняются с нуля.
При повторе только упавшего задания GitHub берёт архив из того же запуска.
Если через семь дней архив удалён, запустите весь сценарий заново.

При выпуске и ручном запуске шаг `Run stdlib examples` проверяет каждый файл
`.flang` в `flang/stdlib` отдельным процессом. Одновременно работают до двух
процессов. В журнале для каждого файла видны путь, общее число примеров,
число успешных и неуспешных проверок и число собственных примеров.
Общее число включает примеры импортированных модулей. Ошибка любого процесса
или пустой каталог прерывает сборку с ошибкой.

Проверка `corpus-examples` охватывает весь репозиторий. Она отдельно сравнивает
результаты с `flang/test/examples-ledger.txt`.

| работа | имя в интерфейсе | где идёт | срок, мин | условие |
|---|---|---|---:|---|
| `bootstrap-ci` | Linux bootstrap (CI) | ubuntu-latest | — | — |
| `bootstrap-default` | Linux bootstrap (Makefile) | ubuntu-latest | — | — |
| `sborka` | build | ubuntu-latest | — | — |
| `self-examples-big-memory` | self-examples-big-memory | self-hosted, big-memory | 90 | `vars.BIG_MEMORY_RUNNER == 'yes' && (github.event_name == 'push' \|\| github.event_name == 'workflow_dispatch') && (github.ref == 'refs/heads/dev' \|\| github.ref == 'refs/heads/main')` |
| `self-examples` | self-examples | ubuntu-latest | 120 | `startsWith(github.ref, 'refs/tags/') \|\| github.event_name == 'workflow_dispatch'` |
| `semya` | seed-fingerprint | ubuntu-latest | 30 | — |
| `povtorimost` | reprint-determinism | ubuntu-latest | 20 | — |
| `published` | published-check | ubuntu-latest | 5 | — |
| `rust-node` | rust-node | ubuntu-latest | 30 | — |
| `imena` | link-collisions | ubuntu-latest | 25 | — |
| `srashchivanie` | merge-splicing | self-hosted, big-memory | 30 | `vars.BIG_MEMORY_RUNNER == 'yes' && (github.event_name == 'push' \|\| github.event_name == 'workflow_dispatch') && (github.ref == 'refs/heads/dev' \|\| github.ref == 'refs/heads/main')` |
| `chekker` | proof-checker | ubuntu-latest | 15 | — |
| `second-checker` | second-checker | ubuntu-latest | 45 | — |
| `tables-guard` | tables-guard | ubuntu-latest | 15 | — |
| `jargon` | jargon | ubuntu-latest | 45 | — |
| `perevod` | translation-matcher | ubuntu-latest | 20 | — |
| `falsifier` | falsifier | ubuntu-latest | 30 | — |
| `storozha` | guards-selftest | ubuntu-latest | 45 | — |
| `storozha-2` | guards-selftest-2 | ubuntu-latest | 75 | — |
| `storozha-3` | guards-selftest-3 | ubuntu-latest | 45 | — |
| `guards-called-again` | guards-called-again | ubuntu-latest | 30 | — |
| `splicing-on-pull-request` | splicing-on-pull-request | ubuntu-latest | 60 | `github.event_name == 'pull_request'` |
| `guards-without-a-caller` | guards-without-a-caller | ubuntu-latest | 30 | — |
| `argue-article-probes` | argue-article-probes | ubuntu-latest | 45 | — |
| `argue-probes` | argue-probes | ubuntu-latest | 45 | — |
| `progony` | runs-not-executed | ubuntu-latest | 25 | — |
| `plan-rules-asked` | plan-rules-asked | ubuntu-latest | 25 | — |
| `korpus` | corpus-examples | ubuntu-latest | 180 | `github.event_name == 'workflow_dispatch' \|\| startsWith(github.ref, 'refs/tags/')` |
| `translation-validation` | translation-validation | ubuntu-latest | 90 | — |

У `proofterm.flang` проверяются и собственные примеры, и примеры из зависимостей.
Для этого файла нужно больше памяти, чем есть на стандартном раннере GitHub.
Его проверяет `self-examples-big-memory` на доверенных ветках `dev` и `main`.
Остальные строки ведомости сверяет `self-examples`. Перед выпуском
`release:preflight` и работа `release` требуют успешного результата
`self-examples-big-memory` для того же коммита. Если коммит уже проверен в `dev`,
выпуск использует этот результат и не ждёт повторной проверки в `main`.

## `build-macos.yml` — macOS build

GitHub запускает проверку на запросах, при обновлении `main` или `dev`,
по любой метке и вручную. Для правок в `docs/`, `.ai/` и текстах Markdown
в корне достаточно проверки списка изменённых путей на Linux.
У переименованного файла проверяются оба пути. Если список неполный или
недоступен, запускается сборка на Mac.

При переносе коммита из `dev` в `main` проверяется успешное выполнение
шага `Check binary CLI` после отправки именно этого коммита в `dev`.
Успешного запуска с пропущенным заданием для этого недостаточно.
На метках и при ручном запуске компилятор собирается на Mac каждый раз.
Сборки выпуска для Apple Silicon и Intel выполняются отдельно в `release.yml`.

| работа | имя в интерфейсе | где идёт | срок, мин | условие |
|---|---|---|---:|---|
| `plan` | Select macOS checks | ubuntu-latest | 5 | — |
| `bootstrap` | build-macos | macos-latest | — | По результату `plan` |

## `ci.yml` — CI

Запускается: пуш (ветки `main`, `dev`; метки `v*`); запрос на слияние; ручной запуск. Работ: 34.

| работа | имя в интерфейсе | где идёт | срок, мин | условие |
|---|---|---|---:|---|
| `semya` | seed-words | ubuntu-latest | — | — |
| `proza` | prose-numbers | ubuntu-latest | — | — |
| `kirillica` | cyrillic-file-names | ubuntu-latest | — | — |
| `translit` | translit-file-names | ubuntu-latest | — | — |
| `temporal` | temporal-properties | ubuntu-latest | — | — |
| `vremyanki` | stray-temporaries | ubuntu-latest | — | — |
| `nastroyki` | flangrc-places | ubuntu-latest | — | — |
| `zadachnik` | task-tracker | ubuntu-latest | — | — |
| `postoyannye` | c99-limits | ubuntu-latest | — | — |
| `stolknoveniya` | id-collisions | ubuntu-latest | — | `github.ref_type == 'tag' \|\| github.event_name == 'workflow_dispatch'` |
| `zhargon` | jargon | ubuntu-latest | — | — |
| `skills` | skills-follow-the-page | ubuntu-latest | — | — |
| `test` | test | ubuntu-latest | 90 | `github.ref_type == 'tag' \|\| github.event_name == 'workflow_dispatch'` |
| `licensing` | licensing | ubuntu-latest | — | — |
| `links` | links | ubuntu-latest | — | — |
| `pechat` | emit-guard | ubuntu-latest | — | — |
| `stdlib-check` | stdlib-check | ubuntu-latest | 120 | — |
| `korpus` | corpus-runner | ubuntu-latest | — | — |
| `progon` | pretest-check | ubuntu-latest | — | — |
| `granica` | input-bounds | ubuntu-latest | — | — |
| `oblast` | c-region | ubuntu-latest | — | — |
| `pravila-spisok` | rules-list | ubuntu-latest | — | — |
| `lean-rules-guard` | lean-rules-guard | ubuntu-latest | — | — |
| `pravila` | rules-check | ubuntu-latest | — | `github.ref_type == 'tag' \|\| github.event_name == 'workflow_dispatch'` |
| `klyuchi` | cli-keys | ubuntu-latest | — | — |
| `stale-pages` | stale-pages | ubuntu-latest | — | `github.ref_type == 'tag' \|\| github.event_name == 'workflow_dispatch'` |
| `neznanye-storozha` | uncalled-guards | ubuntu-latest | — | — |
| `target-link` | link-across-targets | ubuntu-latest | 20 | — |
| `seed-verdicts` | seed-verdicts | ubuntu-latest | — | — |
| `behavior-review` | behavior-review | ubuntu-latest | — | — |
| `python-in` | python-enters-flang | ubuntu-latest | — | — |
| `uncalled` | checks-nobody-calls | ubuntu-latest | — | — |
| `registry-resolution` | registry-resolution | ubuntu-latest | — | — |
| `link-import` | link-import | ubuntu-latest | — | — |

## `commit-messages.yml` — Commit messages

Запускается: запрос на слияние. Работ: 1.

| работа | имя в интерфейсе | где идёт | срок, мин | условие |
|---|---|---|---:|---|
| `lint` | commit-messages | ubuntu-latest | 45 | — |

## `install-path.yml` — Install path

Установка проверяется по меткам `v*`, вручную и ежедневно в 04:17 UTC.
В запросах на слияние проверка запускается при изменении одного из 12 путей
в `pull_request.paths`. Следующий запуск для того же запроса отменяет предыдущий.

| работа | имя в интерфейсе | где идёт | срок, мин | условие |
|---|---|---|---:|---|
| `put` | install-path (<ос>) | по матрице | — | — |
| `brew` | homebrew | macos-latest | — | — |

## `lean-crosscheck.yml` — Lean crosscheck

Запускается: расписание `17 4 * * *` (UTC); ручной запуск. Работ: 1.

| работа | имя в интерфейсе | где идёт | срок, мин | условие |
|---|---|---|---:|---|
| `lean` | lean-crosscheck | ubuntu-latest | 90 | — |

## `lean-model-blocks.yml` — Lean model blocks

Запускается: пуш (ветки `dev`; только при правке 7 названных путей); запрос на слияние (в `dev`; только при правке 7 названных путей); расписание `47 4 * * *` (UTC); ручной запуск. Работ: 1.

| работа | имя в интерфейсе | где идёт | срок, мин | условие |
|---|---|---|---:|---|
| `blocks` | lean-model-blocks | ubuntu-latest | 60 | — |

## `pages.yml` — Docs site

Каждый запрос на слияние проверяет сайт и песочницу. При изменении входных
файлов в `dev` проверяется песочница. При таких же изменениях в `main` и при
ручном запуске сценарий собирает и публикует сайт вместе с песочницей.

| работа | имя в интерфейсе | где идёт | срок, мин | условие |
|---|---|---|---:|---|
| `sobrat` | build | ubuntu-latest | — | `github.event_name != 'push' \|\| github.ref == 'refs/heads/main'` |
| `playground` | playground | ubuntu-latest | — | — |
| `pack` | pack | ubuntu-latest | — | после `sobrat`, `playground`; `github.event_name != 'pull_request' && (github.event_name != 'push' \|\| github.ref == 'refs/heads/main')` |
| `opublikovat` | deploy | ubuntu-latest | — | после `pack`; `github.event_name != 'pull_request' && (github.event_name != 'push' \|\| github.ref == 'refs/heads/main')` |

## `provability.yml` — Provability

Запускается: расписание `23 5 * * *` (UTC); ручной запуск. Работ: 1.

| работа | имя в интерфейсе | где идёт | срок, мин | условие |
|---|---|---|---:|---|
| `verdikt` | provability | ubuntu-latest | 45 | — |

## `release.yml` — Release

Запускается: пуш (метки `v*`); ручной запуск. Работ: 4.

| работа | имя в интерфейсе | где идёт | срок, мин | условие |
|---|---|---|---:|---|
| `release` | release | ubuntu-latest | — | — |
| `prebuilt` | prebuilt (<ос>-<архитектура>) | по матрице | — | после `release`; `${{ !cancelled() && needs.release.outputs.archive != '' }}` |
| `packages` | packages | ubuntu-24.04 | — | после `release`, `prebuilt`; `${{ !cancelled() && needs.prebuilt.result == 'success' }}` |
| `install-parity` | install-parity (<ос>) | по матрице | — | после `packages`; `${{ !cancelled() && needs.packages.result == 'success' }}` |

## `reprint.yml` — Reprint

Запускается: пуш (ветки `dev`; только при правке 6 названных путей); расписание `0 2 * * 0` (UTC); ручной запуск. Работ: 8.

| работа | имя в интерфейсе | где идёт | срок, мин | условие |
|---|---|---|---:|---|
| `freshness` | freshness | ubuntu-latest | — | — |
| `c99-limits` | c99-limits | ubuntu-latest | — | — |
| `id-collisions` | id-collisions | ubuntu-latest | — | — |
| `wide-determinism` | reprint-determinism-wide | ubuntu-latest | 30 | — |
| `big-memory-runner` | big-memory-runner | ubuntu-latest | — | — |
| `runner-watch` | runner-watch | ubuntu-latest | 75 | после `big-memory-runner` |
| `reprint-check` | reprint-check | self-hosted, big-memory | 1020 | после `c99-limits`, `id-collisions`, `big-memory-runner`; `(github.event_name == 'schedule' \|\| (github.event_name == 'workflow_dispatch' && !inputs.two_prints_only)) && (github.ref == 'refs/heads/dev' \|\| github.ref == 'refs/heads/main')` |
| `two-prints` | reprint-reproducibility | self-hosted, big-memory | 2100 | после `c99-limits`, `big-memory-runner`; `(github.event_name == 'push' \|\| github.event_name == 'schedule' \|\| github.event_name == 'workflow_dispatch') && (github.ref == 'refs/heads/dev' \|\| github.ref == 'refs/heads/main')` |

## `slow-guards.yml` — Slow guards

Запускается: запрос на слияние (в `dev`; только при правке `.github/workflows/slow-guards.yml`); расписание `23 3 * * 2` (UTC); ручной запуск. Работ: 1.

| работа | имя в интерфейсе | где идёт | срок, мин | условие |
|---|---|---|---:|---|
| `guard` | <проверка> | ubuntu-latest | 90 | — |

## `stdlib-proof.yml` — Stdlib proof

Запускается: расписание `41 6 * * 6` (UTC); ручной запуск. Работ: 1.

| работа | имя в интерфейсе | где идёт | срок, мин | условие |
|---|---|---|---:|---|
| `vedomost` | stdlib-proof | ubuntu-latest | 350 | — |

## `target-canons.yml` — Target canons

Запускается: расписание `0 5 * * 1` (UTC); ручной запуск. Работ: 1.

| работа | имя в интерфейсе | где идёт | срок, мин | условие |
|---|---|---|---:|---|
| `canons` | printed-code-follows-target-canons | ubuntu-26.04 | 120 | — |

Для каждой цели запускается до двух процессов `flang emit` одновременно.
Генерация лексера для Python на версии 0.9.8 заняла около 20 ГиБ оперативной памяти.
Задание добавляет 12 ГиБ подкачки на временной машине GitHub и записывает
версии инструментов и пиковый расход памяти в журнал.
Пороги хранятся в [target-canons.tsv](../scripts/targets/target-canons.tsv).

## `target-twins.yml` — Target twins

Запускается: расписание `0 4 * * 1` (UTC); ручной запуск. Работ: 4.

| работа | имя в интерфейсе | где идёт | срок, мин | условие |
|---|---|---|---:|---|
| `planirovshchik` | scheduler-across-targets | ubuntu-latest | 30 | — |
| `nadzor` | supervisor-across-targets | ubuntu-latest | 60 | — |
| `uzel` | node-across-targets | ubuntu-latest | 45 | — |
| `pechat-svyazi` | conc-link-emit | ubuntu-latest | 15 | — |

## `typing-holes-fuzz.yml` — Typing holes search

Запускается: расписание `41 3 * * *`, `41 4 * * 0` (UTC); запрос на слияние (только при правке `scripts/fuzz/**`, `.github/workflows/typing-holes-fuzz.yml`, `flang/proof/tables/typing-holes.tsv`); ручной запуск. Работ: 1.

| работа | имя в интерфейсе | где идёт | срок, мин | условие |
|---|---|---|---:|---|
| `fuzz` | typing-holes-fuzz | ubuntu-latest | 90 | — |

## Матрицы

- В `slow-guards.yml` работа `guard` запускает `closed-length`, `proof-record`,
  `target-drift`, `tasks`, `docs`, `claims` и `proven`.
- `install-path.yml`, работа `put` — `ubuntu-latest` и `macos-latest`.
- `release.yml`, работа `prebuilt` — четыре сборки: linux x86_64
  (`ubuntu-24.04`), linux aarch64 (`ubuntu-24.04-arm`), macos arm64 (`macos-15`),
  macos x86_64 (`macos-15-intel`).
- `release.yml`, работа `install-parity` — linux x86_64 и macos arm64.
