# Каталог примеров

Какие готовые программы на flang есть и как их запустить? Все они лежат в
каталоге `docs/examples/` репозитория: <!-- СНЯТО 2026-11-29 файлов docs/examples/*.flang = 461 (the example ladders of the playground) --> 461 файлов `.flang`.
Чтобы запускать их у себя, склонируйте репозиторий и поставьте `flang`
([Установка](install.html)).

Число файлов считает команда
`git -c core.quotepath=false ls-files docs/examples | grep -c '\.flang$'` → <!-- СНЯТО 2026-11-29 файлов docs/examples/*.flang = 461 (the example ladders of the playground) --> 461.

## Как запускать

Тесты записаны внутри функций словом `пример`. Команда `flang test` выполняет
тесты одного файла или всех файлов каталога:

```bash
flang test docs/examples/dsl/shipping.flang   # один файл
flang test docs/examples/leetcode/            # один набор
```

Первая команда отвечает:

```text
docs/examples/dsl/shipping.flang: примеров 8, прошло 8, не прошло 0
```

В файле восемь тестов («примеров»), все прошли. Для каталога последняя строка
вывода считает файлы и тесты всего набора. Время сильно зависит от набора:
`leetcode` (82 файла, 1010 тестов) идёт около полминуты, `crypto` — около
двадцати минут, потому что считает контрольные векторы AES и ECDSA. Если файл
не прошёл проверку, команда называет его и код ошибки.

## Наборы по темам

| Каталог | Файлов `.flang` | Про что |
|---|---:|---|
| [`leetcode/`](docs/examples/leetcode) | 82 | решения задач LeetCode, каждое в одном файле без зависимостей. Разбор набора — [82 задачи](case-studies.html) |
| [`rosetta/`](docs/examples/rosetta) | 28 | задачи Rosetta Code, каждая с русскими и с английскими ключевыми словами. Разбор набора — [Rosetta Code](rosetta.html) |
| [`web/`](docs/examples/web) | 17 | HTTP: служба заказов, [сокращатель ссылок](shortener.html), API магазина из трёх служб, программа для браузера |
| [`io/`](docs/examples/io) | <!-- СНЯТО 2026-09-19 файлов docs/examples/io/*.flang = 10 --> 10 | ввод и вывод через эффекты: двоичный файл, байты по сети, дочерний процесс, запрос по HTTPS, временный каталог |
| [`crypto/`](docs/examples/crypto) | 9 | AES, ECDSA, RSA-PSS, X25519, X.509, список отзыва сертификатов, первое сообщение TLS — на контрольных векторах из стандартов |
| [`https/`](docs/examples/https) | 7 | TLS: рукопожатие и записи по RFC 8448, системное хранилище сертификатов, запрос к настоящему узлу |
| [`db/`](docs/examples/db) | <!-- СНЯТО 2026-09-03 файлов docs/examples/db/*.flang = 6 --> 6 | обмен с PostgreSQL (в том числе SCRAM) и Redis, чтение файла SQLite |
| [`dsl/`](docs/examples/dsl) | 14 | свой маленький язык: правила скидок, калькулятор, автомат заказа, правила доставки и доступа. Рецепт — [Свой язык за 30 минут](dsl.html) |
| [`frameworks/`](docs/examples/frameworks) | <!-- СНЯТО 2026-09-08 файлов docs/examples/frameworks/*.flang = 6 --> 6 | логика на flang внутри приложений на NestJS, React и Vue — см. [ниже](#логика-на-flang-внутри-приложения-на-javascript) |
| [`library-api/`](docs/examples/library-api) | 7 | логика REST-сервиса библиотеки: выдача книг, каталог, штрафы. Единственный набор из нескольких модулей со своей раскладкой каталогов; правила раскладки — в [Раскладке репозитория](project-layout.html) |
| [`service-on-processes/`](docs/examples/service-on-processes) | 4 | служба из нескольких процессов, которая отвечает по сети |
| [`behavior/`](docs/examples/behavior) | 4 | бизнес-правила в двух версиях для [таблицы поведения](https://github.com/digitable-lol/flang/blob/main/docs/guide/behavior-table.ru.md): доступ к отчёту, скидка от суммы |
| [`driver/`](docs/examples/driver) | 3 | драйверы устройств из всегда завершающихся функций: UART и MSI |
| [`proof-probes/`](docs/examples/proof-probes) | 3 | программы, на которых проверяется само ядро доказательств |
| [`measure/`](docs/examples/measure) | 3 | завершение по объявленной мере (`убывает`): алгоритм Евклида, двоичный поиск, натуральные числа |
| [`host-boundary/`](docs/examples/host-boundary) | 2 | flang вычисляет решение, программа на C его выполняет. Разбор — [Граница между flang и хостом](host-boundary.html) |
| [`errors/`](docs/examples/errors) | 2 | ошибка как значение: сумма столбца чисел, пришедших строками; разбор чисел |
| [`wal/`](docs/examples/wal) | 2 | журнал упреждающей записи: чтение, запись, восстановление после обрыва |
| [`numbers/`](docs/examples/numbers) | 2 | числа Чёрча и законы рациональных чисел |
| [`genetic/`](docs/examples/genetic) | 2 | генетический алгоритм, который подбирает заданную строку |
| [`pythagoras/`](docs/examples/pythagoras) | 2 | что из теоремы Пифагора записывается на flang: формула Евклида для троек |
| [`surfaces/`](docs/examples/surfaces) | 2 | факториал с китайскими ключевыми словами и на эсперанто |
| [`package/`](docs/examples/package) | 2 | пакет с манифестом. Разбор — [Модули и пакеты](packages.html) |
| [`allocator/`](docs/examples/allocator) | 1 | распределитель памяти как чистый автомат |
| [`monad/`](docs/examples/monad) | 1 | итог заказа, записанный формой `в монаде` |
| [`money/`](docs/examples/money) | 1 | деньги на точном десятичном типе `сотых` |
| [`paths/`](docs/examples/paths) | 1 | кратчайший путь в сети, где часть узлов недостижима |
| [`service/`](docs/examples/service) | 1 | обращение к службе |

## Файлы к страницам документации

Эти наборы — примеры, показанные на страницах сайта. Каждый пример страницы
лежит отдельным файлом, поэтому его можно запустить, не копируя из браузера.

| Каталог | Файлов `.flang` | К какой странице |
|---|---:|---|
| [`reference/`](docs/examples/reference) | 80 | [Конструкции языка](language.html) |
| [`proofs/`](docs/examples/proofs) | 38 | раздел «Доказательства» |
| [`guide/`](docs/examples/guide) | 33 | [Какую конструкцию когда брать](which-construct.html), [Команды](cli.html) |
| [`tour/`](docs/examples/tour) | 24 | [тур по языку](tour-functions.html): примеры страниц и задания с решениями |
| [`playground/`](docs/examples/playground) | 24 | лестницы примеров [песочницы](playground.html): от простого к сложному в каждом сетапе. Тексты для переводчиков с C и Python, рассуждения и формулы лежат там же |
| [`diagnostics/`](docs/examples/diagnostics) | 18 | [Коды ошибок](diagnostics.html) |
| [`usage/`](docs/examples/usage) | 7 | руководства из каталога `docs/guide/` |
| [`first-proof/`](docs/examples/first-proof) | 5 | пять шагов страницы [Первое доказательство](first-proof.html) |
| [`cli/`](docs/examples/cli) | 3 | [Команды](cli.html) |
| `tutorial.flang`, `operations.flang`, `import-check.flang` | 3 | отдельные файлы: первые шаги, [операции языка](operations.html), подключение модуля по имени |

## Логика на flang внутри приложения на JavaScript

В `docs/examples/frameworks/` четыре приложения. В каждом логика написана на
flang и сгенерирована в JavaScript командой `flang emit … --target js`.
Фреймворк отвечает за сеть, состояние формы и отрисовку и вызывает функции
сгенерированного модуля.

| Каталог | Фреймворк | Исходник на flang | Что он вычисляет |
|---|---|---|---|
| `nestjs-orders/` | NestJS | `core/orders-api.flang` | REST-служба заказов: разбор запроса, обязательные поля, маршрут по методу и пути, код ответа (201, 200, 400, 404, 405) |
| `react-invoice/` | React | `core/cart.flang`, `core/catalog.flang` | счёт корзины в копейках: сумма, ступени скидки, итог, строки счёта |
| `vue-roman/` | Vue | `core/roman-numerals.flang` | римские цифры в обе стороны для чисел от 1 до 3999 |
| `react-ts-pure/` | React и TypeScript | `core/storefront.flang` | витрина, где вся логика на flang: корзина, скидки, запись суммы в рублях, редьюсер |

Сгенерированный модуль лежит в каталоге `printed/` каждого примера. У него нет
зависимостей, он работает в Node и в браузере. Список flang становится
массивом, запись — объектом. Имена функций — транслитерация русских:
«В римские» → `vRimskie`, «Сумма корзины» → `summaKorziny`.

Проверить сгенерированный модуль можно без установки пакетов:

```bash
cd docs/examples/frameworks/vue-roman && node --input-type=module -e \
  'import("./printed/roman_numerals.js").then(m => console.log(m.vRimskie(2024), m.izRimskih("MCMLXXXIV")))'
```

```text
MMXXIV 1984
```

Само приложение собирается командами из его `package.json`: `npm install`,
`npm run build`. Для этого нужны пакеты из сети. Файлы в `printed/` руками не
правят; их заново генерирует команда, например
`flang emit docs/examples/frameworks/vue-roman/core/roman-numerals.flang --target js --out docs/examples/frameworks/vue-roman/printed`.

## Дальше

- [Что читать дальше](learning.html) — порядок чтения документации
- [Разбор: 82 задачи с leetcode](case-studies.html) — что в них доказано, а что
  нет
- [Сокращатель ссылок](shortener.html) — одна программа, разобранная целиком
