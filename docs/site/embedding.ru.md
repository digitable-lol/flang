# Встроить flang в чужую программу

Как вызвать функцию, написанную на flang, из программы на другом языке? Команда
`flang emit` генерирует исходный код на вашем языке: статическую библиотеку на
C, модуль на JavaScript, модуль на Python. Этот код кладётся в проект как
обычный файл. Компилятор flang при его работе не нужен.

Целей генерации {{цели.словом}}: {{цели.список}}.

## Одна команда

```bash
flang emit <файл> --target <цель> --out <каталог>
```

| ключ | что делает |
|---|---|
| `--out каталог` | куда записать файлы; если каталога нет, он создаётся |
| `--no-cli` | не генерировать программу запуска `flang_cli`, оставить модуль и рантайм |
| `--max-steps N`, `--max-depth N` | пределы числа шагов и глубины вызовов, которые записываются в код как значения по умолчанию |
| `--index-base 0` или `--index-base 1` | с какого номера программа считает элементы списка; записывается в `FL_INDEX_BASE` |
| `--runtime путь` | откуда брать исходники рантайма цели |

С `--max-steps 500 --max-depth 200` в модуле JavaScript стоят строки
`const $DEFAULT_MAX_STEPS = 500` и `const $DEFAULT_MAX_DEPTH = 200`. С
`--index-base 0` в начале `flang_runtime.h` стоит `#define FL_INDEX_BASE 0`.

Перед генерацией `emit` выполняет те же проверки, что `check`. Если программа
их не проходит, ни один файл не записывается. Файл `broken.flang`:

```flang refused
модуль «Broken»

тотальная функция «Удвоить»
  принимает х: число
  возвращает строка
  х умножить на 2
```

```bash
$ flang emit broken.flang --target js --out ./вывод
FLANG_TYPE в файле broken.flang, строка 6, столбец 5: функция «Удвоить» объявлена как строка, а тело даёт число
flang emit: печать отменена — программа не проходит проверку, замечаний 1.
…
$ ls ./вывод
ls: cannot access './вывод': No such file or directory
```

Первая строка — ошибка типов: функция должна вернуть строку, а возвращает
число. Вторая сообщает, что генерация (в выводе — `печать`) отменена. Код
возврата 1, каталог не создан.

## Какие файлы получаются

Одна программа, `docs/examples/rosetta/factorial-english.flang`, сгенерирована
для каждой цели:

| цель | файлы |
|---|---|
| `c` | `flang_runtime.h` `flang_runtime.c` `factorial.h` `factorial.c` `flang_cli.c` `Makefile` |
| `cpp` | `flang_runtime.hpp` `flang_runtime.cpp` `flang_cpp.hpp` `factorial.hpp` `factorial.cpp` `flang_cli.cpp` `Makefile` |
| `csharp` | `Value.cs` `Field.cs` `FlangError.cs` `Ctx.cs` `Flang.cs` `Factorial.cs` `FlangCli.cs` `flang.csproj` `Makefile` |
| `elixir` | `flang_runtime.ex` `factorial.ex` `flang_cli.ex` `Makefile` |
| `go` | `go.mod` `flangrt/flang_runtime.go` `flang/factorial.go` `cli/main.go` `Makefile` |
| `java` | `Value.java` `Field.java` `FlangError.java` `Ctx.java` `Flang.java` `Factorial.java` `FlangCli.java` `Makefile` |
| `js` | `factorial.js` `flang_cli.js` `package.json` |
| `python` | `flang_runtime.py` `factorial.py` `flang_cli.py` `Makefile` |
| `rust` | `Cargo.toml` `src/runtime.rs` `src/factorial.rs` `src/lib.rs` `src/cli.rs` `src/main.rs` `Makefile` |
| `ts` | `factorial.ts` `flang_runtime.js` `flang_cli.js` `package.json` `tsconfig.json` |


