# Документация flang

[Документация на русском](https://digitable-lol.github.io/flang/) ·
[English documentation](https://digitable-lol.github.io/flang/en/)

| Задача | Русский | English |
| --- | --- | --- |
| Установить компилятор | [Установка](site/install.ru.md) | [Installation](site/install.md) |
| Проверить и запустить программу | [Первая программа](site/getting-started.ru.md) | [Your first program](site/getting-started.md) |
| Изучить синтаксис | [Справочник](site/language.ru.md) | [Language reference](site/language.md) |
| Найти команду или код ошибки | [Команды](site/cli.ru.md) · [Диагностика](site/diagnostics.ru.md) | [Commands](site/cli.md) · [Diagnostics](site/diagnostics.md) |
| Подключить библиотеку | [Стандартная библиотека](site/stdlib.ru.md) · [Модули](site/packages.ru.md) | [Standard library](site/stdlib.md) · [Modules](site/packages.md) |
| Разобрать доказательство | [Отчёт](site/how-proofs-work.ru.md) · [Независимая проверка](site/trust.ru.md) | [Proof report](site/how-proofs-work.md) · [Independent replay](site/trust.md) |
| Работать с категориями | [Категории и функторы](site/categories.ru.md) | [Categories and functors](site/categories.md) |

Ссылки внутри исходных страниц сайта с окончанием `.html` работают
в опубликованной документации. Ссылки ниже ведут к файлам репозитория.
В именах файлов русской версии перед расширением Markdown стоит суффикс `.ru`.

## Язык

| Файл | О чём |
|---|---|
| [`DESCRIPTION.md`](DESCRIPTION.md) | описание языка целиком: каждая конструкция с примером, команды, файл настроек, ограничения |
| [`site/language.ru.md`](site/language.ru.md) | справочник конструкций: как пишется каждая |
| [`glossary.md`](glossary.md) | все слова языка на четырёх языках записи; генерируется из таблицы лексера |
| [`surfaces.md`](surfaces.md) | четыре языка записи: русский, английский, эсперанто, китайский |
| [`number-kinds.md`](number-kinds.md) | виды чисел и законы арифметики, которые ядро доказывает о каждом |
| [`four-coverages.md`](four-coverages.md) | четыре покрытия доказанности и что каждое значит |
| [`trust-gaps.md`](trust-gaps.md) · [ru](trust-gaps.ru.md) | чему доверяет flang: четыре места между исходником и работающей программой, где проверки нет, и этапы, которые их закрывают |
| [`reference-semantics.md`](reference-semantics.md) · [ru](reference-semantics.ru.md) | эталонная семантика на Lean: числа двойной точности, ядро языка, теоремы о вычислении |
| [`translation-validation.md`](translation-validation.md) · [ru](translation-validation.ru.md) | проверка сгенерированного C по эталону, функция за функцией |
| [`python-to-flang.md`](python-to-flang.md) · [ru](python-to-flang.ru.md) | переводчик Python во flang: что входит в подмножество, что отвергается, как проверяется |
| [`ru-grammar.md`](ru-grammar.md) | русская морфология для силлогизмов: опытный модуль |
| [`argument-check.md`](argument-check.md) | проверка рассуждений в тексте по предложениям: что формализовано и что следует |
| [`story-set-check.md`](story-set-check.md) | проверка каталога пользовательских историй: противоречия, пропуски и повторы |
| [`flang/`](flang) | контракты слоёв: `SPEC.md` языка, ядра доказательств, процессов, ядра вычислителя; [доводы против аксиом в ядре](flang/proof/axioms.md) |
| [`flang/rationale.md`](flang/rationale.md) | почему так устроено: замеры и отвергнутые пути за решениями, у которых нет своего ADR |
| [`ct/`](ct/README.md) | категорные объявления и [теоремы о равенстве стрелок](ct/theorems.md) |
| [Теория типов](flang/type-theory.ru.md) | [язык записи](flang/type-theory-surface.ru.md), [библиотека](../flang/tt/library), [формат доказательства](flang/type-theory-record.ru.md) |
| [`specifications/`](specifications/README.md) | язык доказательств и слой отказов |
| [`fspec/`](fspec/clarifications.md) | уточнения к спецификациям пакетов `fspec/` |

## Учиться

| Каталог | О чём |
|---|---|
| [`site/`](site) | страницы сайта документации и код его сборки (`bootstrap/flang run-script site:build`) |
| [`guide/`](guide) | руководства: тотальность, ограничения, настройки, имена, раскладка проекта, круг раскрутки, MCP, цель TypeScript, перевод кода на C в flang, цена функции до запуска, формулы с кванторами и LaTeX, где установленный flang находит библиотеку и рантаймы, текст по Юникоду, утверждения и силлогизмы в оболочке, сахар: цикл, заголовок в одну строку, класс и интерфейс |
| [`tutor/`](tutor/README.md) | уроки `flangtutor` |
| [`examples/`](examples/README.md) | программы-примеры: от одной функции до службы на процессах |
| [`editors/`](editors) | подсветка и языковой сервер для Vim и VS Code |

## Планы и решения

| Файл | О чём |
|---|---|
| [`ROADMAP.md`](ROADMAP.md) | дорожная карта: что есть, чего нет, куда язык идёт |
| [`roadmap-in-brief.md`](roadmap-in-brief.md) | короткая страница для посетителя: что готово и что осталось до 1.0 |
| [`road-to-1-0.md`](road-to-1-0.md) | условия выпуска 1.0 и что осталось по каждому |
| [`adr/`](adr) | принятые решения: задача, решение, что оно ломает |
| [`tasks/`](tasks/README.md) | открытые задачи, одна задача — один файл |
| [`templates/`](templates) | шаблоны задачи и заметки к выпуску |
| [`release-notes.json`](release-notes.json) | заметки к выпускам; из них генерируются текст релиза и страница выпусков |

## Тем, кто развивает язык

| Файл | О чём |
|---|---|
| [`repository-layout.md`](repository-layout.md) · [ru](repository-layout.ru.md) | раскладка репозитория |
| [`bootstrap-point.md`](bootstrap-point.md) | каталог `bootstrap/`: компилятор, сгенерированный на C99 |
| [`commit-messages.md`](commit-messages.md) | правило сообщений коммитов |
| [`releasing.md`](releasing.md) | как выпустить версию: шаги по порядку, с командами |
| [`zero-bug-policy.md`](zero-bug-policy.md) | что делается с дефектом |
| [`prose-numbers.md`](prose-numbers.md) | числа в прозе и их приметы |
| [`playground-internals.md`](playground-internals.md) | песочница сайта: настройка, формат ссылки, проверки и расширение |
| [`page-examples.md`](page-examples.md) | проверка примеров на страницах: какой блок обязан собраться, какой — отказать |
| [`reprint-cost.md`](reprint-cost.md), [`reprint-runs-start-from-a-clean-tree.md`](reprint-runs-start-from-a-clean-tree.md) | генерация компилятора: ресурсы и порядок запуска |
| [`scheduler-benchmark.md`](scheduler-benchmark.md) | сколько процессов держит планировщик |
| [`services-in-production.md`](services-in-production.md) | службы на flang в работе: где живут, как обновляются, что в них ломалось |
| [`registry-list-format.md`](registry-list-format.md) | формат файла `registry.list`, который раздаёт служба реестра |
| [`benchmarks/`](benchmarks/README.md) | измерение времени доказательства и влияния кеша |

## Записи, которые читают проверки

| Файл | Кто читает |
|---|---|
| [`tree-inventory.md`](tree-inventory.md) | опись дерева по языкам — `bootstrap/flang run-script inventory:check` |
| [`ci-inventory.md`](ci-inventory.md) | опись работ CI по файлам `.github/workflows/`; итог запусков в ней не записан. Проверка кодов `flang/scripts/code-guard.fscript` ищет в ней имена кодов отказа |
| [`javascript-inventory.md`](javascript-inventory.md) | опись JavaScript в дереве |
| [`jargon.json`](jargon.json) | внутренние слова и тексты для читателя — `bootstrap/flang run-script jargon:check`; как писать страницу для посетителя — [`guide/writing-documentation.ru.md`](guide/writing-documentation.ru.md) |
| [`reprint-ledger.tsv`](reprint-ledger.tsv) | журнал генерации компилятора — `scripts/seed/reprint-freshness.fscript` |

[`README.ru.md`](README.ru.md) — русская редакция корневого `README.md`, а не этой страницы.
