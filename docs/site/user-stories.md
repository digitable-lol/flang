# User Story. A discount at checkout

A cashier enters the requested discount as a percentage. The store wants to
keep the requested rate up to 30%. A card cannot grant more than that.

[Try the story in the playground](playground.html#example=story-cases)

## Who may apply a discount

```flang
модуль «Скидка на кассе»

объект «Роль»
  «кассир»: признак

история «Ограничить скидку»
  как «кассир»
  хочу «скидка» не больше 30
  чтобы "сохранить скидку покупателя в пределах лимита карты"
  при скидке не меньше 0
  тогда при скидке 0 ответ 0
  тогда при скидке 15 ответ 15
  тогда при скидке 30 ответ 30
  тогда при скидке 40 ответ 30
```

The Russian keyword `как` requires the caller to have the cashier role.
The second precondition, `при`, excludes negative requests. Try −1. There
is no promise of a zero result for this input.

The clause `хочу` sets an upper bound. The text after `чтобы` explains the
policy. Each `тогда` introduces an executable test.

## What the proof covers

| Request | Expected | Reason |
|---|---|---|
| 0 | 0 | No discount |
| 15 | 15 | Preserve a rate below the cap |
| 30 | 30 | Include the boundary |
| 40 | 30 | Apply the cap |

Run the tests. Replace `15 ответ 15` with `15 ответ 12` and run them again.
Both values satisfy the upper bound. Only the test can tell them apart here.
Restore 15 and run the function with a request for 27.

## Two cards at one store

[Compare the cards](playground.html#example=story-cards). A request for 20
returns 10 for the ordinary card and 20 for gold. These are separate functions.
Fix the card, role and input before comparing promises. Both answers together
for the same ordinary card under identical conditions would conflict.

The [story set checker](https://github.com/digitable-lol/flang/blob/main/docs/story-set-check.md)
compares requirements across files. The playground runs examples in the open module.

## Call a story from a function

[Open the caller](playground.html#example=story-call). Its last line passes
the role and requested rate. Supply these arguments.

```json
{"сотрудник":{"кассир":true},"запрос":40}
```

Run the function and expect 30. Set the role flag to `false` to see the
precondition failure. The [practical guide](learning.html) gives the terminal commands.
