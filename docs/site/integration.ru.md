# Как подключить flang к проекту на JavaScript или TypeScript

Покупатель набрал товаров ровно на 5000 рублей. По условиям магазина от 5000 доставка бесплатная, но корзина показывает 5350. Изменим расчёт доставки, сохранив прежний вызов `checkoutTotal(order)`.

Создайте пустой каталог для примера. Понадобятся [flang с независимой проверкой](install.html) и Node.js. Пример проверен на flang 0.9.8 и Node.js 26.7.0. Если используете TypeScript, понадобится также `tsc`.

## Где ошибка

Все суммы в примере — целые рубли. Правило из старого приложения лежит в `legacy.mjs`.

```js title="legacy.mjs"
export function deliveryFee(amount) {
  return amount > 5000 ? 0 : 350;
}
```

В `checkout.mjs` остаётся работа с заказом. Передаём в функцию доставки только сумму. Строки, дроби и отрицательные значения отсекаем до вызова.

```js title="checkout.mjs"
import { deliveryFee } from "./legacy.mjs";

export function checkoutTotal(order) {
  const amount = order.subtotal;
  if (!Number.isSafeInteger(amount) || amount < 0) {
    throw new RangeError("Invalid subtotal");
  }
  return amount + deliveryFee(amount);
}
```

В `verify.mjs` запишите ожидаемую сумму к оплате рядом с суммой товаров. Ожидания берём из условий магазина.

```js title="verify.mjs"
import assert from "node:assert/strict";
import { checkoutTotal } from "./checkout.mjs";

const cases = [
  [0, 350],
  [4999, 5349],
  [5000, 5000],
  [5001, 5001],
  [Number.MAX_SAFE_INTEGER, Number.MAX_SAFE_INTEGER],
];

for (const [subtotal, expected] of cases) {
  const actual = checkoutTotal({ subtotal });
  assert.equal(actual, expected, `subtotal=${subtotal}`);
}
for (const subtotal of [-1, 5000.5, "5000", NaN, 2 ** 53]) {
  assert.throws(() => checkoutTotal({ subtotal }), RangeError);
}
console.log("5 totals, 5 invalid inputs: OK");
```

```bash
node verify.mjs
```

На сумме 5000 тест ожидал 5000, но получил 5350. Из-за строгого сравнения `>` бесплатная доставка начинается с 5001. Нужна проверка `>=`.

## Какое свойство доказать

Проверки «доставка стоит 0 или 350» недостаточно. Функция, которая всегда берёт 350, тоже её пройдёт. Свяжем бесплатную доставку с суммой заказа отдельным условием.

Сохраните файл `shipping.flang`.

```flang title="shipping.flang"
модуль «Shipping»

тотальная функция «Delivery fee»
  принимает сумма: неотрицательное
  возвращает неотрицательное
  для всех сумма обеспечивает «тариф» (результат равен 0) или (результат равен 350)
  для всех сумма обеспечивает «порог» (результат равен 0) равен (сумма не меньше 5000)
  пример «на пороге»
    дано сумма равно 5000
    ожидается 0
  если сумма не меньше 5000 то 0 иначе 350
```

В условии «порог» сравниваются два ответа «да» или «нет». При 5000 оба равны «да». При 4999 оба равны «нет», и условие «тариф» оставляет единственную цену 350.

```bash
flang check shipping.flang --proof --strict --independent
flang test shipping.flang
```

Оба условия доказаны для всех допустимых сумм. Независимая проверка повторила оба вывода. Пример проверяет отдельно случай 5000.

### Верните ошибку в копию

Следующая команда меняет последнее выражение, оставляя условия и пример прежними.

```bash
sed 's/^  если сумма не меньше/  если сумма больше/' shipping.flang > broken.flang
flang check broken.flang --proof
```

В этом запуске ожидается ошибка `FLANG_PROPERTY` для условия «порог». При сумме 5000 результат равен 350. Слева в сравнении получилось «нет», справа «да». Оригинал `shipping.flang` остался без изменений.

## Замените одну строку в приложении

Сгенерируйте JavaScript из исправного файла.

```bash
flang emit shipping.flang --target js --no-cli --out ./generated
```

Ключ `--no-cli` оставляет модуль без консольной команды. Сохраните рядом `generated/shipping.js` и `generated/package.json`. По второму файлу Node.js распознаёт модуль ES.

Замените первую строку `checkout.mjs`.

```js title="checkout.mjs · первая строка"
import { deliveryFee } from "./generated/shipping.js";
```

```bash
node verify.mjs
```

```text title="Проверка корзины"
5 totals, 5 invalid inputs: OK
```

Сохраните проверку `Number.isSafeInteger(amount)` и нижней границы в приложении. Доказательство относится к типу `неотрицательное`. JavaScript позволяет вызвать функцию, например, с дробью 5000.5.

## Какие заказы изменились

В файле `compare.mjs` вызовите обе версии на каждой целой сумме от 0 до 10 000. Зафиксируйте единственное ожидаемое различие.

```js title="compare.mjs"
import assert from "node:assert/strict";
import { deliveryFee as oldFee } from "./legacy.mjs";
import { deliveryFee as newFee } from "./generated/shipping.js";

const changes = [];
for (let amount = 0; amount <= 10000; amount++) {
  if (oldFee(amount) !== newFee(amount)) changes.push(amount);
}
assert.deepEqual(changes, [5000]);
console.log(changes);
```

```bash
node compare.mjs
```

```text title="Суммы, для которых изменилась стоимость доставки"
[ 5000 ]
```

Сравнение охватило 10 001 сумму. Если позже магазин изменит порог, обновите условия, пример и ожидаемые суммы. Сгенерируйте модуль заново и повторите тесты приложения.

## Если проект на TypeScript

Тот же файл можно сгенерировать для TypeScript. Следующие команды проверены с `tsc` 5.9.3 и Node.js 26.7.0 с поддержкой запуска файлов `.ts`.

```bash
flang emit shipping.flang --target ts --no-cli --out ./generated-ts
tsc -p generated-ts
node --input-type=module <<'JS'
import { deliveryFee } from "./generated-ts/shipping.ts";
console.log([4999, 5000, 5001].map(deliveryFee));
JS
```

```text title="Тарифы для 4999, 5000 и 5001"
[ 350, 0, 0 ]
```

Сохраните `flang_runtime.js` рядом с `shipping.ts`. Функция принимает и возвращает `number`, поэтому проверка входа нужна и здесь.

## Что можно автоматизировать

В CI удобно запускать [проверку и генерацию](cli.html), затем тесты приложения. Генерируйте во временный каталог, чтобы при ошибке не подхватить файлы прошлой сборки.

В flang 0.9.8 команда `flang check legacy.mjs` возвращает `FLANG_PARSE`. Встроенного преобразования произвольного JS или TS в flang нет. Разбор исходника средствами JavaScript может выделить тело функции и её вызовы. Правило о бесплатной доставке при сумме ровно 5000 нужно уточнить у магазина. Механический перенос оператора `>` воспроизвёл бы ошибку.

Доказаны свойства функции на flang. Чтение заказа, перевод в JavaScript и расчёт итоговой суммы проверены на указанных примерах. Для обмена записями и вариантами см. [вызов flang из других языков](embedding.html).
