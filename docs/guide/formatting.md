# How to bring a flang file to one shape

This page answers one question: what the flang formatter changes, when it refuses to
change anything, and how to run it. The formatter is written in flang and runs as a
project shortcut.

## What it changes

Only spellings the language already accepts and that are shorter:

| Before | After | Where |
|---|---|---|
| `«цена»` | `цена` | a parameter, `дано`, `пусть`, a record field, a pattern binder, a fold or filter binder, `голова` and `хвост` |
| `пустой список` | `[]` | wherever these words stand |

And the layout of rows:

- two spaces of indentation per level;
- one blank row between declarations, never two blank rows in a row;
- no spaces or tabs at the end of a row, one line end at the end of the file;
- a row longer than 120 characters is broken after a comma inside brackets or after
  `и` inside parentheses, and the continuation is indented by four more spaces. A row
  that cannot be broken this way (a long string literal) is left as it is and counted.

Nothing else is touched: the order of declarations, names and expressions stay as they
were.

## What keeps its guillemets

- The name of a declaration: a module, function, type, record, variant, example,
  postcondition, theorem, plan. It keeps them where it is used, too: `«К числу» от п`.
- A word that is a keyword in any surface of the language: `«тип»`, `«type»`, `«kaj»`.
  The lexer is asked in all four surfaces; there is no hand-made list.
- A local name equal to the name of a declaration in the same file.
- A name of several words.

## Example

`sum.flang` before the formatter:

```flang
модуль «Сумма длин»

тотальная функция «Сумма длин»
  принимает «слова»: список строки
  возвращает число
  пример «пусто»
    дано «слова» равно пустой список
    ожидается 0
  свёртка «слова» начиная с 0 как «итог» и «слово» → «итог» плюс (длина «слово»)
```

After:

```flang
модуль «Сумма длин»

тотальная функция «Сумма длин»
  принимает слова: список строки
  возвращает число
  пример «пусто»
    дано слова равно []
    ожидается 0
  свёртка слова начиная с 0 как итог и слово → итог плюс (длина слово)
```

## When it refuses

The new text is written only if the compiler sees the same program in it:

1. `flang ast` of both texts is equal once positions and the guillemet mark are removed;
2. `flang check --proof` gives the same exit code and the same lines of output;
3. the proof record differs only in the lines that bind it to the text (file name,
   number of rows and characters, fingerprints, row numbers);
4. a second run of the formatter over the new text changes nothing.

If this does not hold, it tries a smaller change: first it keeps `пустой список`, then
the guillemets of fields, then it changes only the layout. A file the lexer cannot read
or the parser cannot parse is left untouched and named.

`[]` in place of `пустой список` sometimes changes the proof record: the independent
check replays fewer steps. Such a file gets its names without guillemets and keeps
`пустой список`.

## How to run it

```bash
flang run-script fmt:check docs/examples/guide          # only say what would change
flang run-script fmt:check jobs=32 out=/tmp/fmt docs     # copies of the new texts go to /tmp/fmt
flang run-script fmt docs/examples/guide                # write
flang run-script fmt:probe                              # the table of cases
```

For each file it prints a line `status | file | what was done | seconds`, and at the
end a summary per directory. The statuses: `unchanged` — nothing to change, `differs` —
would change (with `fmt`, `formatted`), `refused` — left untouched, with the reason,
`failed` — the formatter ran out of time or memory.

The formatter is slow: a file of 660 rows takes about six minutes, the large files of
the compiler take longer. The key `jobs=N` runs N files at once.
