# Your first program

## Return “Hello, world!”

Open the example in the playground or [install flang](install.html) and save the code as `hello.flang`.

```flang
module «Hello»

function «World»
  returns string
  "Hello, world!"
```

```bash
flang run hello.flang --function World
```

```text title="Return value of World"
"Hello, world!"
```

A function needs a name, a return type and a body.
Here `«World»` is the name, `string` is the type and the last line is the whole body.
The function returns text. The `run` command displays it in quotes.

All three Russian forms, `возвращает строку`, `возвращает строка` and
`возвращает строки`, return a single string. For a list of strings,
use `список строки` in 0.9.9. The `dev` branch also accepts `список строк`.

`module «Hello»` names the module. You can omit it with `flang run`.
The playground uses it to recognize a complete program.

## Test one name

Let the function greet someone by name. Keep “Hello, world!” for the empty string `""`.
Save this version as `example.flang`.

```flang
module «Example»

function «Greet»
  accepts name: string
  returns string
  example «personal greeting»
    given name equals "Ada"
    expected "Hello, Ada!"
  if name equals ""
    then "Hello, world!"
    else join ["Hello, ", name, "!"] by ""
```

:::cost-hello

Use `accepts` when a function has parameters. Pass the string `"Leo"` to `name`.
The expression `join` combines three strings. The empty separator in `by ""` adds nothing between them.

```bash
flang run example.flang --function Greet --args '{"name":"Leo"}'
```

```text title="Return value for Leo"
"Hello, Leo!"
```

The optional `example` block adds a test. It specifies an input with `given` and an answer with `expected`.
For English summaries in the terminal, run `export FLANG_LANG=en`.

```bash
flang test example.flang
```

```text title="Test with the name Ada"
Examples passed   1/1   example.flang
```

Replace `then "Hello, world!"` with `then "Hello!"` and the test still passes.
The name Ada only exercises the `else` branch.

## Prove the result for every name

The keyword `total` asks the compiler to prove that the function always finishes.
`for all name ensures` introduces a postcondition, a rule the return value must satisfy
for every string `name`. Save this version as `proof.flang`.

```flang
module «Message»

total function «Greet»
  accepts name: string
  returns string
  for all name ensures «greeting text» if name equals ""
    then result equals "Hello, world!"
    else result equals (join ["Hello, ", name, "!"] by "")
  example «personal greeting»
    given name equals "Ada"
    expected "Hello, Ada!"
  if name equals ""
    then "Hello, world!"
    else join ["Hello, ", name, "!"] by ""
```

```bash
flang check proof.flang --proof --strict
```

```text title="The proof covers both cases, including the empty string"
postcondition «greeting text» of «Greet» — proved
```

For an empty string, the compiler compares the result with `"Hello, world!"`.
In the other branch it checks the expression with `name` as a variable. It needn’t try every name.

`--proof` shows the verdict for each claim.
`--strict` requires at least one postcondition and a proof for every postcondition.
You can remove the entire `example` block and the proof still holds.

### See the difference

At the end of `proof.flang`, replace `then "Hello, world!"` with `then "Hello!"`.
Leave the postcondition unchanged.

```bash
flang test proof.flang
flang check proof.flang --proof --strict
```

```text title="Excerpt from the report after the edit"
  Proved                 0/1
  Examples only          1
```

The test for Ada passed. With an empty name the function now returns `"Hello!"`,
but the postcondition requires `"Hello, world!"`.
Restore `then "Hello, world!"` and check again.

In [Your first proof](first-proof.html) you’ll restrict the inputs with a precondition.
[Code generation](emit-walkthrough.html) supports {{цели.поАнглийски}} languages — {{цели.список}}.
