# Документация flang

[Документация на русском](https://digitable-lol.github.io/flang/) ·
[English documentation](https://digitable-lol.github.io/flang/en/)

| Задача | Русский | English |
| --- | --- | --- |
| Установить компилятор | [Установка](site/install.ru.md) | [Installing](site/install.md) |
| Проверить и запустить программу | [Первая программа](site/getting-started.ru.md) | [Your first program](site/getting-started.md) |
| Изучить синтаксис | [Справочник конструкций](site/language.ru.md) | [Language reference](site/language.md) |
| Найти команду или код ошибки | [Справочник команд](site/cli.ru.md) · [Справочник ошибок](site/diagnostics.ru.md) | [Command reference](site/cli.md) · [Diagnostics reference](site/diagnostics.md) |
| Подключить библиотеку | [Стандартная библиотека](site/stdlib.ru.md) · [Модули и пакеты](site/packages.ru.md) | [Standard library](site/stdlib.md) · [Modules and packages](site/packages.md) |
| Разобрать доказательство | [Как читать отчёт о доказательствах](site/how-proofs-work.ru.md) · [Как проверить доказательство](site/trust.ru.md) | [How to read the proof report](site/how-proofs-work.md) · [How to verify a proof](site/trust.md) |
| Работать с категориями | [Категории и функторы](site/categories.ru.md) | [Categories and functors](site/categories.md) |

Ссылки внутри исходных страниц сайта с окончанием `.html` работают
в опубликованной документации. Ссылки ниже ведут к файлам репозитория.
У парных страниц перед расширением Markdown в имени файла русской
версии стоит `.ru`.

## Язык

| Файл | О чём |
|---|---|
| [`DESCRIPTION.md`](DESCRIPTION.md) | синтаксис языка с примерами, команды, файл настроек и ограничения |
| [`site/language.ru.md`](site/language.ru.md) | синтаксис конструкций языка |
| [`glossary.md`](glossary.md) | словарь для четырёх языков записи. Генерируется из таблицы лексера |
| [`surfaces.md`](surfaces.md) | запись программ на русском, английском, эсперанто и китайском |
| [`number-kinds.md`](number-kinds.md) | виды чисел и законы арифметики, которые ядро доказывает о каждом |
| [`four-coverages.md`](four-coverages.md) | как измеряются повторная проверка доказательств, формализация правил, известные нарушения и проверка кода на C |
| [`trust-gaps.md`](trust-gaps.md) · [ru](trust-gaps.ru.md) | границы проверки исходного текста, доказательств, компилятора и среды выполнения |
| [`reference-semantics.md`](reference-semantics.md) · [ru](reference-semantics.ru.md) | эталонная семантика на Lean, числа двойной точности и теоремы о вычислении |
| [`translation-validation.md`](translation-validation.md) · [ru](translation-validation.ru.md) | сравнение функций на C с эталонной семантикой |
| [`python-to-flang.md`](python-to-flang.md) · [ru](python-to-flang.ru.md) | перевод функций с Python на flang, поддерживаемые конструкции и ограничения |
| [`ru-grammar.md`](ru-grammar.md) | русская морфология для силлогизмов и уточнение словаря |
| [`argument-check.md`](argument-check.md) | проверка силлогизмов на русском и отдельный [план для английского языка](site/argue.ru.md#рассуждения-на-английском) |
| [`story-set-check.md`](story-set-check.md) | проверка набора пользовательских историй на противоречия, пропуски и повторы |
| [`flang/`](flang) | спецификации языка, ядра доказательств, процессов и вычислителя, [доводы против аксиом в ядре](flang/proof/axioms.md) |
| [`flang/rationale.md`](flang/rationale.md) | обоснование решений и результаты измерений |
| [`ct/`](ct/README.md) | объявления категорий в программах и [теоремы о равенстве стрелок](ct/theorems.md) |
| [Категории, стрелки и функторы](ct/categories.md) | библиотека теории категорий в файлах `.ttsrc`, группоиды, сопряжения и конструкция Гротендика |
| [Исчисление теории типов Flang](flang/type-theory.ru.md) | [Синтаксис теории типов Flang](flang/type-theory-surface.ru.md), [Библиотека теории типов](flang/type-theory-library.ru.md), [Исходники](../flang/tt/library), [Запись теории типов](flang/type-theory-record.ru.md) |
| [`specifications/`](specifications/README.md) | язык доказательств и диагностика ошибок |
| [`fspec/`](fspec/clarifications.md) | уточнения к спецификациям пакетов `fspec/` |

## Учебные материалы

| Каталог | О чём |
|---|---|
| [`site/`](site) | страницы сайта документации и код его сборки (`bootstrap/flang run-script site:build`) |
| [`guide/`](guide) | руководства по синтаксису, типам, доказательствам, настройке проекта, самосборке и генерации кода |
| [`tutor/`](tutor/README.md) | уроки `flangtutor` |
| [`examples/`](examples/README.md) | примеры функций, модулей и служб на процессах |
| [`editors/`](editors) | подсветка и языковой сервер для Vim и VS Code |

## Планы и решения

| Файл | О чём |
|---|---|
| [`ROADMAP.md`](ROADMAP.md) | дорожная карта языка |
| [`roadmap-in-brief.md`](roadmap-in-brief.md) | краткий обзор готовности к версии 1.0 |
| [`road-to-1-0.md`](road-to-1-0.md) | условия выпуска 1.0 и что осталось по каждому |
| [`adr/`](adr) | архитектурные решения, их причины и последствия |
| [`tasks/`](tasks/README.md) | открытые задачи, одна задача — один файл |
| [`templates/`](templates) | шаблоны задачи и заметки к выпуску |
| [`release-notes.json`](release-notes.json) | источник описаний для GitHub и страницы выпусков |

## Разработка языка

| Файл | О чём |
|---|---|
| [`repository-layout.md`](repository-layout.md) · [ru](repository-layout.ru.md) | структура репозитория |
| [`bootstrap-point.md`](bootstrap-point.md) | сборка компилятора из `bootstrap/` |
| [`commit-messages.md`](commit-messages.md) | формат и проверка сообщений коммитов |
| [`releasing.md`](releasing.md) | подготовка, проверка и публикация версии |
| [`zero-bug-policy.md`](zero-bug-policy.md) | приоритеты исправления ошибок |
| [`prose-numbers.md`](prose-numbers.md) | проверка чисел в документации |
| [`playground-internals.md`](playground-internals.md) | настройка и расширение песочницы сайта, формат ссылки и проверки |
| [`page-examples.md`](page-examples.md) | проверка примеров на страницах: какой блок обязан собраться, какой — отказать |
| [`reprint-cost.md`](reprint-cost.md), [`reprint-runs-start-from-a-clean-tree.md`](reprint-runs-start-from-a-clean-tree.md) | потребление ресурсов и условия запуска сборки компилятора |
| [`scheduler-benchmark.md`](scheduler-benchmark.md) | измерения памяти и производительности планировщика |
| [`services-in-production.md`](services-in-production.md) | служба реестра пакетов, порядок обновления и журнал происшествий |
| [`registry-list-format.md`](registry-list-format.md) | формат файла `registry.list` и выбор версии пакета |
| [`benchmarks/`](benchmarks/README.md) | измерение времени доказательства и влияния кеша |

## Данные для автоматических проверок

| Файл | Кто читает |
|---|---|
| [`tree-inventory.md`](tree-inventory.md) | состав репозитория по языкам — `bootstrap/flang run-script inventory:check` |
| [`ci-inventory.md`](ci-inventory.md) | список заданий CI из `.github/workflows/`. Проверка `flang/scripts/code-guard.fscript` ищет в нём коды ошибок |
| [`javascript-inventory.md`](javascript-inventory.md) | файлы JavaScript в репозитории и их назначение |
| [`jargon.json`](jargon.json) | терминология и ограничения для страниц сайта. См. [как писать документацию](guide/writing-documentation.ru.md) и `bootstrap/flang run-script jargon:check` |
| [`reprint-ledger.tsv`](reprint-ledger.tsv) | журнал генерации компилятора — `scripts/seed/reprint-freshness.fscript` |

[`README.ru.md`](README.ru.md) — русская редакция корневого `README.md`.