Состав у всех целей один: рантайм (значения, арифметика, сообщения об ошибках),
модуль программы (одна функция на каждую функцию flang), программа запуска
`flang_cli` и файл сборки. С `--no-cli` программы запуска нет: у `js` остаются
`factorial.js` и `package.json`, у `c` — пять файлов из шести.

Программу с объявлениями `процесс` и `надзор` генерируют цели `c`, `elixir`,
`js` и `ts`. Остальные шесть возвращают код 1 с сообщением «у цели … нет
планировщика конкурентности».

## C: собрать и слинковать со своей программой

```bash
$ flang emit docs/examples/rosetta/factorial-english.flang --target c --out ./вывод-c
напечатано файлов 6, байт …, в ./вывод-c
…
$ ls ./вывод-c
Makefile  factorial.c  factorial.h  flang_cli.c  flang_runtime.c  flang_runtime.h
```

Слово `напечатано` в выводе значит «сгенерировано». `make` в этом каталоге
собирает статическую библиотеку и программу запуска:

```bash
$ cd вывод-c && make -j4
cc -std=c99 -Wall -Wextra -Werror -pedantic -O2 -flto   -c -o flang_runtime.o flang_runtime.c
cc -std=c99 -Wall -Wextra -Werror -pedantic -O2 -flto   -c -o factorial.o factorial.c
cc -std=c99 -Wall -Wextra -Werror -pedantic -O2 -flto   -c -o flang_cli.o flang_cli.c
ar rcs libfactorial.a flang_runtime.o factorial.o
cc -std=c99 -Wall -Wextra -Werror -pedantic -O2 -flto -o flang_cli flang_cli.o flang_runtime.o factorial.o -lm -lpthread
```


Библиотека называется `lib<модуль>.a`. Имя модуля записывается строчными
латинскими буквами: модуль «Factorial» дал `libfactorial.a`. Если имя модуля
написано по-русски, файлы и библиотека называются `program`: `program.c`,
`libprogram.a`. При линковке нужны `-lm` и `-lpthread`.

Функции `main` в библиотеке нет. Каждой функции flang соответствует одна
функция C. Как её вызывать, написано в заголовке:

```c
/*
 * Контракт вызова: функция кладёт результат в *result и возвращает FL_OK
 * либо НЕ трогает *result и возвращает FL_ERROR, заполнив *error (его можно
 * передать NULL). Результат живёт в арене контекста — до ближайшего
 * fl_arena_reset; чтобы сохранить его надолго, скопируйте в свою память.
 */
fl_status factorial_factorial(fl_ctx *ctx, fl_value n, fl_value *result, fl_error *error);
fl_status factorial_product(fl_ctx *ctx, fl_value items, fl_value *result, fl_error *error);
```

Имя функции в C — `<модуль>_<функция>` латиницей: «Factorial» →
`factorial_factorial`, «Приписать в начало» из модуля «Factorial» →
`factorial_pripisat_v_nachalo`. Кроме них заголовок объявляет три функции:

- `factorial_call` вызывает функцию по её имени во flang («Factorial»);
- `factorial_enter` делает то же и перед вызовом проверяет типы аргументов;
- `factorial_entry` возвращает таблицу объявленных типов параметров.

Хост — ваша программа на C. Она включает заголовок и линкуется с библиотекой:

```c
#include <stdio.h>
#include "factorial.h"

int main(void) {
  fl_arena arena;
  fl_ctx ctx;
  fl_error error = {0};
  fl_value result;

  fl_arena_init(&arena);
  fl_ctx_init(&ctx, &arena);

  if (factorial_factorial(&ctx, fl_number(10), &result, &error) != FL_OK) {
    printf("ошибка: %s — %s\n", error.code, error.message);
    fl_arena_release(&arena);
    return 1;
  }
  printf("factorial(10) = %.0f\n", result.as.number);

  fl_value items[4] = { fl_number(1), fl_number(2), fl_number(3), fl_number(4) };
  if (factorial_product(&ctx, fl_list(items, 4), &result, &error) != FL_OK) { /* … */ }
  printf("product([1,2,3,4]) = %.0f\n", result.as.number);

  /* Ошибка: строка там, где ждут число. */
  if (factorial_factorial(&ctx, fl_text_borrow("x", 1, 1), &result, &error) != FL_OK) {
    printf("ошибка: %s — %s\n", error.code, error.message);
  }

  fl_arena_release(&arena);
  return 0;
}
```

