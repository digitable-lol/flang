# Write-ahead log

This page shows the example in `docs/examples/wal/`: how to run it, what it
prints and what is proved about it. The directory holds two programs. The first
parses, builds and recovers a write-ahead log after truncation. The second is a
plan that appends one record to the log.

The programs themselves do not write to disk. The plan returns effects —
commands for the host, «Прочитать файл» (read file) and «Записать файл» (write
file) — and `flang io` carries them out.

## What is in the directory

There are 2 `.flang` files: <!-- СНЯТО 2026-09-08 файлов docs/examples/wal/*.flang = 2 -->

| file | what it is | lines |
|---|---|---:|
| `docs/examples/wal/write-ahead-log.flang` | module «Write ahead log»: the record format, character-by-character parsing, building a record as a string, recovery up to the last whole record, the next number | 590 <!-- СНЯТО 2026-10-01 строк docs/examples/wal/write-ahead-log.flang = 590 --> |
| `docs/examples/wal/append-plan.flang` | module «Append plan»: the plan «Дописать в журнал» — read the file, append a record, confirm with its number. Uses the first module | 95 <!-- СНЯТО 2026-09-08 строк docs/examples/wal/append-plan.flang = 95 --> |

The two files together have 110 examples <!-- СНЯТО 2026-09-08 примеров-в docs/examples/wal/*.flang = 110 -->;
they are written inside the functions.

## Record format

```
#<номер>:<длина>:<тело>;
```

* `<номер>` (number) and `<длина>` (length) are decimal numbers: one to fifteen
  digits, no leading zero (zero is written only as `0`). The rule is the
  function «Канон числа».
* `<длина>` is the number of code points in the body, not bytes.
* `<тело>` (body) is exactly that many code points, any of them: `#`, `:`, `;`
  and line breaks are part of the body like any letter.
* A log is records back to back, with no separators between them.

A record is built as a string by «Напечатать запись». The log is read one
character at a time by «Шаг чтения» — a state machine with the states «Между
записями», «Читаем номер», «Читаем длину», «Читаем тело», «Ждём метку конца»
and «Сбились». There is no way out of «Сбились»: everything after the first
damaged frame is discarded, and the records read before it are kept.

The length comes before the body because the body may contain the same
characters as the frame. Reading by separators goes wrong on such a body;
reading by length does not. The end mark `;` is still needed: without it a
record with an understated length would be read as whole, and the tail of its
body as the start of the next record.

## How to run

The examples:

```
flang test docs/examples/wal/write-ahead-log.flang
flang test docs/examples/wal/append-plan.flang
```

```
docs/examples/wal/write-ahead-log.flang: примеров 98, прошло 98, не прошло 0
docs/examples/wal/append-plan.flang: примеров 110, прошло 110, не прошло 0
```

That is 98 examples, 98 passed, and 110 of 110. The second run also counts the
examples of the module it uses: the plan has 12 of its own.

The plan is run by `flang io`. It looks for the file `журнал.wal` in the
directory of the program, and the file must exist. To avoid writing into the
clone of the repository, copy the programs to a separate directory:

```
mkdir -p /tmp/wal && cp docs/examples/wal/*.flang /tmp/wal/ && : > /tmp/wal/журнал.wal
flang io /tmp/wal/append-plan.flang
```

```
не доказано: утверждений 17: доказано 10, сетка 7, на веру 0 — запуск только по явному согласию: --trust
```

The exit code is 3. The line says: of 17 postconditions 10 are proved and 7 are
checked on tests only («сетка»). `flang io` does not run such a plan until you
consent with the `--trust` flag:

```
flang io /tmp/wal/append-plan.flang --trust
```

```
на веру: доказанность не считалась — запуск по ключу --trust
{"plan":"Дописать в журнал","result":1,"orders":2,"log":[{"поручение":{"variant":"Прочитать файл","fields":{"путь":"журнал.wal"}},"отклик":{"variant":"Прочитано","fields":{"содержимое":""}}},{"поручение":{"variant":"Записать файл","fields":{"путь":"журнал.wal","содержимое":"#1:13:выдача товара;"}},"отклик":{"variant":"Записано","fields":{"сколько":20}}}]}
```

The first line is a warning: the plan was run without checking the proofs. The
second is the result as JSON. `result` is the number of the appended record,
`orders` the number of effects. In `log` each effect is called «поручение» and
the host's reply «отклик»: the file was read empty, then written, 20 code
points.

Every run appends one record with the body «выдача товара» and the next number.
After two runs the file holds:

```
#1:13:выдача товара;#2:13:выдача товара;
```

A record with a damaged frame at the end of the file is dropped. If the scrap
`#3:5:обрыв`, with no end mark, is appended to that file, the next run leaves:

```
#1:13:выдача товара;#2:13:выдача товара;#3:13:выдача товара;
```

Without the log file the plan stops at its first effect; the exit code is 1:

```
{"error":"файл не прочитан: No such file or directory","diagnostics":[{"code":"FLANG_IO_READ","message":"файл не прочитан: No such file or directory","severity":"error","span":{"line":92,"column":1}}]}
```

## What is proved and what is not

```
flang check docs/examples/wal/write-ahead-log.flang --proof
```

The first and the last line of the report:

```
docs/examples/wal/write-ahead-log.flang: доказано не всё — доказано 10, проверено только на тестах 7, не доказано 0, ложно 0 (постусловий и утверждений 17); независимая проверка повторила 4 из 10 — код возврата 3
…
итог: постусловий и утверждений 17 — доказано 10, проверено только на тестах 7, не доказано 0
```

Of 17 postconditions 10 are proved, 7 are checked on tests only, none is
unproved or false; the independent check replayed 4 of the 10 proofs. The exit
code is 3 because of the seven checked on tests only. Between these two lines
the report names each of the seven and the number of examples it was checked
on. `flang check` without `--proof` shows the same three numbers on the same
file, says "no remarks" and returns 0. `append-plan.flang` has no
postconditions of its own; termination of its six functions is proved.

The main statement about reading: a log truncated at any character is read up
to the last whole record and no further. It is written as four postconditions:

| postcondition | function | `--proof` result |
|---|---|---|
| «съедено не больше, чем подано» | «Прочитать журнал» | tests only |
| «съеденное — это ровно печать прочитанного, знак в знак» | «Прочитать журнал» | tests only |
| «съеденное и остаток дают вход, ни знаком больше и ни знаком меньше» | «Прочитать журнал» | tests only |
| «в остатке целой записи с начала нет» | «Остаток пуст для читателя» | tests only |

"Tests only" means: the postcondition is checked on the function's examples,
and there is no proof of it for all inputs. These four relate the result of a
fold over the whole input string to the string itself; the proof kernel has no
rule of that shape. What the kernel proves and what it does not is described on
[which postconditions are proved](what-the-kernel-accepts.html).

Three more postconditions are checked on tests only: «цифра не больше девяти»
(«Цифра числом»), «печать не короче шести знаков» («Напечатать запись») and
«разрез не теряет и не добавляет ни знака» («Разрез сходится»).

For all inputs the kernel proved:

* termination of every function in both modules, with no checks at run time;
* by induction over the string — «начало не длиннее целого» («Начало строки»)
  and «хвост не длиннее целого» («Хвост строки»); by induction over the list —
  «наибольший не меньше начала поиска» («Наибольший номер»);
* directly from the function body — the postconditions of «Идём дальше»,
  «Сбиться», «Закрыть запись», «Обратный порядок», «Сколько записей»,
  «Следующий номер».

The module has no postconditions stated without proof.

The independent check (the `checker` program) replayed 4 proofs out of 10. The
other 6 are accepted from the kernel without re-checking.

Confirmation of the write in the plan is not proved; it is visible by reading
the module and its examples. The variant «Конец работы» is built in one place
of the module «Append plan» — the «Записано» branch of «После записи журнала».
Any other host reply gives «Провал»: «Сбой» with its own code, anything else
with the code `FLANG_IO_ORDER`.

## What the program does not provide

* **Durability.** The program does not see flushing to disk, the disk cache or
  the controller's write ordering. The reply «Записано» means only that the
  host reported a write.
* **Appending to the end of the file.** There is no such effect: the plan
  rewrites the file as a whole — the whole records and the new one.
* **Body integrity.** A record has no checksum; a flipped bit in the middle of
  the body does not damage the frame. Only frame damage and truncation are
  detected.
* **Byte length.** The length is counted in code points: the host passes the
  program an already decoded string.
* **Order of records on disk.** The next number is the largest one read plus
  one. That the records lie in the file in number order is not checked.
* **Unique numbers past the largest one.** Having reached the largest
  fifteen-digit number, «Следующий номер» stops growing.
* **Concurrent access.** Two writers to one log are not supported.
* **Creating the log.** The plan does not create a missing file; it answers
  «Провал».

## Nearby

* [What is proved and what is not](what-is-proved.html)
* [Which postconditions are proved](what-the-kernel-accepts.html)
* [Where flang ends and the host begins](host-boundary.html)
