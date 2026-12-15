# flang · JS frameworks

**[Documentation](https://digitable-lol.github.io/flang/en/examples.html)** ·
**[Документация](https://digitable-lol.github.io/flang/examples.html)**

Each project calls a generated JavaScript module from the host
framework. Start by testing the flang source, then follow the
application's build instructions.

Каждое приложение вызывает сгенерированный модуль JavaScript.
Сначала проверьте функции на flang, затем следуйте инструкции
по сборке выбранного приложения.

From the repository root / Из корня репозитория

```sh
flang test docs/examples/frameworks/nestjs-orders/core/orders-api.flang
flang test docs/examples/frameworks/react-invoice/core/cart.flang
flang test docs/examples/frameworks/react-ts-pure/core/storefront.flang
flang test docs/examples/frameworks/vue-roman/core/roman-numerals.flang
```

| Framework | Example / Пример |
| --- | --- |
| NestJS | [Order API / API заказов](nestjs-orders/README.md) |
| React | [Invoice / Счёт](react-invoice/README.md) |
| React + TypeScript | [Storefront / Витрина](react-ts-pure/README.md) |
| Vue | [Roman numerals / Римские цифры](vue-roman/README.md) |