```bash
$ cc -std=c99 -Wall -Wextra -Werror -pedantic -O2 -o host host.c libfactorial.a -lm -lpthread
$ ./host
factorial(10) = 3628800
product([1,2,3,4]) = 24
ошибка: FLANG_TYPE — сравнения порядка допустимы только для чисел
```

Третья строка — ошибка типов `FLANG_TYPE`: в функцию передали строку.

Три правила:

1. Память выделяется в арене, и арену заводит хост: `fl_arena_init` в начале,
   `fl_arena_release` в конце. Результаты функций лежат в арене и пропадают
   вместе с ней. Результат, который нужен дольше, скопируйте в свою память.
2. Ошибка возвращается значением. Исключений нет: функция возвращает
   `FL_ERROR` и заполняет `fl_error` с полями `code` и `message`.
3. В `fl_ctx` записаны пределы: глубина вызовов, число шагов и проверка остатка
   стека. Один контекст можно использовать для многих вызовов, как здесь.

Прямой вызов `factorial_factorial` типы аргументов не проверяет. Поэтому строка
вместо числа дошла до сравнения внутри функции, и ошибка возникла там. Значения,
которые пришли извне, передавайте через `factorial_enter`.

Сгенерированный C собирается и в WebAssembly. Пример — в каталоге
`docs/examples/web/wasm/` репозитория.

## Значение на границе

У каждой цели своё представление значений flang. Через него хост передаёт
аргументы и читает результаты.

### C

`fl_value` — тег и объединение (`flang_runtime.h`):

| flang | тег | как читать |
|---|---|---|
| `число`, `целое`, `неотрицательное` | `FL_NUMBER` | `v.as.number`, тип `double` |
| машинное слово `u8`…`u64` | `FL_WORD` | создаётся функцией `fl_word(ширина, знак, биты)` |
| признак | `FL_FLAG` | `v.as.flag` |
| строка | `FL_STRING` | `v.as.string.utf8`, `.bytes`, `.points` |
| список | `FL_LIST` | `v.as.list.items`, `.count` |
| запись | `FL_RECORD` | `fl_field_get(ctx, v, "имя поля", &out, &err)` |
| вариант | `FL_VARIANT` | `fl_variant_is(v, "Имя")`, `fl_variant_field(ctx, v, "поле", …)` |
| ничто | `FL_NOTHING` | данных нет |

Строка может не заканчиваться нулём: подстрока указывает внутрь общей памяти.
Выводите её с длиной, а не через `%s`. Длин две: `bytes` — байты UTF-8,
`points` — кодовые точки. `длина` в языке считает кодовые точки.

Строку в C создают две функции. `fl_text_borrow(utf8, bytes, points)` не
копирует байты, а кодовые точки считает вызывающий. `fl_text(ctx, utf8, bytes,
&out, &err)` копирует строку в арену и считает точки сама; она безопаснее.

Латиницей записываются только имена функций и модулей. Имена полей и вариантов
остаются исходными: поле «адрес» читается как `fl_field_get(&ctx, v, "адрес", …)`.

Если функция возвращает ошибку обычным значением, хост получает значение, а не
`FL_ERROR`. В `docs/examples/errors/number-parsing.flang` функция «Разобрать
число» возвращает вариант «Вышло» или «Не вышло»:

```
42 → Вышло, значение = 42
abc → Не вышло, сообщение = «к числу»: строка "abc" не является числом
```

`FL_ERROR` означает, что вычисление не выполнено: неверный тип, исчерпано число
шагов или глубина. Вариант — обычный результат, его проверяют через
`fl_variant_is`.

### JavaScript

