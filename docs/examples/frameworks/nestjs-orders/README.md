# REST API заказов на NestJS и flang

Контроллер NestJS принимает HTTP-запрос и передаёт метод, путь
и параметры функции из сгенерированного модуля `orders_api.js`.
Программа на flang выбирает маршрут, проверяет обязательные поля
и возвращает код состояния и тело ответа.

```
core/orders-api.flang           решение: метод+путь+строка запроса → код+тело
printed/orders_api.js          сгенерированный модуль JavaScript
printed/flang_cli.js           вызов из командной строки
src/orders.controller.ts        интерфейс: принять запрос, позвать ядро, отдать ответ
src/app.module.ts               модуль Nest
src/main.ts                     подъём сервера
```

## Обработка запросов

Приложение NestJS управляет сетевым соединением и разбирает HTTP.
Контроллер вызывает функцию «Обработать запрос» и отправляет её
результат клиенту. Примеры ниже охватывают коды ответа 200, 201,
400, 404 и 405.

## Передача параметров

`src/orders.controller.ts` импортирует сгенерированный модуль.

```ts
import { obrabotatZapros, kodOtveta, teloOtveta } from '../printed/orders_api.js'
```

Экспортированная функция `obrabotatZapros(метод, путь, хвост)`
соответствует «Обработать запрос». Контроллер подготавливает два
аргумента.

- Путь Express может содержать экранированные символы (`/%D0%B7…`).
  Контроллер вызывает `decodeURIComponent`, чтобы сравнить путь с
  `/заказы`. При `URIError` он передаёт исходный путь.
- Параметры из `req.query` уже декодированы. Контроллер собирает
  из них строку вида `товар=ч-1&количество=2`.

## Примеры запросов

```
POST /заказы?товар=ч-1&количество=2  -> 201  заказ принят: ч-1
POST /заказы?количество=2            -> 400  не хватает полей: товар
GET  /заказы?номер=77                -> 200  заказ 77
GET  /заказы?товар=ч-1               -> 400  не хватает полей: номер
DELETE /заказы                       -> 405  метод не поддержан
GET  /склад                          -> 404  нет такого пути
```

Известный путь с неверным методом — 405, неизвестный путь — 404: это разные
ответы, и оба решает ядро.

## Проверка без сервера

Запустите команду из каталога примера.

```
node --input-type=module -e 'import("./printed/orders_api.js").then(m=>{
  const o = m.obrabotatZapros("POST","/заказы","товар=ч-1&количество=2");
  console.log(m.kodOtveta(o), m.teloOtveta(o)); // 201 заказ принят: ч-1
})'
```

## Запуск приложения

```
npm install
npm run typecheck   # tsc --noEmit
npm run build       # tsc -> dist/
PORT=3000 npm start # поднять сервер
```

## Обновление сгенерированного модуля

Измените исходные файлы в `core/`. Из корня репозитория запустите
примеры и повторите генерацию JavaScript.

```sh
bootstrap/flang test docs/examples/frameworks/nestjs-orders/core/orders-api.flang
bootstrap/flang emit docs/examples/frameworks/nestjs-orders/core/orders-api.flang \
  --target js --out docs/examples/frameworks/nestjs-orders/printed
```
