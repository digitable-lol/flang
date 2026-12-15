# Расчёт суммы заказа в React и flang

React хранит количество товаров в корзине и показывает счёт.
Функции на flang вычисляют стоимость позиций, скидку и итог.
Входные цены и суммы задаются в копейках.

```
core/cart.flang                 решение: сумма корзины, скидка, итог, строки счёта
core/catalog.flang              зависимость ядра: товары, цена, поиск по артикулу
printed/cart_service.js        оба модуля, напечатанные в JS одним файлом (zero-dep)
printed/flang_cli.js           вызов из командной строки
src/App.tsx                     интерфейс: состояние корзины, разметка, рендер
src/main.tsx                    точка входа React
```

## Представление цены

Функции «Сумма корзины», «Скидка в процентах» и «Сумма со скидкой»
принимают суммы в копейках. Размер скидки зависит от суммы заказа
и составляет 0, 5 или 10 процентов. Для вывода цены в рублях приложение
делит число копеек на 100.

## Вызов из React

`src/App.tsx` импортирует сгенерированный модуль.

```ts
import {
  sozdatKatalog, sozdatTovar, sozdatKorzina, sozdatPoziciya,
  summaKorziny, skidkaVProcentah, summaSoSkidkoy,
} from '../printed/cart_service.js'
```

Имена экспортируемых функций транслитерированы. «Сумма корзины» → `summaKorziny`, «Сумма со скидкой»
→ `summaSoSkidkoy`. Записи строят фабрики `sozdat…` — поля с русскими ключами
(`«артикул»`, `«цена»`, `«количество»`). Значения: список → массив, запись →
объект.

## Проверка без фреймворка

Запустите команду из каталога примера.

```
node --input-type=module -e 'import("./printed/cart_service.js").then(m=>{
  const cat = m.sozdatKatalog({ "товары": [
    m.sozdatTovar({ "артикул":"ч-1","название":"чайник","цена":250000,"остаток":3 }),
    m.sozdatTovar({ "артикул":"к-7","название":"кружка","цена":39000,"остаток":10 }),
  ]});
  const cart = m.sozdatKorzina({ "позиции": [
    m.sozdatPoziciya({ "артикул":"ч-1","количество":2 }),
    m.sozdatPoziciya({ "артикул":"к-7","количество":3 }),
  ]});
  const s = m.summaKorziny(cat, cart);
  console.log(s, m.skidkaVProcentah(s), m.summaSoSkidkoy(s)); // 617000 5 586150
})'
```

## Запуск приложения

```
npm install
npm run dev        # режим разработки
npm run build      # production-сборка в dist/ (генерат ядра попадает в бандл)
npm run typecheck  # tsc --noEmit
```

## Обновление сгенерированного модуля

Измените исходные файлы в `core/`. Из корня репозитория запустите
примеры и повторите генерацию JavaScript.

```sh
bootstrap/flang test docs/examples/frameworks/react-invoice/core/cart.flang
bootstrap/flang emit docs/examples/frameworks/react-invoice/core/cart.flang \
  --target js --out docs/examples/frameworks/react-invoice/printed
```
