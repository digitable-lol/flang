# Processes, supervision, distribution

Each process has private state and a mailbox. It handles one message at a
time. The handler is a pure function that returns updated state and a list
of actions. The scheduler performs these actions, which can include sending
messages and stopping a process. A supervisor can restart a failed process.

The example in `flang/concurrency/examples/supervision.flang` uses two
processes and one supervisor. The table maps the declarations in that
example to their closest Erlang/OTP equivalents.

| In flang | Erlang/OTP |
| --- | --- |
| `процесс` | a `gen_server` |
| `состояние`, `начинает с` | the state and `init/1` |
| `обрабатывает` | `handle_cast/2` |
| the action `отправить` | `gen_server:cast/2` |
| `надзор` | a supervisor |
| `стратегия «перезапустить»` | a restart strategy |
| `порог отказов N за M миллисекунд` | `intensity` and `period` |

## Declare a process

```flang
процесс «Работник»
  состояние «Счёт»
  начинает с «нулевой счёт»
  принимает «Задача»
  обрабатывает «шаг работника»
```

| Line | What it names |
| --- | --- |
| `состояние` | the type of the state |
| `начинает с` | a function with no arguments that returns the initial state |
| `принимает` | the type of incoming messages, usually an enum |
| `обрабатывает` | the handler |

## Write the handler

The handler receives the current state and one message. It returns a
record with the new state and a list of actions. Declare the result type
with these two fields.

```flang
объект «Отклик работника»
  «состояние»: «Счёт»
  «действия»: список «Действие»
```

The built-in action type `«Действие»` is available in modules that declare
a process. Here the worker increments a counter and sends the new value to
the recorder. The other two commands stop the worker. This excerpt from
`supervision.flang` omits the postcondition and the unit test.

```flang
тотальная функция «шаг работника»
  принимает счёт: «Счёт», сообщение: «Задача»
  возвращает «Отклик работника»
  разбор сообщение
    случай вариант «прибавить» с «сколько» как сколько
      пусть новое равно (запись «Счёт» с «всего» равным (счёт.«всего» плюс сколько))
      пусть отметка равно (вариант «отправить» с «кому» равным "Учётчик" и «что» равным (вариант «записать» с «текст» равным (к строке новое.«всего»)))
      запись «Отклик работника» с «состояние» равным новое и «действия» равным [отметка]
    случай вариант «подавиться» с «почему» как почему
      запись «Отклик работника» с «состояние» равным счёт и «действия» равным [
        (вариант «остановить» с «почему» равным почему)]
    случай вариант «закончить»
      запись «Отклик работника» с «состояние» равным счёт и «действия» равным [
        (вариант «остановить» с «почему» равным "норма")]
```

The compiler checks termination for handlers marked `тотальная`. For
other handlers, specify a step budget after the function name, as in
`обрабатывает «разобрать пакет» с запасом 2000 витков`.
Exhausting that budget fails the process with `FLANG_BUDGET_EXHAUSTED`.
Put the process under supervision. See
`flang/concurrency/examples/budget.flang`.

## Send a message

To send a message, put the action `отправить` (send) into the returned list:

```flang
пусть отметка равно (вариант «отправить» с «кому» равным "Учётчик"
                     и «что» равным (вариант «записать» с «текст» равным "3"))
запись «Отклик работника» с «состояние» равным новое и «действия» равным [отметка]
```

`«кому»` (to) is the name of the recipient process; `«что»` (what) is the
message. Write the name as a string literal. Then the compiler checks it: a
literal name of an undeclared process is the error `FLANG_UNKNOWN_PROCESS`, and
the message must be a value of the type the recipient `принимает`. A name
computed at run time is accepted, but the compiler cannot check it.

Other actions: `породить` (spawn) starts a new process of a declared kind under
a name you choose, with its first message; `отложить` (defer) puts the current
message back at the end of the mailbox; `через N отправить` sends after a
timer.

## Stop

Stopping is an action too:

```flang
вариант «остановить» с «почему» равным "норма"
```

The reason `"норма"` (normal) means the work is done, and the supervisor is not
involved. Any other reason is a failure, and the supervisor decides what to do.

## Put a supervisor over it

```flang
надзор «Цех»
  процесс «Работник» стратегия «перезапустить»
  порог отказов 2 за 5000 миллисекунд иначе «остановить»
```

