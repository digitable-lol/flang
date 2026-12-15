# flang examples / Примеры программ на flang

[English catalogue](https://digitable-lol.github.io/flang/en/examples.html) ·
[Каталог примеров](https://digitable-lol.github.io/flang/examples.html)

Run the following commands from the repository root. The shipping
example includes tests inside the functions. The second command reports
the number of proved claims. In this example the count is zero.

Выполните команды из корня репозитория. В примере расчёта стоимости
доставки тесты записаны внутри функций. Вторая команда показывает,
сколько утверждений удалось доказать. В этом примере их нет.

```sh
flang test docs/examples/dsl/shipping.flang
flang check docs/examples/dsl/shipping.flang --proof
```

| Topic / Тема | Example / Пример |
| --- | --- |
| First programs / Первые программы | [Tour exercises / Задания учебника](tour/exercises/README.md) |
| Syntax / Синтаксис | [English](reference/en/) · [Русский](reference/ru/) |
| Contracts / Контракты | [Memory allocator / Распределитель памяти](allocator/README.md) |
| Modules / Модули | [Library catalogue / Каталог библиотеки](library-api/README.md) |
| File I/O / Работа с файлами | [Write-ahead log / Журнал записи](wal/README.md) |
| Foreign calls / Вызовы из других языков | [C host / Хост на C](host-boundary/README.md) · [NestJS, React, Vue](frameworks/README.md) |
| Web applications / Веб-приложения | [Server / Сервер](web/shortener/README.md) · [Client / Клиент](web/shortener-client/README.md) |
| Processes / Процессы | [Supervision / Надзор](service-on-processes/README.md) |

Some files demonstrate errors intentionally. In particular, the
exercise stubs should fail `flang check` until you complete them.

Часть файлов предназначена для демонстрации ошибок. В частности,
заготовки упражнений должны выдавать ошибку `flang check`,
пока вы не допишете код.
