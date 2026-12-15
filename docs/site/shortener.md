# The link shortener: a service and a client

The service in `docs/examples/web/shortener/` creates short links and
counts visits. To try a single request, use the file-based plan. For
multiple requests, start the HTTP server with a log on disk.

The browser client in `docs/examples/web/shortener-client/` is a separate
example. Its tests run offline. The supplied configuration serves the client
and the API on different ports. Requests from the client page to the API
will fail in this configuration.

## The files of the service

| file | what is in it |
|---|---|
| `store.flang` | the store: codes, addresses, the visit counter |
| `service.flang` | routes, request parsing, building the response, the postconditions |
| `plan.flang` | a plan: one request from a file, the response into a file |
| `plan-network.flang` | a plan: the service on the socket `127.0.0.1:39281` |
| `plan-durable.flang` | a plan: the service on the socket `127.0.0.1:39283` with a log on disk |
| `server.flang` | the same service as three processes under a supervisor |
| `server-network.flang` | the same processes on top of the network plan |
| `handler-without-budget.flang` | a deliberately wrong program: `check` rejects it |

HTTP is parsed by the library `flang/stdlib/http.flang`.

## What the service answers

| method | path | response |
|---|---|---|
| GET | `/здоровье` (health) | 200 `живой` (alive) |
| GET | `/ссылки` (links) | 200, a line per link: code, address, number of visits |
| POST | `/ссылки` | 201 and the code; body `адрес=…` (address) and an optional `код=…` (code) |
| GET | `/с/{code}` | 301 and `Location`; the visit is counted |
| DELETE | `/ссылки/{code}` | 204 |

Errors: 400 — bad request, 404 — no such path or code, 405 — wrong method for a
known path, 409 — the code is taken, 413 — the body is longer than 2048, 422 —
the address is neither http nor https, 431 — the headers are too large.

## How to run

The examples written inside the functions:

```
flang test docs/examples/web/shortener/server.flang
```

```
docs/examples/web/shortener/server.flang: примеров 334, прошло 334, не прошло 0
```

The count includes examples from imported modules.

### One request through files

The plan `plan.flang` reads a request from `mail/request.txt` and writes the
response to `mail/response.txt`:

```
flang io docs/examples/web/shortener/plan.flang --in-dir --trust
```

```
на веру: доказанность не считалась — запуск по ключу --trust
{"plan":"Обслужить через файлы","result":86,"orders":2,"log":[…]}
```

The first line is a warning: the plan was run without checking the proofs. In
the second, `orders` is the number of effects carried out: read a file and
write a file. After the run the response file holds:

```
HTTP/1.1 201 Created
Content-Type: text/plain; charset=utf-8
Content-Length: 3

к1
```

The `--in-dir` option restricts file operations to the program directory.
Without `--trust`, `flang io` exits with code 3. Of 163 postconditions across
all imported modules and the program itself, 93 are proved, 68 tested only
and 2 accepted without proof. With `--trust`, the command executes the plan
without checking proofs.

### The service with a log, on a socket

`plan-durable.flang` listens on `127.0.0.1:39283`. Before answering each
state-changing request it appends the request to the file `служба.wal` next to
the program. The log appears in the example directory. To avoid writing into
the clone of the repository, copy `docs/examples/web/shortener/`,
`docs/examples/wal/` and `flang/stdlib/` to a separate directory with the same
relative paths.

```
cd docs/examples/web/shortener
flang io plan-durable.flang --in-dir --trust --max-orders 100000 &
```

A request without a body can be sent with `curl`:

```
$ curl -i http://127.0.0.1:39283/здоровье
HTTP/1.1 200 OK
Content-Type: text/plain; charset=utf-8
Content-Length: 10

живой
```

A request with a body cannot: the service counts the `Content-Length` of an
incoming request in characters, while `curl` and a browser count bytes (see
"What the service cannot do"). Below, the requests are sent into the socket as
they are, with the length in characters:

```
POST /ссылки HTTP/1.1
Host: x
Content-Length: 23

адрес=https://пример.рф
```

```
HTTP/1.1 201 Created
Content-Type: text/plain; charset=utf-8
Content-Length: 3

к1
```

Two visits to `GET /с/к1` give two responses:

```
HTTP/1.1 301 Moved Permanently
Content-Type: text/plain; charset=utf-8
Location: https://пример.рф
Content-Length: 0
```

After them, `GET /ссылки`:

```
HTTP/1.1 200 OK
Content-Type: text/plain; charset=utf-8
Content-Length: 32

к1	https://пример.рф	2
```

Now stop the service (`kill` its process id) and start it with the same
command. `GET /ссылки` answers the same: the link and the counter 2 are
restored from the log. The log holds the requests themselves, one record per
state-changing request:

```
#1:77:POST /ссылки HTTP/1.1
Host: x
Content-Length: 23

адрес=https://пример.рф;#2:31:GET /с/к1 HTTP/1.1
Host: x

;#3:31:GET /с/к1 HTTP/1.1
Host: x

;
```

Recovery is handling the log records again, in order. This works because the
handler always terminates and does no input or output: the same request on the
same store gives the same response. The log format is described on
[Write-ahead log](wal.html).

