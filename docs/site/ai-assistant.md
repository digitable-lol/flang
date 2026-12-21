# For LLMs

Give your assistant the flang conventions, relevant reference material and
access to a local compiler so it can check its own code.

| Step | Resource |
| --- | --- |
| Give the agent instructions | [SKILL.md](https://digitable-lol.github.io/flang/skills/flang/SKILL.md) describes the workflow. |
| Look up a construct | [llms.txt](https://digitable-lol.github.io/flang/llms.txt) lists the pages. [llms-full.txt](https://digitable-lol.github.io/flang/llms-full.txt) has syntax and examples in one file. |
| Find sources | [Search the documentation and category theory](#search-the-documentation-and-category-theory) for text and links. |
| Check the program | Use [MCP](#connect-mcp) to call `flang_check` for the whole program and `flang_prove` for one claim. |

## Connect MCP

[Install flang](install.html). If your client supports `mcpServers`, add this
entry to its configuration and restart the client.

```json
{
  "mcpServers": {
    "flang": {
      "command": "flang",
      "args": ["--mcp-mode"]
    }
  }
}
```

Running `flang --mcp-mode` starts a server that waits for JSON-RPC on standard input.
A blank terminal is normal until the first request arrives.
If the client cannot find `flang`, use the absolute path from `command -v flang` as `command`.
Set the working directory to the directory containing the program. The server resolves relative imports from there.

| Tool | Arguments | Result |
| --- | --- | --- |
| `flang_check` | `source` holds the entire program | Diagnostics for syntax, types, termination and examples, or a proof report |
| `flang_prove` | `source` and `claim`, the name of a claim without quotation marks | A verdict for the named claim or a reason for rejection |

The server accepts one JSON object per line. After `initialize`, send
`notifications/initialized`, then `tools/list` to see the tool schemas.
To run programs or execute I/O plans, use the [command line](cli.html).

## Check one claim

Save this program as `discount.flang`. A shop caps discounts at 30 percent.

```flang
module «Checkout»

total function «Discount»
  accepts request: nat
  returns nat
  for all request ensures «cap» result is at most 30
  example «over the cap»
    given request equals 40
    expected 30
  if request is greater than 30 then 30 else request
```

Pass `cap` as the value of `claim`. In a terminal, use [jq](https://jqlang.org/) to build the request.

```bash
jq -cn --rawfile source discount.flang '
  {"jsonrpc":"2.0","id":1,"method":"initialize","params":{}},
  {"jsonrpc":"2.0","method":"notifications/initialized"},
  {"jsonrpc":"2.0","id":2,"method":"tools/call","params":{
    "name":"flang_prove","arguments":{"source":$source,"claim":"cap"}
  }}' | flang --mcp-mode | jq -r 'select(.id==2) | .error.message // .result.content[0].text'
```

Find the line containing `cap` in the response. The kernel proves the upper bound by
considering both branches. A request over 30 gives 30. Otherwise the request already
fits under the cap.

**What did we miss?** Replace the last line with `30`. Both the claim and the example
still pass, yet a customer asking for a 5 percent discount gets 30 percent.
Add an example with input 5 and expected result 5. To cover every request up to 30,
write another postcondition.

### Read the response

- Look for the named claim in `result.content[0].text`. The opening lines describe all possible verdicts. The server may respond in Russian.
- Record any assumptions behind a conditional proof. A grid verdict (`сетка`) covers a finite set of inputs.
- For `FLANG_EXAMPLE`, inspect the input and the expected value. For `FLANG_IMPORT_NOT_FOUND`, check the working directory. See the [diagnostic codes](diagnostics.html).
- A JSON-RPC response can contain program errors in the text. There is no `isError` flag. For request errors, look at `error`. Code `-32601` means an unknown method and `-32602` indicates an unknown tool or bad arguments.

For independent verification, run this command in the directory containing the file.

```bash
flang check discount.flang --proof --strict --independent
```

On flang 0.9.8 the kernel proved the bound, but the independent checker could not replay
the proof and the command returned 3. In the [Russian version](https://digitable-lol.github.io/flang/ai-assistant.html)
of this example, the checker replayed one proof out of one. Record both verdicts.
See [what the compiler proves](what-is-proved.html).

## Search the documentation and category theory

Download [query.mjs](https://digitable-lol.github.io/flang/rag/query.mjs).
The script requires Node.js 18 or later. Without `--file`, it downloads the index
for your chosen language. The query stays on your computer.

```bash
node query.mjs --lang en --domain category --limit 5 "quasi-categories"
node query.mjs --lang ru --domain language --limit 5 "доказательство скидки"
```

To search offline, save [en.json.gz](https://digitable-lol.github.io/flang/rag/en.json.gz)
or [ru.json.gz](https://digitable-lol.github.io/flang/rag/ru.json.gz) next to the script.
Leave the file compressed. Use `--json` to receive an array of results for your application.

```bash
node query.mjs --file ./en.json.gz --domain category --limit 5 --json "inner horn"
```

Set `--domain language` for the documentation or `--domain category` for the category
map and library. Omit `--domain` to search both.
The [index schema](https://digitable-lol.github.io/flang/rag/schema.json) describes the
sparse TF-IDF vectors and the graph. Word weights help locate related passages.
An edge between modules may only indicate an import. Check each theorem statement
in the file linked from the `source` field.

## Prompts for your assistant

Use the RCTF template to specify role, context, task and output format.
Ask the assistant to identify commands it could not run if the compiler is unavailable.

### Write a function

```text
[Role] You write flang programs.
[Context] A ticket costs 80. The payment is an integer from 0 to 1000.
[Task] Return change if the payment covers the price. Otherwise return
the amount still due. Use distinct variants so callers can tell them apart.
Test payments of 0, 79, 80 and 1000 using examples and flang_check.
[Format] One ticket.flang file and a table of inputs, expected values
and observed results. List any commands you could not run.
```

### Check a requirement

```text
[Role] You review checkout requirements in flang.
[Context] A discount must equal the smaller of the request and 30.
discount.flang proves only the upper bound.
[Task] Show why a function returning 30 for every input is wrong.
Keep the existing claim. Add a claim for requests up to 30 and test
the boundary at 30 and 31. Call flang_prove for each claim and run
flang check discount.flang --proof --strict --independent.
[Format] Give a counterexample, the corrected file and a table of claim
names, kernel verdicts, assumptions and independent checker results.
```

### Learn about quasi-categories

```text
[Role] You teach category theory to programmers.
[Context] I know function composition. I have never seen an inner horn.
[Task] Find the definition in the category index and read the source.
Draw the chain 0 → 1 → 2 and show what is missing from the triangle.
Explain why the unique filler in the nerve of an ordinary category
does not imply uniqueness in every quasi-category.
[Format] Give a diagram, a definition, a worked example and a review question.
Link the definition and name the checked theorem if you find it.
Say so if you cannot confirm a theorem.
```
