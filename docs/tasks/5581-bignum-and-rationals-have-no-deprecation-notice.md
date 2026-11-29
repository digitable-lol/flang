---
номер: 5581
заголовок: Модули «Bignum» и «Rationals» не помечены устаревшими, хотя после 0.9.0 встроенные «целое» и «дробное» делают то же и доказуемо
статус: свободна
приоритет: P3
исполнитель: —
ветка: —
команда: любая
карта: Куда идём
рядом: 2577, 1503, 4706, 4588, 7080, 2400
нужность: два способа посчитать точную дробь, из которых один недоказуем, путают того, кто выбирает
---

# 5581. «Bignum» и «Rationals» не помечены устаревшими

Решение: [ADR-0276](../adr/0276-numbers-are-exact-by-default-and-floating-point-is-an-explicit-word.md),
принято 29 ноября 2026; §3 (раздел «Дроби, которые хранят знак…»: законы над «Rationals» — «доказано
0, проверено только на тестах 7»), §11 решение 9 («модули уходят под устаревание после смены
смысла»). Порядок устаревания — [ADR-0242](../adr/0242-the-compatibility-promise-what-1-0-freezes-and-how-deprecation-is-announced.md)
§3 вопрос 1 (библиотека вне заморозки 1.0, но под двухшаговым устареванием — предложено).

## Что сегодня

Дерево `dev` `428a56378`, 29 ноября 2026:

```
$ wc -l flang/stdlib/bignum.flang flang/stdlib/rationals.flang
  800 flang/stdlib/bignum.flang
  255 flang/stdlib/rationals.flang
$ grep -rlE '«(Rationals|Bignum)»' --include='*.flang' flang docs
docs/examples/numbers/rational-laws.flang
flang/proof/probes/profile/programs/half.flang
flang/stdlib/bignum.flang
flang/stdlib/rationals.flang
$ bootstrap/flang check docs/examples/numbers/rational-laws.flang --proof
итог: постусловий и утверждений 7 — доказано 0, проверено только на тестах 7, не доказано 0   код 3, 22,5 с
```

Модули входят в профиль `profile.mathematician` (`flang/stdlib/profiles.flangrc`, строка 1) и
названы в `docs/number-kinds.md`, `docs/DESCRIPTION.md`, `docs/site/library-status.tsv`,
`docs/site/library-examples.tsv`.

## Что должно быть

1. **Выпуск после смены смысла (0.9.z).** Ввоз `использует «Bignum»` или `«Rationals»` даёт
   предупреждение об устаревании тем же кодом, что и задача 4290, с советом: «целое без потолка —
   `целое`; дробь — `дробное`». Код возврата не меняется.
2. `docs/examples/numbers/rational-laws.flang` переписан на `дробное`: семь законов — «доказано»
   (после задачи 4706), а не «проверено только на тестах».
3. `flang/proof/probes/profile/programs/half.flang` — на `дробное`; профиль `mathematician` теряет
   оба имени в следующем шаге устаревания.
4. `docs/site/library-status.tsv` помечает оба модуля устаревшими; страницы библиотеки говорят,
   чем их заменить.
5. **Следующий минорный выпуск** — модули уходят из `flang/stdlib`; задачи 7080 и 2400, которые
   держатся на «Rationals», пересматриваются (закрыть как `dropped` или перевести на `дробное`).

## Обходной путь

Не нужен: модули работают до удаления.

## Когда задача сделана

```sh
bootstrap/flang check flang/proof/probes/profile/programs/half.flang; echo $?   # предупреждение об устаревании, код 0
bootstrap/flang check docs/examples/numbers/rational-laws.flang --proof; echo $?   # доказано 7, код 0
grep -c 'Bignum\|Rationals' flang/stdlib/profiles.flangrc                          # 0 на втором шаге
```

## Где живёт правка

`flang/self/` (предупреждение при ввозе — где разрешается `использует`), `flang/stdlib/`,
`docs/examples/numbers/`, `flang/proof/probes/profile/`, `docs/site/library-*.tsv`. Шаг 1 требует
пересборки. Зависит от 2577, 4588, 4706, 4290.
