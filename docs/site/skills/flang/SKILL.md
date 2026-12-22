---
name: flang
description: Write, test and review programs, User Stories and proofs in digitable-lol/flang. Use for .flang sources, flang check, the flang proof MCP tools and category theory in this project. Excludes LLVM Flang and Fortran.
---

# Work with flang

Identify the installed compiler with `flang --version` and the project's pinned version.
A Fortran banner indicates a different program on PATH. Respect the source language and module names.
Use the same language for keywords throughout a file. Keep quoted names in «guillemets».
Inspect the project's examples before choosing numeric types or importing modules.

## Find a small working example

- [Language card](https://digitable-lol.github.io/flang/llms-full.txt) and [documentation index](https://digitable-lol.github.io/flang/llms.txt).
- [Usage and RCTF prompts](https://digitable-lol.github.io/flang/en/ai-assistant.html).
- For a local copy of the [retrieval client](https://digitable-lol.github.io/flang/rag/query.mjs), run
  `node query.mjs --lang en --domain category "inner horn"` or
  `node query.mjs --lang ru --domain language "постусловие"`.
  For a private query, use a previously downloaded index with `--file ./ru.json.gz`.
  Follow the returned source links. An import or text match by itself says nothing about whether a claim was proved.

## Check the requested behavior

Write the smallest module that reproduces the requirement. Derive examples from the requested behavior.
Include a boundary and a counterexample to a tempting but incorrect implementation.
Use `requires` for a genuine input restriction. State the requested relation in `ensures`.
Check that the contract rules out a constant result when the intended function cannot be constant.

```flang
module «Payment»

total function «Refund»
  accepts paid: nat, request: nat
  returns nat
  ensures «within payment» result is at most paid
  example «request above payment»
    given paid equals 800
    given request equals 900
    expected 800
  if request is greater than paid then paid else request
```

```sh
flang test refund.flang
flang check refund.flang --proof --json
flang run refund.flang Refund request=900 paid=800
```

The example expects 800. The contract only proves an upper bound.
Add the remaining requirements before claiming that refunds are correct.

With the local stdio server `flang --mcp-mode`, inspect `tools/list` first.
Call `flang_check` with the source, then `flang_prove` with the source and the exact claim name.
If independent validation matters, repeat with
`flang check refund.flang --proof --strict --independent`.
Report both verdicts. If a reader rejects a certificate or is unavailable, state that explicitly.

Report the file, commands run, examples passed, proved properties, assumptions, remaining goals
and any counterexample. Keep conditional results, finite tests and unconditional proofs distinct.
A passing test or successful build cannot stand in for a proof. Avoid weakening the contract
or adding `--trust` to resolve a failing check. For compiled targets, compare the emitted program
with the interpreter on the same inputs.
