# What is flang?

flang is a statically typed functional language. You can state a requirement about
the result of a function and ask the compiler to prove it for every valid input.

[Install](install.html) · [First program](getting-started.html) · [What can I build?](tasks.html) · [For LLMs](ai-assistant.html)

## How much should a customer get back?

A customer paid 800 and requests 900 back. The shop should refund 800.
How do we know it **never refunds more than the customer paid**?

Save this as `refund.flang`. Select an underlined word to see what it means.

```flang title="refund.flang"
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

```bash title="Check the postcondition"
flang check refund.flang --proof
```

```text title="From the proof report"
postcondition «within payment» of «Refund» — proved
```

**Why the proof works.** If the request exceeds the payment, the function
returns the amount paid. Otherwise the request already fits within the payment.
Those two cases cover every valid pair of inputs.

A TypeScript return type of `number` admits both 800 and 900. Here `nat` rules
out negative amounts. The postcondition relates the refund to this particular payment.
[Compare types in Python, TypeScript, Rust, Haskell and Lean](tour-types.html).

## Run with named arguments

```bash title="Argument names let you change the order"
flang run refund.flang Refund request=900 paid=800
```

```text title="Amount refunded"
800
```

```bash title="The same call with JSON arguments"
flang run refund.flang --function Refund \
  --args '{"paid":800,"request":900}'
```

## What can go wrong?

Change `then paid` to `then request` and check again.

```text title="Why the example fails"
Paid          800
Requested     900
Refunded      900
Overpayment   100
```

A function that always returns 0 also satisfies the upper bound.
The example catches that mistake because it expects 800.
[Strengthen the requirement and check the proof independently](first-proof.html).

:::cost-refund

## Running and compiling programs

- `flang run` evaluates your function in the interpreter. The [playground](playground.html) uses WebAssembly to run flang in a browser.
- [Code generation](emit-walkthrough.html) supports {{цели.поАнглийски}} languages — {{цели.список}}. For C, `flang emit` creates a project with a Makefile.
- Select [CompCert](https://github.com/digitable-lol/flang/blob/v0.9.8/scripts/targets/compcert.fscript) with `make CC=ccomp`. It is installed separately. Translation from flang to C still needs its own proof.
- The [Rattle experiment](https://github.com/digitable-lol/flang/blob/v0.9.8/docs/experiments/rattle-check.ru.md) compares a function of one `u8` with interpreter results on all 256 inputs.

## User Story

[Write the discount rule](user-stories.html). Can two stories assign different discounts
to the same card? [Compare four purchases](playground.html#example=story-cases).

[Practical guide](learning.html) · [Language reference](language.html) · [Category theory](category-map.html) · [flang {{выпуск.версия}}](releases.html)
