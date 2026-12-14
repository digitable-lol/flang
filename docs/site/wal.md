# Write-ahead log

The directory `docs/examples/wal/` contains two programs. One builds and
parses a write-ahead log and recovers it after truncation. The other
appends a single record to the log.

The module `write-ahead-log.flang` parses records and computes the next
record number. The «Дописать в журнал» plan in `append-plan.flang` calls
these functions and requests two operations, «Прочитать файл» (read file)
and «Записать файл» (write file). Run `flang io` to execute these operations
on the host.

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
wal_dir=$(mktemp -d) &&
  cp docs/examples/wal/*.flang "$wal_dir/" &&
  touch "$wal_dir/журнал.wal" &&
  flang io "$wal_dir/append-plan.flang"
```

```
не доказано: утверждений 17: доказано 10, сетка 7, на веру 0 — запуск только по явному согласию: --trust
```

The `io` command exits with code 3 because seven postconditions have only
been tested. To run this example without checking proofs, use the following
command in the same shell.

```
flang io "$wal_dir/append-plan.flang" --trust
```

```
на веру: доказанность не считалась — запуск по ключу --trust
{"plan":"Дописать в журнал","result":1,"orders":2,"log":[{"поручение":{"variant":"Прочитать файл","fields":{"путь":"журнал.wal"}},"отклик":{"variant":"Прочитано","fields":{"содержимое":""}}},{"поручение":{"variant":"Записать файл","fields":{"путь":"журнал.wal","содержимое":"#1:13:выдача товара;"}},"отклик":{"variant":"Записано","fields":{"сколько":20}}}]}
```

In the JSON response, `result` is the new record number and `orders` is the
number of operations. The `log` field shows both steps. First the host read
an empty file, then it wrote 20 code points.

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

The compiler proves 10 of 17 postconditions. The independent checker replays
4 of those 10 proofs. Seven postconditions have only been tested, so
`check --proof` exits with code 3.

Four of the seven conditions describe recovery. After truncation, the reader
should retain all complete records before the first error.

| Function | What the examples check |
|---|---|
| «Прочитать журнал» | The consumed prefix is no longer than the input |
| «Прочитать журнал» | Serializing the records reproduces the consumed prefix exactly |
| «Прочитать журнал» | The prefix and the remainder together reproduce the input |
| «Остаток пуст для читателя» | The remainder does not start with a complete record |

Three more conditions concern the value of a digit, the minimum record length
and whether splitting a string preserves all characters. These also lack
proofs for arbitrary inputs. See [postcondition forms](what-the-kernel-accepts.html).

Termination is proved for every function in both modules. Induction on
a string establishes that its prefix and suffix are no longer than the
original. Induction on a list establishes that the maximum is at least the
initial value of the search.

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