Число — `number`, строка — `string`, признак — `boolean`, «ничто» — `null`.
Список — `Array`. Запись — обычный объект с исходными именами полей. Вариант —
объект с полями `variant` и `fields`. Ошибка выбрасывается исключением
`FlangError` с полями `code`, `message` и `diagnostics`.

### Python

В Python значения упакованы в `Value` с полями `tag` и `data`. Функции первым
аргументом принимают контекст. Обычное число Python рантайм не примет, его
нужно обернуть:

```python
import factorial, flang_runtime as rt

ctx = factorial.new_context()
r = factorial.fn_factorial(ctx, rt.number(10))      # не 10, а rt.number(10)
print("factorial(10) =", r.tag, r.data)             # → 1 3628800.0
p = factorial.fn_product(ctx, rt.list_of([rt.number(x) for x in (1, 2, 3, 4)]))
print("product([1,2,3,4]) =", p.data)               # → 24.0
try:
    factorial.fn_factorial(ctx, rt.text("x"))
except rt.FlangError as e:
    print("ошибка:", e.code, "|", e.message)         # → FLANG_TYPE | сравнения порядка допустимы только для чисел
```

### Все цели

Типы параметров, правила вызова и пометка `тотальная` каждой функции записаны в
сгенерированном заголовке или модуле.

Коды ошибок (`FLANG_TYPE`, `FLANG_RECURSION_LIMIT`, …) одинаковы у всех целей.
Тексты сообщений русские у всех целей, даже если программа написана английскими
словами языка. В своей программе проверяйте код, а не текст.

## JavaScript: встроить в свой проект

На верхнем уровне модуля нет ни `import`, ни `require`. Единственный `import`
стоит внутри функции `$callDeep` и выполняется при её вызове.

```bash
$ flang emit docs/examples/rosetta/factorial-english.flang --target js --no-cli --out ./вывод-js
напечатано файлов 2, байт …, в ./вывод-js
…
$ ls ./вывод-js
factorial.js  package.json
```

```js
import { factorial, product, $newContext } from "./factorial.js"

console.log(factorial(10))          // 3628800
console.log(product([1, 2, 3, 4]))  // 24
```

Имя функции получается из имени во flang в стиле camelCase: «Factorial» →
`factorial`, «Numbers from and to» → `numbersFromAndTo`. Русские имена
записываются латиницей: функция «Разобрать число» модуля «Number parsing»
становится `razobratChislo` в файле `number_parsing.js`. Имена полей и значение
поля `variant` остаются исходными:

```js
import { razobratChislo, Vyshlo } from "./number_parsing.js"

for (const текст of ["42", "abc"]) {
  const итог = razobratChislo(текст)
  console.log(JSON.stringify(текст), "→", итог.variant, JSON.stringify(итог.fields))
}
console.log("создан в хосте:", JSON.stringify(Vyshlo({ значение: 7 })))
```

```
"42" → Вышло {"значение":42}
"abc" → Не вышло {"сообщение":"«к числу»: строка \"abc\" не является числом"}
создан в хосте: {"variant":"Вышло","fields":{"значение":7}}
```

### Расширение `.js` и `"type"` вашего пакета

Файл получает расширение `.js` и написан модулями ECMAScript. Рядом с ним
генерируется `package.json` с `"type": "module"`. Если перенести один файл в
проект, где `package.json` объявляет `"type": "commonjs"` или не объявляет
`"type"`, Node прочитает его как CommonJS, и `import` завершится ошибкой:

```
SyntaxError: Named export '$newContext' not found. The requested module './factorial.js'
is a CommonJS module, which may not support all module.exports as named exports.
```

Исправить можно двумя способами: переименовать файл в `.mjs` или объявить
`"type": "module"` в каталоге, где он лежит.

### Пределы и глубина

`$newContext({ maxSteps, maxDepth })` задаёт пределы заново. Предел, который не
передан, получает значение по умолчанию, а не остаётся от прошлого вызова. При
превышении предела выбрасывается `FlangError` с кодом `FLANG_RECURSION_LIMIT`:

