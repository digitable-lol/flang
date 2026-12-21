# A practical guide to flang

Make three decisions for a bookshop. First decide whether to ship an order.
Then calculate a refund and prove that its amount is correct for every
permitted input. Finally, write a discount policy as a user story and
call it at checkout.

Start with the boxes if this is your first program. If you already write
functions, open the [refund example](playground.html#text=0LzQvtC00YPQu9GMIMKr0JLQvtC30LLRgNCw0YLCuwoK0YLQvtGC0LDQu9GM0L3QsNGPINGE0YPQvdC60YbQuNGPIMKr0JLQtdGA0L3Rg9GC0YzCuwogINC_0YDQuNC90LjQvNCw0LXRgiDQvtC_0LvQsNGH0LXQvdC-OiDQvdC10L7RgtGA0LjRhtCw0YLQtdC70YzQvdC-0LUsINC30LDQv9GA0L7RiNC10L3Qvjog0L3QtdC-0YLRgNC40YbQsNGC0LXQu9GM0L3QvtC1CiAg0LLQvtC30LLRgNCw0YnQsNC10YIg0L3QtdC-0YLRgNC40YbQsNGC0LXQu9GM0L3QvtC1CiAg0L7QsdC10YHQv9C10YfQuNCy0LDQtdGCIMKr0L3QtSDQsdC-0LvRjNGI0LUg0L_Qu9Cw0YLQtdC20LDCuyDRgNC10LfRg9C70YzRgtCw0YIg0L3QtSDQsdC-0LvRjNGI0LUg0L7Qv9C70LDRh9C10L3QvgogINC-0LHQtdGB0L_QtdGH0LjQstCw0LXRgiDCq9C90LUg0LHQvtC70YzRiNC1INC30LDRj9Cy0LrQuMK7INGA0LXQt9GD0LvRjNGC0LDRgiDQvdC1INCx0L7Qu9GM0YjQtSDQt9Cw0L_RgNC-0YjQtdC90L4KICDQvtCx0LXRgdC_0LXRh9C40LLQsNC10YIgwqvQvNC40L3QuNC80YPQvMK7INC10YHQu9C4INC30LDQv9GA0L7RiNC10L3QviDQvdC1INCx0L7Qu9GM0YjQtSDQvtC_0LvQsNGH0LXQvdC-INGC0L4g0YDQtdC30YPQu9GM0YLQsNGCINGA0LDQstC10L0g0LfQsNC_0YDQvtGI0LXQvdC-INC40L3QsNGH0LUg0YDQtdC30YPQu9GM0YLQsNGCINGA0LDQstC10L0g0L7Qv9C70LDRh9C10L3QvgogINC_0YDQuNC80LXRgCDCq9GH0LDRgdGC0Ywg0L_Qu9Cw0YLQtdC20LDCuwogICAg0LTQsNC90L4g0L7Qv9C70LDRh9C10L3QviDRgNCw0LLQvdC-IDgwMAogICAg0LTQsNC90L4g0LfQsNC_0YDQvtGI0LXQvdC-INGA0LDQstC90L4gMzAwCiAgICDQvtC20LjQtNCw0LXRgtGB0Y8gMzAwCiAg0L_RgNC40LzQtdGAIMKr0LLRi9GI0LUg0L_Qu9Cw0YLQtdC20LDCuwogICAg0LTQsNC90L4g0L7Qv9C70LDRh9C10L3QviDRgNCw0LLQvdC-IDgwMAogICAg0LTQsNC90L4g0LfQsNC_0YDQvtGI0LXQvdC-INGA0LDQstC90L4gOTAwCiAgICDQvtC20LjQtNCw0LXRgtGB0Y8gODAwCiAg0LXRgdC70Lgg0LfQsNC_0YDQvtGI0LXQvdC-INC90LUg0LHQvtC70YzRiNC1INC-0L_Qu9Cw0YfQtdC90L4g0YLQviDQt9Cw0L_RgNC-0YjQtdC90L4g0LjQvdCw0YfQtSDQvtC_0LvQsNGH0LXQvdC-Cg) and keep just
the first two postconditions. Would they rule out returning zero every time?

## Can this order ship?

Make the courier's choices in the [box puzzle](category-map.html#associations/quantifiers).
Read the TypeScript beside the problem. What does `every` return on
an empty array? Imagine dropping the length check and find the order
whose decision changes. Then open the [order table](category-map.html#practice/quantifiers?v=001110100).
Row `f` assigns a line to an order. Row `P` says whether that line is ready.
Read `S` by order number to see what the courier will take.

| Order | Lines ready | All ready | Ship |
| --- | --- | --- | --- |
| 0 | `[да, да]` | yes | yes |
| 1 | `[нет]` | no | no |
| 2 | `[]` | yes | no |

To disprove “all ready”, point to a delayed line. An empty order has no such
line. The courier also needs at least one book. Move the second book to
order 2 by setting `f(1) = 2`. Write down the new decisions before checking.
You should get `[1, 0, 1]`.

## From the table to a function

Suppose the shop has grouped lines by order. Each order now fits in a
list of booleans. Write tests for an empty list, a single ready line and
a delay at the end. The last case catches a check of the first line alone.

Save `ship.flang` or [open it in the playground](playground.html#text=0LzQvtC00YPQu9GMIMKr0J7RgtCz0YDRg9C30LrQsMK7CgrRgtC-0YLQsNC70YzQvdCw0Y8g0YTRg9C90LrRhtC40Y8gwqvQktGB0LUg0LPQvtGC0L7QstGLwrsKICDQv9GA0LjQvdC40LzQsNC10YIg0YHRgtCw0YLRg9GB0Ys6INGB0L_QuNGB0L7QuiDQv9GA0LjQt9C90LDQugogINCy0L7Qt9Cy0YDQsNGJ0LDQtdGCINC_0YDQuNC30L3QsNC6CiAg0L_RgNC40LzQtdGAIMKr0L3QtdGCINC30LDQtNC10YDQttC10LrCuwogICAg0LTQsNC90L4g0YHRgtCw0YLRg9GB0Ysg0YDQsNCy0L3QviBbXQogICAg0L7QttC40LTQsNC10YLRgdGPINC00LAKICDRgNCw0LfQsdC-0YAg0YHRgtCw0YLRg9GB0YsKICAgINGB0LvRg9GH0LDQuSDQv9GD0YHRgtC-CiAgICAgINGC0L4g0LTQsAogICAg0YHQu9GD0YfQsNC5INCz0L7Qu9C-0LLQsCDQuCDRhdCy0L7RgdGCCiAgICAgINGC0L4g0LPQvtC70L7QstCwINC4INC_0YDQuNGC0L7QvCAowqvQktGB0LUg0LPQvtGC0L7QstGLwrsg0L7RgiDRhdCy0L7RgdGCKQoK0YLQvtGC0LDQu9GM0L3QsNGPINGE0YPQvdC60YbQuNGPIMKr0J7RgtCz0YDRg9C30LjRgtGMwrsKICDQv9GA0LjQvdC40LzQsNC10YIg0YHRgtCw0YLRg9GB0Ys6INGB0L_QuNGB0L7QuiDQv9GA0LjQt9C90LDQugogINCy0L7Qt9Cy0YDQsNGJ0LDQtdGCINC_0YDQuNC30L3QsNC6CiAg0L_RgNC40LzQtdGAIMKr0L3QtdGCINC_0L7Qt9C40YbQuNC5wrsKICAgINC00LDQvdC-INGB0YLQsNGC0YPRgdGLINGA0LDQstC90L4gW10KICAgINC-0LbQuNC00LDQtdGC0YHRjyDQvdC10YIKICDQv9GA0LjQvNC10YAgwqvQtdC00LjQvdGB0YLQstC10L3QvdCw0Y8g0LPQvtGC0L7QstCwwrsKICAgINC00LDQvdC-INGB0YLQsNGC0YPRgdGLINGA0LDQstC90L4gW9C00LBdCiAgICDQvtC20LjQtNCw0LXRgtGB0Y8g0LTQsAogINC_0YDQuNC80LXRgCDCq9C_0L7RgdC70LXQtNC90Y_RjyDQt9Cw0LTQtdGA0LbQsNC70LDRgdGMwrsKICAgINC00LDQvdC-INGB0YLQsNGC0YPRgdGLINGA0LDQstC90L4gW9C00LAsINC90LXRgl0KICAgINC-0LbQuNC00LDQtdGC0YHRjyDQvdC10YIKICDRgNCw0LfQsdC-0YAg0YHRgtCw0YLRg9GB0YsKICAgINGB0LvRg9GH0LDQuSDQv9GD0YHRgtC-CiAgICAgINGC0L4g0L3QtdGCCiAgICDRgdC70YPRh9Cw0Lkg0LPQvtC70L7QstCwINC4INGF0LLQvtGB0YIKICAgICAg0YLQviDQs9C-0LvQvtCy0LAg0Lgg0L_RgNC40YLQvtC8ICjCq9CS0YHQtSDQs9C-0YLQvtCy0YvCuyDQvtGCINGF0LLQvtGB0YIpCg).
Both editions use the same source. `Все готовы` means “all ready” and
`Отгрузить` means “ship”.

```flang
модуль «Отгрузка»

тотальная функция «Все готовы»
  принимает статусы: список признак
  возвращает признак
  пример «нет задержек»
    дано статусы равно []
    ожидается да
  разбор статусы
    случай пусто
      то да
    случай голова и хвост
      то голова и притом («Все готовы» от хвост)

тотальная функция «Отгрузить»
  принимает статусы: список признак
  возвращает признак
  пример «нет позиций»
    дано статусы равно []
    ожидается нет
  пример «единственная готова»
    дано статусы равно [да]
    ожидается да
  пример «последняя задержалась»
    дано статусы равно [да, нет]
    ожидается нет
  разбор статусы
    случай пусто
      то нет
    случай голова и хвост
      то голова и притом («Все готовы» от хвост)
```

`разбор` splits the input into cases. The first branch handles the empty
list. In the other branch `голова` is the first status and `хвост` is the
rest. `и притом` means “and”. Each call to `«Все готовы»` takes a shorter
list, so the check terminates.

```bash
flang check ship.flang --proof
flang test ship.flang
flang run ship.flang --function Отгрузить --args '{"статусы":[true,true]}'
```

```text
модуль «Отгрузка»: функций 2, завершение доказано у 2
…
ship.flang: примеров 4, прошло 4, не прошло 0
доказано: утверждений 0
true
```

Both functions terminate and all four tests pass. No postconditions have
been stated yet. The last line allows shipment. Use JSON `true` and `false`
on the command line and `да` and `нет` in the program.

## Find two different bugs

1. In `«Отгрузить»` change `то нет` to `то да`. Run `flang test ship.flang`.
   The empty order test reports `ожидалось false, получено true` (expected
   false, got true), exit code 1. Restore `нет`.
2. On the last line call `«Отгрузить»` in place of `«Все готовы»`. Trace
   `[да]` by hand. The tail is empty, so the recursive call blocks shipment.
   Restore the call to `«Все готовы»` and check that all tests pass again.
3. Add a test for `[нет, да]`. It should block shipment. Together with
   `[да, нет]` it catches a check of either end alone.

On your next problem decide what the empty input means. Then ask whether
the same policy applies to the tail. For instance, everyone present at a
meeting may vote yes while the group lacks a quorum. What changes if two
people are required? Keep the vote check. Have the second function check
the length as well.

## Refund a payment

Store amounts in whole cents. If a buyer asks for 900 after paying 800,
return 800. If they ask for 300, return 300. The refund is the smaller of
the payment (`оплачено`) and the request (`запрошено`).

Save `refund.flang` or [open the example](playground.html#text=0LzQvtC00YPQu9GMIMKr0JLQvtC30LLRgNCw0YLCuwoK0YLQvtGC0LDQu9GM0L3QsNGPINGE0YPQvdC60YbQuNGPIMKr0JLQtdGA0L3Rg9GC0YzCuwogINC_0YDQuNC90LjQvNCw0LXRgiDQvtC_0LvQsNGH0LXQvdC-OiDQvdC10L7RgtGA0LjRhtCw0YLQtdC70YzQvdC-0LUsINC30LDQv9GA0L7RiNC10L3Qvjog0L3QtdC-0YLRgNC40YbQsNGC0LXQu9GM0L3QvtC1CiAg0LLQvtC30LLRgNCw0YnQsNC10YIg0L3QtdC-0YLRgNC40YbQsNGC0LXQu9GM0L3QvtC1CiAg0L7QsdC10YHQv9C10YfQuNCy0LDQtdGCIMKr0L3QtSDQsdC-0LvRjNGI0LUg0L_Qu9Cw0YLQtdC20LDCuyDRgNC10LfRg9C70YzRgtCw0YIg0L3QtSDQsdC-0LvRjNGI0LUg0L7Qv9C70LDRh9C10L3QvgogINC-0LHQtdGB0L_QtdGH0LjQstCw0LXRgiDCq9C90LUg0LHQvtC70YzRiNC1INC30LDRj9Cy0LrQuMK7INGA0LXQt9GD0LvRjNGC0LDRgiDQvdC1INCx0L7Qu9GM0YjQtSDQt9Cw0L_RgNC-0YjQtdC90L4KICDQvtCx0LXRgdC_0LXRh9C40LLQsNC10YIgwqvQvNC40L3QuNC80YPQvMK7INC10YHQu9C4INC30LDQv9GA0L7RiNC10L3QviDQvdC1INCx0L7Qu9GM0YjQtSDQvtC_0LvQsNGH0LXQvdC-INGC0L4g0YDQtdC30YPQu9GM0YLQsNGCINGA0LDQstC10L0g0LfQsNC_0YDQvtGI0LXQvdC-INC40L3QsNGH0LUg0YDQtdC30YPQu9GM0YLQsNGCINGA0LDQstC10L0g0L7Qv9C70LDRh9C10L3QvgogINC_0YDQuNC80LXRgCDCq9GH0LDRgdGC0Ywg0L_Qu9Cw0YLQtdC20LDCuwogICAg0LTQsNC90L4g0L7Qv9C70LDRh9C10L3QviDRgNCw0LLQvdC-IDgwMAogICAg0LTQsNC90L4g0LfQsNC_0YDQvtGI0LXQvdC-INGA0LDQstC90L4gMzAwCiAgICDQvtC20LjQtNCw0LXRgtGB0Y8gMzAwCiAg0L_RgNC40LzQtdGAIMKr0LLRi9GI0LUg0L_Qu9Cw0YLQtdC20LDCuwogICAg0LTQsNC90L4g0L7Qv9C70LDRh9C10L3QviDRgNCw0LLQvdC-IDgwMAogICAg0LTQsNC90L4g0LfQsNC_0YDQvtGI0LXQvdC-INGA0LDQstC90L4gOTAwCiAgICDQvtC20LjQtNCw0LXRgtGB0Y8gODAwCiAg0LXRgdC70Lgg0LfQsNC_0YDQvtGI0LXQvdC-INC90LUg0LHQvtC70YzRiNC1INC-0L_Qu9Cw0YfQtdC90L4g0YLQviDQt9Cw0L_RgNC-0YjQtdC90L4g0LjQvdCw0YfQtSDQvtC_0LvQsNGH0LXQvdC-Cg).

```flang
модуль «Возврат»

тотальная функция «Вернуть»
  принимает оплачено: неотрицательное, запрошено: неотрицательное
  возвращает неотрицательное
  обеспечивает «не больше платежа» результат не больше оплачено
  обеспечивает «не больше заявки» результат не больше запрошено
  обеспечивает «минимум» если запрошено не больше оплачено то результат равен запрошено иначе результат равен оплачено
  пример «часть платежа»
    дано оплачено равно 800
    дано запрошено равно 300
    ожидается 300
  пример «выше платежа»
    дано оплачено равно 800
    дано запрошено равно 900
    ожидается 800
  если запрошено не больше оплачено то запрошено иначе оплачено
```

```bash
flang check refund.flang --proof
flang test refund.flang
flang run refund.flang --function Вернуть --args '{"оплачено":800,"запрошено":900}'
```

```text
…
постусловие «минимум» функции «Вернуть» — доказано
…
refund.flang: примеров 2, прошло 2, не прошло 0
доказано: утверждений 3
800
```

All three postconditions are proved. The independent checker replayed all
three proofs. Both examples passed. The last line is the refund.
`неотрицательное` covers integers from zero to 2⁵³ − 1, so we can work in
cents without rounding.

Replace 900 with `-1`. The command reports `FLANG_TYPE` and exits with
code 1 before evaluation. Restore 900. Now replace the last line of the
program with an indented `0` and repeat `check`. Look for `FLANG_PROPERTY`
and the input `оплачено = 1, запрошено = 1`. Zero respects both upper
bounds but the customer is owed one cent. Restore the last line.

## Handle repeated requests

Two calls with a payment of 800 and requests of 600 and 500 give a total
of 1100. Each satisfies every postcondition. What input should change?

Pass the remaining balance. The first refund leaves 200. The second pays
200 and leaves zero. Try the second step.

```bash
flang run refund.flang --function Вернуть --args '{"оплачено":200,"запрошено":500}'
```

```text
доказано: утверждений 3
200
```

For a sequence of requests, keep a pair of the balance and the amount
already paid out. Start with `(800, 0)`. Paying `r` takes `(b, s)` to
`(b − r, s + r)`. Since `0 ≤ r ≤ b`, the new balance stays nonnegative.
The equation `(b − r) + (s + r) = b + s` preserves the initial amount.

## Process the list in one pass

If the till needs only the balance, keep one number. A
[fold](tour-lists-and-strings.html) starts at the limit and passes each
step's result to the next request. Work out how much remains after paying
the smaller of the two amounts.

Save `batch.flang` or [run the example](playground.html#text=0LzQvtC00YPQu9GMIMKr0JfQsNGP0LLQutC4wrsKCtGC0L7RgtCw0LvRjNC90LDRjyDRhNGD0L3QutGG0LjRjyDCq9Ch0L_QuNGB0LDRgtGMwrsKICDQv9GA0LjQvdC40LzQsNC10YIg0LHQsNC70LDQvdGBOiDQvdC10L7RgtGA0LjRhtCw0YLQtdC70YzQvdC-0LUsINGB0YPQvNC80LA6INC90LXQvtGC0YDQuNGG0LDRgtC10LvRjNC90L7QtQogINCy0L7Qt9Cy0YDQsNGJ0LDQtdGCINC90LXQvtGC0YDQuNGG0LDRgtC10LvRjNC90L7QtQogINC-0LHQtdGB0L_QtdGH0LjQstCw0LXRgiDCq9CyINC_0YDQtdC00LXQu9Cw0YUg0L7RgdGC0LDRgtC60LDCuyDRgNC10LfRg9C70YzRgtCw0YIg0L3QtSDQsdC-0LvRjNGI0LUg0LHQsNC70LDQvdGBCiAg0LXRgdC70Lgg0YHRg9C80LzQsCDQvdC1INCx0L7Qu9GM0YjQtSDQsdCw0LvQsNC90YEg0YLQviDQsdCw0LvQsNC90YEg0LzQuNC90YPRgSDRgdGD0LzQvNCwINC40L3QsNGH0LUgMAoK0YLQvtGC0LDQu9GM0L3QsNGPINGE0YPQvdC60YbQuNGPIMKr0J7RgdGC0LDRgtC-0LrCuwogINC_0YDQuNC90LjQvNCw0LXRgiDQu9C40LzQuNGCOiDQvdC10L7RgtGA0LjRhtCw0YLQtdC70YzQvdC-0LUsINC30LDRj9Cy0LrQuDog0YHQv9C40YHQvtC6INC90LXQvtGC0YDQuNGG0LDRgtC10LvRjNC90L7QtQogINCy0L7Qt9Cy0YDQsNGJ0LDQtdGCINC90LXQvtGC0YDQuNGG0LDRgtC10LvRjNC90L7QtQogINC_0YDQuNC80LXRgCDCq9Cx0LXQtyDQt9Cw0Y_QstC-0LrCuwogICAg0LTQsNC90L4g0LvQuNC80LjRgiDRgNCw0LLQvdC-IDgwMAogICAg0LTQsNC90L4g0LfQsNGP0LLQutC4INGA0LDQstC90L4gW10KICAgINC-0LbQuNC00LDQtdGC0YHRjyA4MDAKICDQv9GA0LjQvNC10YAgwqvRh9Cw0YHRgtC40YfQvdC-wrsKICAgINC00LDQvdC-INC70LjQvNC40YIg0YDQsNCy0L3QviA4MDAKICAgINC00LDQvdC-INC30LDRj9Cy0LrQuCDRgNCw0LLQvdC-IFs2MDAsIDUwXQogICAg0L7QttC40LTQsNC10YLRgdGPIDE1MAogINC_0YDQuNC80LXRgCDCq9Cy0LXRgdGMINC_0LvQsNGC0ZHQtsK7CiAgICDQtNCw0L3QviDQu9C40LzQuNGCINGA0LDQstC90L4gODAwCiAgICDQtNCw0L3QviDQt9Cw0Y_QstC60Lgg0YDQsNCy0L3QviBbNjAwLCA1MDBdCiAgICDQvtC20LjQtNCw0LXRgtGB0Y8gMAogINGB0LLRkdGA0YLQutCwINC30LDRj9Cy0LrQuCDQvdCw0YfQuNC90LDRjyDRgSDQu9C40LzQuNGCINC60LDQuiDQsdCw0LvQsNC90YEg0Lgg0YHRg9C80LzQsCDihpIgwqvQodC_0LjRgdCw0YLRjMK7INC-0YIg0LHQsNC70LDQvdGBINC4INGB0YPQvNC80LAK).

```flang
модуль «Заявки»

тотальная функция «Списать»
  принимает баланс: неотрицательное, сумма: неотрицательное
  возвращает неотрицательное
  обеспечивает «в пределах остатка» результат не больше баланс
  если сумма не больше баланс то баланс минус сумма иначе 0

тотальная функция «Остаток»
  принимает лимит: неотрицательное, заявки: список неотрицательное
  возвращает неотрицательное
  пример «без заявок»
    дано лимит равно 800
    дано заявки равно []
    ожидается 800
  пример «частично»
    дано лимит равно 800
    дано заявки равно [600, 50]
    ожидается 150
  пример «весь платёж»
    дано лимит равно 800
    дано заявки равно [600, 500]
    ожидается 0
  свёртка заявки начиная с лимит как баланс и сумма → «Списать» от баланс и сумма
```

```bash
flang check batch.flang --proof
flang test batch.flang
flang run batch.flang --function Остаток --args '{"лимит":800,"заявки":[600,50]}'
```

```text
постусловие «в пределах остатка» функции «Списать» — доказано
…
batch.flang: примеров 3, прошло 3, не прошло 0
доказано: утверждений 1
150
```

The balance goes from `800 → 200 → 150`. The examples test three lists.
The compiler proved that one step never increases the balance. The line
`независимая проверка повторила 0 из 1` means the independent checker
did not replay this proof. The fold itself has no postcondition yet.

Change 50 to 500. The balance drops to zero. Now reverse the requests.
The final balance is unchanged. In the first order the second buyer gets
200. In the reversed order the original first buyer gets 300. A balance
suffices for a total. A receipt also needs each individual refund.

Prove by [induction](first-proof.html) that the final balance never exceeds
the limit. An empty list leaves it unchanged. For a nonempty list apply
the induction hypothesis to the tail with **any** starting balance. The
final balance is at most the balance after the head, itself at most the
limit. Why do we need “any” when the first request has reduced the limit?

Concurrent requests require an atomic read and update. Trace how two
processes might both read 800 in a [database program](database.html).

## Turn a user story into code

[User Story guide](user-stories.html) · [Test four purchases](playground.html#example=story-cases)

A cashier enters a discount as a percentage. The store caps discounts at
30%. Should the till reject a request for 40% or reduce it to 30%? The
last line records the store's choice.

```flang
модуль «Скидка по карте»

объект «Роль»
  «кассир»: признак

история «Ограничить скидку»
  как «кассир»
  хочу «скидка» не больше 30
  чтобы "скидка по карте не превышала тридцати процентов"
  при «скидка» не меньше 0
  тогда при «скидка» 40 ответ 30
```

The compiler turns the story into a function of two arguments. The
`как` line requires the cashier role. The `при` line requires a
nonnegative request. The `хочу` line sets the cap, `чтобы` explains
the reason and `тогда` supplies an executable example.

In the [complete program](https://github.com/digitable-lol/flang/blob/main/flang/experimental/discount-story.flang), the checkout function calls the
story. Run these commands from the repository root.

```sh
f=flang/experimental/discount-story.flang
flang test "$f"
flang check "$f" --proof --strict
flang run "$f" --function 'Скидка на кассе' --args '{"сотрудник":{"кассир":true},"запрос":40}'
```

1. The four examples cover requests of 0, 15, 30 and 40. The final
   command returns 30.
2. The two proofs establish the upper bound in the story and in its
   caller. A function that always returns zero would also satisfy the
   bound. Which of the four examples would first catch that mistake?
3. Change `true` to `false` in the command. Then restore `true` and
   request −1. Both runs fail with `FLANG_PRECONDITION`. Read the
   condition name to see which input to fix.

Add `--explain` to `check --proof` to inspect the proof steps.
Use `FLANG_OUTPUT=human` to keep the terminal summary when redirecting
output. For machine processing use `flang check "$f" --proof --json`.

### Check three rules together

The [four-case story](https://github.com/digitable-lol/flang/blob/main/flang/experimental/discount-cases.flang) uses
`при скидке не меньше 0` and one `тогда` per example. Check zero, an ordinary
request, the cap and a request over the cap.

```sh
bootstrap/flang test flang/experimental/discount-cases.flang
```

Card holders get at least 5%. The store caps discounts at 30%. A promotion
applies when the requested discount reaches 20%.

| Set | Result |
|---|---|
| `checkout` | The promotion requires at least 20%. A request for 25% admits any answer from 20% to 30%. |
| `checkout-conflict` | The promotion requires at least 40%. At a request of 20% the cap already rules out every answer. |
| `checkout-wrong-answer` | The rules agree. The second example for the cap returns 3%, below the card minimum of 5%. |

```sh
sets=flang/proof/probes/story-set/programs
bootstrap/flang io flang/experimental/story-set-check.fscript --plan Check \
  --max-steps 400000000 --timeout 600000 -- "$sets/checkout"
```

Replace `checkout` in the command with either of the other directory names.
Both exit with code 1. The conflict requires a rule change. The wrong answer
only requires correcting an example. Try changing the expected 3% to 5%.

## Recognize the technique

| Ask | Try on paper | Explore |
| --- | --- | --- |
| What changes if I move a line? | List all the lines of the affected orders again | [Quantifiers and base change](categories.html) |
| What may I return? | Find the greatest amount below both bounds | [A product in an order](category-map.html#practice/limits/binary-product) |
| Can I process batches separately? | Compare two parenthesizations keeping requests in order | [Monoids and categories](categories.html) |
| Does each step preserve the total? | Check the initial state and a single step | [Your first proof](first-proof.html) |

Tomorrow, try the meeting and the two refunds from memory. Next week,
apply the rule to access groups. What happens when every member must
approve an action and the group is empty? State the rule, find the smallest
failing input and write a test.

## The main route

| Step | What to read | After the step you can |
| --- | --- | --- |
| 1 | [Installation](install.html) | call `flang --version` and get a version |
| 2 | [Your first program](getting-started.html) | write a function with a test, check it (`flang check`) and run it (`flang run`) |
| 3 | [Your first proof](first-proof.html) | write a precondition and a postcondition, read a counterexample, write a proof by induction |
| 4 | [Language tour](tour-functions.html), six pages with exercises | write functions with a fold, your own types and `match`; fix a `FLANG_NOT_TOTAL` error |
| 5 | [Which construct to use when](which-construct.html), [Operations](operations.html) | move a task you solved in another language to flang |

Instead of step 4 you can take `flangtutor`: twelve lessons in the terminal,
the compiler checks each answer (`flangtutor --lang en`). The program ships
with the prebuilt builds.

## Further, by task

After step 5 the order is free. Choose by what your program needs.

| Task | What to read | After the step you can |
| --- | --- | --- |
| familiar loops and classes | [What loops and classes are rewritten into](surface-sugar.html) | write a loop and a class and know what they are rewritten into |
| more proofs | [How to read the proof report](how-proofs-work.html), [Theorems step by step](manual-proofs.html), [The compiler rejected a proof](proof-refused.html) | read the whole output of `flang check --proof` and fix a theorem from a `FLANG_PROOF_…` message |
| files, network, processes | [The boundary between flang and the host](host-boundary.html), [Processes and supervision](processes.html), [Databases](database.html) | read a file from a program with `flang io` |
| code in another language | [Generating C and JavaScript](emit-walkthrough.html), [Embedding in another program](embedding.html), [Modules and packages](packages.html) | generate a project with `flang emit` and build it |

## Reference pages

You return to these as needed: [Language constructs](language.html),
[Commands](cli.html), [Error codes](diagnostics.html),
[Known limitations](limits.html).

## If you are stuck

| What you need | Command |
| --- | --- |
| see the errors of a file | `flang check file.flang` |
| see what is proved | `flang check file.flang --proof` |
| see all commands | `flang --help` |

An error message starts with a code: `FLANG_TYPE`, `FLANG_NOT_TOTAL`,
`FLANG_PROOF_INDUCTION_STEP`. Codes starting with `FLANG_PROOF_` are explained
in [The compiler rejected a proof](proof-refused.html), the rest in the
[error code reference](diagnostics.html). Install and start-up errors are on
the page [If it does not work](troubleshooting.html).