| Strategy | What happens to the failed process |
| --- | --- |
| `«перезапустить»` (restart) | it starts again with the initial state |
| `«остановить»` (stop) | it no longer runs |
| `«передать выше»` (escalate) | the supervisor above decides |

The supervisor counts failures in a sliding window. Here the worker can
restart twice within 5,000 milliseconds. A third failure in the same window
triggers the fallback strategy after `иначе`, which stops the worker.
Test scenarios use virtual time.

A supervisor can supervise another supervisor.

```flang
надзор «Цех»
  процесс «Счётчик» стратегия «перезапустить»
  надзор «Связь» стратегия «передать выше»
  порог отказов 1 за 5000 миллисекунд иначе «передать выше»
```

A restart sets the state back to the initial value. States are immutable, so a
failed handler cannot leave a half-applied change behind.

```mermaid What happens when a process fails
flowchart TD
  A[process returned «остановить»] --> B{reason is «норма»?}
  B -->|yes| C([work done, supervisor not woken])
  B -->|no| D[failure, supervisor woken]
  D --> E{failure threshold spent?}
  E -->|no| F[strategy of the process]
  E -->|yes| G[fallback strategy of the threshold]
  F --> H([restart: state is the initial value])
  F --> I([stop: the process no longer runs])
  F --> J[escalate: the supervisor above decides]
  class D otkaz
  class C vyvod
  class H vyvod
```

## Limit the mailbox (back pressure)

By default a mailbox is unbounded. To bound it, give the size after
`принимает`:

```flang
процесс «Сток»
  состояние «Счёт»
  начинает с «нуль»
  принимает «Тик» с ящиком 4 сообщений
  обрабатывает «глотать»
```

When the mailbox is full, the **sender** fails with `FLANG_MAILBOX_FULL`, and
its supervisor decides what to do. So a process that sends to a bounded mailbox
needs a supervisor. The full example is
`flang/concurrency/examples/backpressure.flang`. A bounded mailbox cannot be
generated into Elixir: a BEAM mailbox is unbounded, and `flang emit --target
elixir` refuses such a program with code 1.

## Check the program

Run each command separately from the repository root.

```sh
flang check flang/concurrency/examples/supervision.flang
flang test flang/concurrency/examples/supervision.flang
```

For this file, `check` exits with **2** for a partial check. The compiler
checks message types and literal process names. It cannot determine every
possible failure in a total handler or resolve a recipient name computed
at run time.

`test` runs two function examples and three `прогон` scenarios. It reports
five passing tests and exits with **0**. In the first scenario the worker
adds 4, notifies the recorder and fails. After the restart the worker's
counter is back at 0. The recorder still has the entry `"4"`.

To see a test fail, make a copy of the file and change the worker's expected
counter in the first scenario from 0 to 4. The command `flang test` exits
with **1** and reports the scenario, seed, actual state and expected state.
A scenario with `семя от 1 до 1000` runs once for each seed in that range.

## Which targets run processes

| Target | Processes and supervision |
| --- | --- |
| `c`, `elixir`, `js`, `ts` | the code is generated together with a scheduler |
| `cpp`, `csharp`, `go`, `java`, `python`, `rust` | `flang emit` fails with exit code 1: the target has no scheduler |

Run `flang test` to check the scenarios before generating code. To verify
a specific target, build and run the generated program. Support for actions
and mailbox limits varies by target.

## Nodes

A node is a separate running program that runs some of the declared
processes. The program text is the same on every node; which process runs on
which node is described in a separate file:

```json
{
  "программа": "flang/concurrency/examples/distributed.flang",
  "узлы": {
    "счёт": { "слушать": "127.0.0.1:0", "процессы": ["Счётчик"],
              "звонить": { "учёт": "127.0.0.1:0" } },
    "учёт": { "слушать": "127.0.0.1:0", "процессы": ["Учётчик"] }
  }
}
```

The compiler does not read this file yet: `flang check` rejects the key
`--размещение` with exit code 2 as unknown. The format is described in
`docs/flang/concurrency/DISTRIBUTED.md`.

## Next

- [Databases](database.html) — how a program exchanges data with a database.
- [Embedding flang](embedding.html) — how to put the generated C or Elixir into
  your program.
