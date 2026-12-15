# flang · library API example

**[Documentation](https://digitable-lol.github.io/flang/en/project-layout.html)** ·
**[Документация](https://digitable-lol.github.io/flang/project-layout.html)**

Start with `lib/api.flang`. It exposes the catalogue, loan and late
fee calculations to the application. The modules use local data,
so the tests run without an HTTP server or database.

Начните с `lib/api.flang`. Через этот модуль приложение получает
доступ к каталогу, правилам выдачи книг и расчёту штрафов.
Примеры используют локальные данные и выполняются без сервера
и базы данных.

From the repository root / Из корня репозитория

```sh
flang test docs/examples/library-api/lib/api.flang
```
