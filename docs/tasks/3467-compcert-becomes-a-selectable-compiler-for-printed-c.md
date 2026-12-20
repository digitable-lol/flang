---
номер: 3467
заголовок: Напечатанный C не собирается CompCert без правок руками: четыре кириллических имени рантайма и неназванный набор ключей
статус: в работе
приоритет: P2
исполнитель: Codex
ветка: feat/compcert-choice
команда: первая
карта: Чего в языке нет вовсе
рядом: 9969, 9970, 3984
нужность: сборка проверенным компилятором закрывает доверие к переводу C в машинный код, а сегодня для неё рантайм приходится править копией вне дерева
---

# 3467. Напечатанный C не собирается CompCert без правок руками: четыре кириллических имени рантайма и неназванный набор ключей

## Шаги воспроизведения

1. Найти имена переменных C, написанные кириллицей, в рантайме, который
   уезжает в напечатанную программу дословно:

```
grep -anE '^[[:space:]]*(const )?(size_t|bool|FILE \*const) [а-яё]+ =' \
  flang/src/emit/c/flang_runtime.c flang/src/emit/c/flang_repl.c
```

2. Спросить, назван ли где-нибудь набор ключей для `ccomp`:

```
grep -c ccomp flang/self/emit-c.flang bootstrap/Makefile .github/workflows/binary.yml
```

3. При установленном CompCert: `make -C bootstrap CC=ccomp`.

## Что происходит

```
$ grep -anE '^[[:space:]]*(const )?(size_t|bool|FILE \*const) [а-яё]+ =' …
flang_runtime.c:745:    const size_t измерено = fl_wasm_room(&here);
flang_runtime.c:5306:   const bool конец = index == text.as.string.bytes;
flang_runtime.c:5307:   const bool ведущий =
flang_repl.c:14822:  FILE *const поток = stdout_or_stderr;               код 0
$ grep -c ccomp flang/self/emit-c.flang bootstrap/Makefile .github/workflows/binary.yml
bootstrap/Makefile:0
.github/workflows/binary.yml:0
flang/self/emit-c.flang:0                                         код 1
```

Ответ CompCert 3.18 на кириллическое имя — `invalid symbol '\'`. Снято
2026-10-11 на дереве 1149c78f7: те же четыре строки (номера строк сдвинулись),
`ccomp` ни в одном из трёх файлов; сам CompCert на этой машине не стоит, шаг 3
не мерен.

Кириллица в идентификаторах — расширение GCC и Clang; CompCert не читает ни
её, ни запись `\uXXXX`. Кроме того, ключи `-pedantic` и `-flto` из
напечатанного Makefile и `-flto=auto` из `.github/workflows/binary.yml` для
`ccomp` — ошибка «Unknown option», а без `-fstruct-passing` и `-flongdouble`
не собирается ни один файл.

## Что должно быть

`make CC=ccomp CFLAGS='<набор>'` собирает семя и любую напечатанную программу
без копий и правок вне дерева, и собранное отвечает так же, как собранное
`cc`. Набор ключей назван в шапке напечатанного Makefile:

```
-std=c99 -Wall -Werror -O2 -fstruct-passing -flongdouble
-Wno-c11-extensions -Wno-unknown-pragmas -Wno-literal-range
```

## Обходной путь

Скопировать напечатанное вне дерева, переименовать четыре имени латиницей и
подать ключи руками.

## Когда задача сделана

- Первая команда из шагов воспроизведения ничего не находит (код 1). Сегодня
  она находит четыре строки, и это все кириллические имена этих двух файлов:
  вне комментариев и строковых литералов в них встречаются ровно `измерено`,
  `конец`, `ведущий`, `поток`.
- `make -C bootstrap CC=ccomp CFLAGS='<набор>'` отвечает кодом 0.
- Отчёт `bootstrap/flang test docs/examples/rosetta --ledger` у сборки `ccomp`
  совпадает побайтно с отчётом сборки `cc`; это сравнение стоит работой CI.
- Тексты сообщений со словами «конец» и «поток» не изменились: переименованы
  только имена переменных.

## Где живёт правка

`flang/src/emit/c/flang_runtime.c` (имена «измерено», «конец», «ведущий»),
`flang/src/emit/c/flang_repl.c` (имя «поток» в `ast_pretty_to`),
`flang/self/emit-c.flang` (шапка напечатанного Makefile), новая работа в
`.github/workflows`. Правки в `flang/src/emit` и `flang/self` доезжают до
двоичного только пересборкой семени (bootstrap regeneration).

Ключ `-fstruct-passing` включает непроверенный проход CompCert: передача
`fl_value` по значению остаётся на доверии, пока печать в C передаёт структуры
по значению.

## Следующий шаг

`flang/src/emit/c/flang_runtime.c:745, 5306–5307` и `flang_repl.c:14822`: переименовать
четыре переменные латиницей (`measured`, `at_end`, `leading`, `stream`), не трогая
строки сообщений; затем шапка Makefile в `flang/self/emit-c.flang` с набором ключей
`ccomp`. Проба, которая краснеет сегодня: первая команда шагов воспроизведения находит
четыре строки, а должна отвечать кодом 1.
