[Back to README](../../README.md) · [Documentation index](../README.md)

# Unicode text

String equality (`равен`) compares Unicode code points. The letter
`é` can be written as U+00E9 or as U+0065 followed by U+0301.
The two strings compare unequal. To compare them for canonical
equivalence, normalize both to NFC first.

The standard library supports normalization, grapheme segmentation,
case folding and byte decoding using Unicode 17.0.0 data.
Save the example as `text.flang`.

```flang
модуль «Unicode text»

использует «Unicode normalization»
использует «Unicode graphemes»
использует «Unicode case folding»
использует «Text decoding»

тотальная функция «Собрать»
  принимает текст: строка
  возвращает строка
  пример «буква и отдельное ударение становятся одной кодовой точкой»
    дано текст равно "é"
    ожидается "é"
  «NFC» от текст

тотальная функция «Знаков для глаза»
  принимает текст: строка
  возвращает число
  пример «е с ударением — один знак»
    дано текст равно "е́"
    ожидается 1
  «Длина в графемах» от текст

тотальная функция «Одно слово»
  принимает первое: строка, второе: строка
  возвращает признак
  пример «регистр и эсцет не мешают»
    дано первое равно "STRASSE"
    дано второе равно "straße"
    ожидается да
  «Равны без учёта регистра» от первое и второе

тотальная функция «Из КОИ-8»
  принимает байты: список числа
  возвращает «Итог раскодирования»
  пример «три байта — слово»
    дано байты равно [237, 201, 210]
    ожидается вариант «Раскодировано» с текст равным "Мир"
  «Раскодировать из» от "KOI8-R" и байты
```

```text
$ flang test text.flang
text.flang: примеров 191, прошло 191, не прошло 0
$ flang run text.flang --function '«Из КОИ-8»' --args '{"байты":[237,201,210]}'
доказано: утверждений 37
{"вариант":"Раскодировано","текст":"Мир"}
```

The test count includes the four examples in this file and the
examples from imported modules. The number of proved claims also
includes claims from those modules.

## Modules

| import | what it gives |
| --- | --- |
| `использует «Unicode normalization»` | «NFD», «NFC», «NFKD», «NFKC», «В NFC ли», «Равны канонически» |
| `использует «Unicode graphemes»` | «Графемы», «Длина в графемах» |
| `использует «Unicode case folding»` | «Свернуть регистр», «Равны без учёта регистра» |
| `использует «Text decoding»` | «Раскодировать из» |

## Decoding

The function «Раскодировать из» supports `UTF-8`, `UTF-16LE`, `UTF-16BE`, `UTF-16` (by the byte order mark;
big-endian without one), `UTF-32LE`, `UTF-32BE`, `UTF-32`, `CP1251` (also `windows-1251`),
`KOI8-R` and `Latin-1` (also `ISO-8859-1`).

On failure the function returns the variant `«Отказ раскодирования»`.
The `место` field gives the one-based index of the first invalid byte.
The `причина` field explains the error. In this example, 300 falls
outside the range 0–255.

```text
$ flang run text.flang --function '«Из КОИ-8»' --args '{"байты":[300]}'
доказано: утверждений 37
{"вариант":"Отказ раскодирования","место":1,"причина":"не байт: число вне 0…255 или дробное"}
```

## Table lookup

Table lookup is a binary search inside a page of 256 code points, a few dozen interpreter steps.
A text whose code points are all below U+0300 or ordinary Cyrillic letters is already in NFC and
is returned without a lookup.

The library is checked against the official Unicode 17.0.0 tests, `NormalizationTest.txt` and
`GraphemeBreakTest.txt`.
