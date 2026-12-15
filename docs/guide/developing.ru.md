[К README](../README.ru.md) · [Указатель документации](../README.md)

# Работа над компилятором flang

Компилятор написан на flang. В каталоге `bootstrap/` хранится его
сгенерированный исходный код на C99. Чтобы собрать компилятор
из копии репозитория, нужны оболочка `sh`, `make` и компилятор C.

## Соберите локальную версию

Выполните команды из корня репозитория. Первая команда загружает
подмодули, которые нужны для проверки упаковки и выпуска.

```sh
git submodule update --init
make -C bootstrap
bootstrap/flang --version
```

Путь `bootstrap/flang` позволяет проверить именно локальную сборку,
даже если в `PATH` установлена другая версия. Для независимой проверки
доказательств соберите также `make -C flang/proof/checker`.

## Проверьте сборку на примере

```sh
file=docs/examples/leetcode/035-search-insert-position.flang
bootstrap/flang check "$file"
bootstrap/flang test "$file"
bootstrap/flang run "$file" --function "Место вставки" --args '{"элементы":[1,3,5,6],"цель":5}'
```

Программа ищет позицию для вставки числа в отсортированный список.
Все пять примеров должны пройти. Последняя команда возвращает `2`,
индекс элемента 5 при нумерации с нуля. Для отчёта о доказательствах
выполните `bootstrap/flang check "$file" --proof`.

## После изменения компилятора

Изменения в `flang/self/` не попадают в локальный компилятор при обычном
вызове `make`. Сначала нужно заново сгенерировать исходный код на C.
Перед началом прочитайте [порядок пересборки](../reprint-runs-start-from-a-clean-tree.md)
и [оценку времени и памяти](../reprint-cost.md). Полная генерация и её
проверка могут занять несколько часов.

```sh
sh scripts/bootstrap-reprint.sh --bystro
sh scripts/bootstrap-reprint.sh
make -C bootstrap
sh scripts/bootstrap-reprint.sh --check
```

Ключ `--bystro` сравнивает входные данные и показывает, что изменилось.
Команда без ключа обновляет `bootstrap/`. После сборки `--check` выполняет
генерацию ещё раз и проверяет, совпали ли файлы. Изменения исходников
и соответствующий результат генерации должны попасть в одну версию.
Подробности приведены в [описании самосборки](bootstrap-circle.ru.md).

## Другие проверки

```sh
bootstrap/flang run-script
bootstrap/flang run-script docs:changed
bootstrap/flang run-script site:check
bootstrap/flang run-script stdlib:changed
```

Без имени `run-script` выводит весь список команд проекта.
`docs:changed` проверяет вставки в изменённых документах.
Для сборки и проверки сайта понадобится Node.js.
`stdlib:changed` проверяет затронутые модули стандартной библиотеки
и зависимые модули.

См. [структуру репозитория](../repository-layout.ru.md)
и [правила оформления коммитов](../commit-messages.md).