If the log did not accept a record, the plan answers 503 and keeps the previous
store: a 201, 204 or 301 response is built only in the branch where the host
replied «Записано» (written). This is visible in the function «После записи в
журнал» and its examples. It was not checked by a run with a failing disk.

## What is proved

```
flang check docs/examples/web/shortener/service.flang --proof
```

The compiler proves termination for all 28 functions in the service module.
It proves five of the eight postconditions. The other three have only been
tested, so `check --proof` exits with code 3. The independent checker does
not replay proofs for this module with imports.

| Result | Condition |
|---|---|
| Proved | The status code belongs to the declared set |
| Proved | The reason phrase is nonempty |
| Proved | The outcome and status code agree on success |
| Proved | Encoding a character takes one to four octets |
| Proved | The response starts with the version, status code and reason phrase |
| Tests only | The truncated text stays within the limit |
| Tests only | The response body stays within the declared limit |
| Tests only | The response specifies the body length in octets |

The first three proofs cover all ten variants of «Исход» (outcome).

The other files:

| file | functions | termination proved | postconditions | proved | replayed by the independent check |
|---|---:|---:|---:|---:|---:|
| `store.flang` | 12 | 12 | 1 | 1 | 1 |
| `server.flang` | 7 | 5 | 0 | — | — |
| `shortener-client/client.flang` | 32 | 32 | 43 | 43 | 32 |

The report counts only the postconditions of the file itself, without the
imported modules.

What this does not prove:

- that the service answers HTTP correctly: there are eight postconditions, and
  they are about codes, lengths and the start of the response. Routes and
  request parsing are checked by examples;
- that the service ever stops: every step of the plan terminates, while the
  loop that accepts connections runs until the process is stopped.

### A handler without a step limit

The handler of a process must either be marked `тотальная` (total), or the
process must name a step limit with the line `с запасом N витков`.
`handler-without-budget.flang` does neither:

```
flang check docs/examples/web/shortener/handler-without-budget.flang
```

```
FLANG_HANDLER_NOT_TOTAL в файле docs/examples/web/shortener/handler-without-budget.flang, строка 13, столбец 1: обработчик «шаг разбора» процесса «Разборщик» не помечен тотальным, и запаса витков процесс не называет: строки «с запасом N витков» нет. Оборвать такой пробег планировщику нечем
```

The error says that the scheduler has no way to stop such a handler. The second
error is `FLANG_UNCOVERED_FAILURE`: a process with such a handler is not under
a supervisor. The exit code is 1.

## What the service cannot do

- **The length of an incoming body is counted in characters, not bytes.** The
  body `адрес=https://пример.рф` is 23 characters and 36 bytes. `curl
  --data-binary` says 36, the service waits for 13 more characters and does not
  answer. The body length in a response is written in bytes.
- **One connection is one exchange.** There is no keep-alive; a second client
  waits until the first is served.
- **There are no CORS headers, and `OPTIONS` gets 405.** A page from another
  origin cannot call the service from a browser.
- **`Location` holds the address as it is**; Cyrillic is not encoded.
- **The port and the log name are written into the program** (`39283`,
  `служба.wal`).
- **The log is never compacted:** every state-changing request stays in it for
  good, and recovery repeats the whole history.
- **Durability is not provided.** The plan rewrites the log file as a whole,
  and «Записано» means only that the system accepted the write. A record has no
  checksum.

The service also understands Cyrillic paths in encoded form:
`GET /%D1%81%D1%81%D1%8B%D0%BB%D0%BA%D0%B8` answers the same as `GET /ссылки`.

## The client in a tab

`client.flang` is the whole application: 32 functions and 51 examples. The
state is one record, «Стойка», with five fields. The handler is pure: for a
reply from the host it returns the new state and the next effect — «Показать»
(show), «Ждать событие» (wait for an event) or «Запросить» (request). So all
the examples run without a browser and without a network:

```
flang test docs/examples/web/shortener-client/client.flang
```

```
docs/examples/web/shortener-client/client.flang: примеров 51, прошло 51, не прошло 0
```

`flang check --proof` on the client: termination of all 32 functions is proved;
there are 43 postconditions and all 43 are proved. The independent check
replayed 32 proofs out of 43; the other 11 are accepted from the kernel without
re-checking.

The page is served by a stand, also written in flang. Run the commands from the
root of the clone of the repository:

```
sh docs/examples/web/build.sh
flang io docs/examples/web/stand.flang --max-orders 100000 --trust
```

`build.sh` translates `client.flang` into JavaScript next to the page; the
stand listens on `127.0.0.1:8908`. The page is
`http://127.0.0.1:8908/docs/examples/web/shortener-client/index.html`.

**The client is not connected to the service.** It requests `/ссылки` from the
address it was loaded from, that is, from the stand, and the stand answers 404
on that path. The service listens on another port, and calling it from the page
is prevented by what is listed above: no CORS, body length in characters.

One more limitation: the effect «Показать» writes text to the screen, but the
program cannot write into an input field. After «очистить» (clear) the program
considers the field empty, while the field still shows the old text.

## Next

- [Write-ahead log](wal.html) — the log format and what is proved about it.
- [An application in the browser](browser-app.html) — an application built the same way, but without calling a service.
- [Where flang ends and the host begins](host-boundary.html) — what the program does and what `flang io` does.
