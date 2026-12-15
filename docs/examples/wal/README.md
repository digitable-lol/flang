# flang · write-ahead log

**[Documentation](https://digitable-lol.github.io/flang/en/wal.html)** ·
**[Документация](https://digitable-lol.github.io/flang/wal.html)**

`write-ahead-log.flang` parses and serializes log entries. Its tests
cover recovery from a truncated log. The plan in `append-plan.flang`
describes how to append an entry.

В `write-ahead-log.flang` определены разбор и сериализация записей
журнала. Примеры проверяют восстановление при неполной последней
записи. В `append-plan.flang` описан план добавления записи.

From the repository root / Из корня репозитория

```sh
flang test docs/examples/wal/write-ahead-log.flang
flang test docs/examples/wal/append-plan.flang
```
