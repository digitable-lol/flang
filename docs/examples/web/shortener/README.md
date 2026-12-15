# flang · shortener service

**[Documentation](https://digitable-lol.github.io/flang/en/shortener.html)** ·
**[Документация](https://digitable-lol.github.io/flang/shortener.html)**

The server maps a short code to the original URL. Test the request
handlers in `server.flang` locally before running a network plan.
The [browser client](../shortener-client/README.md) uses the same API.

Сервер сопоставляет короткий код с исходным URL. До запуска сетевого
плана проверьте обработчики запросов из `server.flang` локально.
Тот же API использует [клиент для браузера](../shortener-client/README.md).

From the repository root / Из корня репозитория

```sh
flang test docs/examples/web/shortener/server.flang
```