```
FlangError | FLANG_RECURSION_LIMIT | функция «Numbers from and to» исчерпала лимит шагов (50) на глубине вызовов 50
```

Прямой вызов считает на стеке JavaScript. Глубокая рекурсия может исчерпать
его раньше, чем достигнет объявленного предела глубины. Модуль отвечает на это
той же ошибкой `FLANG_RECURSION_LIMIT` с другим текстом:

```
прямой вызов 9000: FLANG_RECURSION_LIMIT | функция «Numbers from and to» исчерпала стек хозяина
на глубине 6950, не дойдя до предела глубины вызовов (10000)
$callDeep 9000: длина 9000
```

Слова `стек хозяина` в сообщении значат «стек хоста». Глубина 6950 зависит от машины и
версии Node. Вторая строка показывает решение:
`await $callDeep(функция, [аргументы], пределы)` выполняет расчёт в отдельном
потоке с заданным размером стека, и объявленный предел становится достижимым.
В браузере и там, где поток создать не удалось, расчёт идёт на обычном стеке.

## Любой язык: программа запуска и JSON

Если цели для вашего языка нет, используйте программу запуска `flang_cli`. Она
генерируется рядом с модулем. Она читает запросы в JSON со стандартного ввода,
по одному в строке, и на каждый пишет строку ответа. Один процесс обслуживает
весь поток запросов. Формат одинаков у всех целей.

```bash
$ printf '%s\n' '{"fn":"Factorial","args":[{"n":"10"}]}' \
                '{"fn":"Product","args":[{"l":[{"n":"1"},{"n":"2"},{"n":"3"},{"n":"4"}]}]}' \
                '{"fn":"Factorial","args":[{"s":"x"}]}' | node flang_cli.js ./factorial.js
{"ok":true,"value":{"n":"3628800"}}
{"ok":true,"value":{"n":"24"}}
{"ok":false,"code":"FLANG_TYPE","message":"вызов функции «Factorial»: аргумент «n» не соответствует типу неотрицательное"}
```

Две первые строки — результаты, третья — ошибка типов. Тот же ввод, поданный
программе `./flang_cli`, собранной из цели `c`, даёт те же три строки. Функция
вызывается по имени во flang, а не по имени в C или JavaScript. У каждого
значения есть метка вида, потому что в JSON видов значений меньше, чем в языке:

| запись | значение |
|---|---|
| `{"n":"1.5"}` | число, записанное строкой: иначе потерялись бы `NaN`, `Infinity` и −0 |
| `{"s":"…"}` | строка |
| `{"l":[…]}` | список |
| `{"r":[["поле", …]]}` | запись |
| `{"v":"Имя","f":[…]}` | вариант |
| `null`, `true`/`false` | «ничто», признак |

Программа запуска до вызова сравнивает аргументы с объявленными типами
параметров. Поэтому на `{"s":"x"}` она отвечает «аргумент «n» не соответствует
типу». Прямой вызов `factorial("x")` доходит до тела функции и получает ошибку
«сравнения порядка допустимы только для чисел». Таблица типов записана рядом с
функциями: `factorial_entry` в C, `$PROGRAM.entry` в JavaScript.

## Чего не обещано

- Совпадение байтов сгенерированного кода не обещано. Обещано поведение: та же
  программа даёт те же значения и те же коды ошибок.
- Тексты сообщений об ошибках не обещаны, только коды.
- У цели `js` типы записаны комментариями JSDoc. Типы TypeScript даёт цель `ts`.
- Процессы генерируют только `c`, `elixir`, `js` и `ts`.
- Прямой вызов функции не проверяет типы аргументов. Их проверяют программа
  запуска и функция `enter` у цели `c`.

## Дальше

- [Первая программа](getting-started.html) — если flang ещё не установлен
- [Пакеты](packages.html) — как собрать библиотеку на flang перед генерацией
- [Граница между flang и хостом](host-boundary.html) — хост на C, который сам держит цикл
