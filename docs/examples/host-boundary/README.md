# flang · host boundary

**[Documentation](https://digitable-lol.github.io/flang/en/host-boundary.html)** ·
**[Документация](https://digitable-lol.github.io/flang/host-boundary.html)**

The C host supplies events to the flang module. The function in
`gatekeeper.flang` returns an admission decision and the updated
state. You can test those transitions without running the host.

Хост на C передаёт события модулю flang. Функция из `gatekeeper.flang`
возвращает решение о допуске запроса и обновлённое состояние.
Переходы можно проверить без запуска хоста.

From the repository root / Из корня репозитория

```sh
flang test docs/examples/host-boundary/gatekeeper.flang
```
