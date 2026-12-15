# flang · allocator

**[Documentation](https://digitable-lol.github.io/flang/en/allocator.html)** ·
**[Документация](https://digitable-lol.github.io/flang/allocator.html)**

The allocator models allocation and release as transitions between
values. Inspect the returned address and the new state after each
request. The example operates on a model of memory.

Распределитель моделирует выделение и освобождение памяти. Для каждого
запроса можно проверить адрес и следующее состояние распределителя.
Все операции выполняются над моделью памяти.

From the repository root / Из корня репозитория

```sh
flang test docs/examples/allocator/allocator.flang
```
