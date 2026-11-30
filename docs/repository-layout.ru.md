[К README](README.ru.md) · [Указатель документации](README.md) · [English](repository-layout.md)

# Как устроен репозиторий

У корня 6 каталогов. Всё, что есть язык, лежит под `flang/`; снаружи — то, что языком не
является: точка раскрутки, упаковка, примеры, замеры, документация и задачник. Проза живёт в
`docs/` и только там: контракты языка — `docs/flang/`, поддержка редакторов — `docs/editors/`,
работа дерева — `docs/tasks/`.
`sh scripts/guards/published-vs-tree.sh --карта` сверяет эту карту с деревом на каждый пуш.

<!-- КАРТА-НАЧАЛО: между этими метками каждая строка начинается с имени каталога корня;
     sh scripts/guards/published-vs-tree.sh --карта сличает состав с деревом. -->

```
bootstrap/      компилятор, напечатанный в C99, и его Makefile: «make -C bootstrap» собирает двоичный
flang/          язык: self/ (компилятор), core/, stdlib/, experimental/ (опытные модули), proof/, concurrency/, ct/, foreign/ (чтение C, Python и формул), translation/, sugar/, services/, messages/ (каталог сообщений), src/emit/ (рантаймы целей), scripts/, test/, bin/ (flangtutor) — только код; его контракты лежат в docs/flang/
docs/examples/  461 программа на flang в 38 наборах: leetcode, rosetta, crypto, db, io, wal, web, library-api и другие
docs/editors/   языковой сервер, подсветка для Vim и VS Code, заявка в github-linguist
packaging/      формула Homebrew, плагин asdf, страница flang.1, проверки установки
scripts/        проверки дерева, перепечатка точки раскрутки, релизный архив, журнал изменений
fspec/          бизнес-правила, записанные доказанными спецификациями, и проверка, что новое правило не отменяет старое
docs/           документация: исходники сайта, руководство, решения (adr/), отчёты замеров, база знаний и flang/ — контракты языка, вынесенные из кода
docs/flang/     контракты языка — по SPEC.md на слой, вынесенные из кода; рядом с кодом остался только указатель
docs/tasks/     открытая и закрытая работа дерева, по файлу на задачу
.github/        CI и выпуск
.ai/            что читает помощник, работающий в дереве: AGENTS.md и .claude/skills; в корне `AGENTS.md` и `.claude` оставлены символическими ссылками сюда, и по старым именам оба по-прежнему находятся
```

<!-- КАРТА-КОНЕЦ -->

Внутри `flang/`: [`flang/self/`](../flang/self) — компилятор, 69 файлов на flang —
<!-- СНЯТО 2026-11-17 файлов flang/self/*.flang = 69 (the libc-free C generator flang/self/c-without-libc.flang and its probe) -->
лексер, разбор, типы, завершаемость, ядро доказательств и по печати на каждую цель.
[`flang/stdlib/`](../flang/stdlib) — стандартная библиотека: **66 модулей, 2284 функций и 4266
примера**, которые прогоняются при каждой проверке:
<!-- СНЯТО 2026-11-16 файлов flang/stdlib/*.flang = 66 (the parsing module) -->
<!-- СНЯТО 2026-11-28 примеров-в flang/stdlib/*.flang = 4266 (print batch 17) -->
списки, строки, числа, множества, словари, JSON, UTF-8, даты, два драйвера баз данных
(`postgres`, `sqlite`), сеть (`http`, `tls`, `redis`), криптография, написанная на flang (`aes`,
`x25519`, `sha256`, `hmac`, `x509`, `rsa`, `ecdsa`), и движок регулярных выражений.
[`flang/experimental/`](../flang/experimental) — опытные модули: они **не входят в обещания
стандартной библиотеки** и могут менять имена функций без предупреждения. Отсюда модуль либо
переезжает в `flang/stdlib/`, когда имена устоялись, либо уходит из дерева. Сегодня там четыре вещи:
русская морфология для силлогизмов (`ru-morphology.flang`) с примером
(`ru-syllogism-demo.fscript`), проверка рассуждения на узком подконтрольном русском
(`argument-check.fscript`, образцы в `texts/`), проверка рассуждения в размеченном тексте
(`argue.fscript`, `argue-crosscheck.fscript`, `argue-article.fscript` и каталог `argue/`) и проверка набора пользовательских историй на
противоречия (`story-set.flang`, `story-set-check.fscript`).
[`flang/src/emit/`](../flang/src/emit) держит рантайм каждой цели;
[`flang/test/`](../flang/test) — проверки на flang, которые обходит двоичный.

Два набора примеров — полноразмерные проекты:
[`docs/examples/web/shortener`](examples/web/shortener/README.md), сокращатель ссылок, где между
байтами запроса и байтами ответа нет ничего, кроме flang, и
[`docs/examples/library-api`](examples/library-api/README.md), предметная половина библиотечной
службы; ещё 446 программ в остальных наборах — отдельные файлы, среди них набор LeetCode: 82
решения с 1012 примерами.
<!-- СНЯТО 2026-09-08 файлов docs/examples/leetcode/*.flang = 82 -->
<!-- СНЯТО 2026-11-28 примеров-в docs/examples/leetcode/*.flang = 1012 (print batch 17) -->

**Точка раскрутки.** В `bootstrap/` лежит компилятор, уже напечатанный в C99, — поэтому один
`make` даёт рабочий `flang`. Этот двоичный печатает исходники компилятора заново, и результат
сверяется с закоммиченным: `sh scripts/bootstrap-reprint.sh --check`. Входы последней печати записаны в
`scripts/seed-fingerprint`, по хешированной строке на файл — 83 строки во входной половине; вместе
со второй половиной, телом семени, в файле 102 строка.
<!-- СНЯТО 2026-11-24 строк scripts/seed-fingerprint = 102 (print batch 15) -->
Семя отстаёт от исходников: `bootstrap/flang io scripts/seed/what-lags-the-seed.fscript --plan Report --timeout 300000` перечисляет, какие файлы и
функции новее семени, а перепечатка (`sh scripts/bootstrap-reprint.sh`, часы на одном ядре) — единственный
путь, которым правки `flang/self/` доезжают до двоичного. **Правка исходника не попадает в
двоичный до этой перепечатки**.
[`docs/bootstrap-point.md`](bootstrap-point.md) · [круг раскрутки](guide/bootstrap-circle.ru.md).

Файлы корня россыпью: `README.md` (вход хранилища; его русская редакция —
[`docs/README.ru.md`](README.ru.md)),
`LICENSE` · `LICENSE-RU.md`, `CONTRIBUTING.md`, `AGENTS.md` (символическая ссылка на
`.ai/AGENTS.md`), [`docs/DESCRIPTION.md`](DESCRIPTION.md) (развёрнутое описание языка) и
[`docs/roadmap-in-brief.md`](roadmap-in-brief.md) (короткая страница для посетителя: что готово и
что осталось до 1.0) — оба доступны через символические ссылки в корне, `DESCRIPTION.md` и
`ROADMAP.md`, которые держат живыми адреса, на которые уже ссылаются из других хранилищ; рабочая
дорожная карта разработчиков — [`docs/ROADMAP.md`](ROADMAP.md);
`CHANGELOG.md` · `changelog.json` (печатаются из тегов и тем коммитов, руками не правятся);
`.flangrc` (файл настроек и единственное место, откуда берут версию, лицензию и два адреса —
[страница настроек](guide/settings.ru.md)); в нём же записаны короткие команды дерева, по
строке `script.<имя>` на каждую, их зовут `bootstrap/flang run-script <имя>`.
