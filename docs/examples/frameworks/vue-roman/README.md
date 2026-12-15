# Римские числа в Vue и flang

Форма Vue передаёт введённое значение модулю на flang.
Функции преобразуют целые числа от 1 до 3999 в римскую запись
и выполняют обратное преобразование.

```
core/roman-numerals.flang       решение: 2024 ↔ MMXXIV, диапазон 1..3999
printed/roman_numerals.js      сгенерированный модуль JavaScript
printed/flang_cli.js           вызов из командной строки
src/App.vue                      интерфейс: поля ввода, реактивность, разметка
src/main.ts                      точка входа Vue
```

## Преобразование чисел

«В римские» обрабатывает четыре десятичных разряда. «Из римских»
использует свёртку по списку символов. «Туда и обратно» проверяет,
вернётся ли исходное число после двух преобразований. В примерах
есть оба края диапазона.

## Вызов из Vue

`src/App.vue` импортирует сгенерированный модуль.

```ts
import { vRimskie, izRimskih, tudaIObratno } from '../printed/roman_numerals.js'
```

Имена экспортируемых функций транслитерированы. «В римские» → `vRimskie`, «Из римских» → `izRimskih`,
«Туда и обратно» → `tudaIObratno`. Модуль самодостаточен — ни одной зависимости,
идёт и в Node, и в браузере.

## Проверка без фреймворка

Запустите команду из каталога примера.

```
node --input-type=module -e 'import("./printed/roman_numerals.js").then(m=>{
  console.log(m.vRimskie(2024));      // MMXXIV
  console.log(m.izRimskih("MCMLXXXIV"));  // 1984
  console.log(m.tudaIObratno(3888));  // true
})'
```

## Запуск приложения

```
npm install
npm run dev        # режим разработки
npm run build      # production-сборка в dist/ (генерат ядра попадает в бандл)
npm run typecheck  # vue-tsc --noEmit
```

## Обновление сгенерированного модуля

Измените исходные файлы в `core/`. Из корня репозитория запустите
примеры и повторите генерацию JavaScript.

```sh
bootstrap/flang test docs/examples/frameworks/vue-roman/core/roman-numerals.flang
bootstrap/flang emit docs/examples/frameworks/vue-roman/core/roman-numerals.flang \
  --target js --out docs/examples/frameworks/vue-roman/printed
```
