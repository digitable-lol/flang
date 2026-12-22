# Add flang to a JavaScript or TypeScript project

A customer spends exactly 5000 rubles. The shop offers free delivery on orders of 5000 or more, yet the cart shows 5350. Change the delivery calculation and keep the existing `checkoutTotal(order)` call.

Start in an empty directory with [flang and its independent checker](install.html) and Node.js. This example was tested with flang 0.9.8 and Node.js 26.7.0. For the TypeScript example, you also need `tsc`.

## Find the bug

All amounts are whole rubles. The original delivery rule lives in `legacy.mjs`.

```js title="legacy.mjs"
export function deliveryFee(amount) {
  return amount > 5000 ? 0 : 350;
}
```

The order stays in `checkout.mjs`. The delivery function takes only the subtotal. Reject strings, fractions and negative values before calling it.

```js title="checkout.mjs"
import { deliveryFee } from "./legacy.mjs";

export function checkoutTotal(order) {
  const amount = order.subtotal;
  if (!Number.isSafeInteger(amount) || amount < 0) {
    throw new RangeError("Invalid subtotal");
  }
  return amount + deliveryFee(amount);
}
```

In `verify.mjs`, pair each subtotal with the total the customer should pay. Derive these totals from the shop's policy.

```js title="verify.mjs"
import assert from "node:assert/strict";
import { checkoutTotal } from "./checkout.mjs";

const cases = [
  [0, 350],
  [4999, 5349],
  [5000, 5000],
  [5001, 5001],
  [Number.MAX_SAFE_INTEGER, Number.MAX_SAFE_INTEGER],
];

for (const [subtotal, expected] of cases) {
  const actual = checkoutTotal({ subtotal });
  assert.equal(actual, expected, `subtotal=${subtotal}`);
}
for (const subtotal of [-1, 5000.5, "5000", NaN, 2 ** 53]) {
  assert.throws(() => checkoutTotal({ subtotal }), RangeError);
}
console.log("5 totals, 5 invalid inputs: OK");
```

```bash
node verify.mjs
```

At a subtotal of 5000 the test expects 5000 but gets 5350. The strict `>` comparison starts free delivery at 5001. The rule needs `>=`.

## Choose the properties to prove

A function that always charges 350 would pass a check that delivery costs either 0 or 350. A second property must connect free delivery to the order amount.

Save this as `shipping.flang`.

```flang title="shipping.flang"
module «Shipping»

total function «Delivery fee»
  accepts amount: nat
  returns nat
  for all amount ensures «rate» (result equals 0) or (result equals 350)
  for all amount ensures «threshold» (result equals 0) equals (amount is at least 5000)
  example «at the threshold»
    given amount equals 5000
    expected 0
  if amount is at least 5000 then 0 else 350
```

The threshold claim compares two Boolean values. At 5000 both are true. At 4999 both are false, so the rate claim leaves just one possible fee, 350.

```bash
flang check shipping.flang --proof --strict --independent
flang test shipping.flang
```

Both claims hold for every valid subtotal. The independent checker replayed both proofs. The example also tests the specific input 5000.

### Reproduce the bug in a copy

Change the final expression while keeping the claims and example intact.

```bash
sed 's/^  if amount is at least/  if amount is greater than/' shipping.flang > broken.flang
flang check broken.flang --proof
```

Expect `FLANG_PROPERTY` for the threshold claim. With a subtotal of 5000 the fee is 350, making the left side false and the right side true. The original `shipping.flang` is unchanged.

## Change one line in the application

Generate JavaScript from the original, correct file.

```bash
flang emit shipping.flang --target js --no-cli --out ./generated
```

With `--no-cli` the generator skips the command-line interface. Keep `generated/shipping.js` and `generated/package.json` together. The latter tells Node.js to load the file as an ES module.

Replace the first line of `checkout.mjs`.

```js title="checkout.mjs · first line"
import { deliveryFee } from "./generated/shipping.js";
```

```bash
node verify.mjs
```

```text title="Checkout tests"
5 totals, 5 invalid inputs: OK
```

Keep the `Number.isSafeInteger(amount)` and lower-bound checks in the application. The proofs apply to `nat`. JavaScript callers can pass values outside that type, such as 5000.5.

## Which orders changed?

In `compare.mjs`, run both versions on every integer from 0 to 10,000. Assert that there is exactly one expected difference.

```js title="compare.mjs"
import assert from "node:assert/strict";
import { deliveryFee as oldFee } from "./legacy.mjs";
import { deliveryFee as newFee } from "./generated/shipping.js";

const changes = [];
for (let amount = 0; amount <= 10000; amount++) {
  if (oldFee(amount) !== newFee(amount)) changes.push(amount);
}
assert.deepEqual(changes, [5000]);
console.log(changes);
```

```bash
node compare.mjs
```

```text title="Subtotals with a different fee"
[ 5000 ]
```

The comparison covers 10,001 subtotals. If the threshold changes, update the claims, the example and the expected totals. Regenerate the module and rerun the application tests.

## For a TypeScript project

Use the same flang source to generate TypeScript. The commands below were tested with `tsc` 5.9.3 and Node.js 26.7.0, which can run these `.ts` files directly.

```bash
flang emit shipping.flang --target ts --no-cli --out ./generated-ts
tsc -p generated-ts
node --input-type=module <<'JS'
import { deliveryFee } from "./generated-ts/shipping.ts";
console.log([4999, 5000, 5001].map(deliveryFee));
JS
```

```text title="Fees for 4999, 5000 and 5001"
[ 350, 0, 0 ]
```

Keep `flang_runtime.js` alongside `shipping.ts`. The function takes and returns a `number`, so the input checks still matter.

## What can be automated?

In CI, run [checking and generation](cli.html), then your application tests. Generate into a temporary directory so a failed build cannot silently reuse the previous output.

In flang 0.9.8, `flang check legacy.mjs` returns `FLANG_PARSE`. There is no built-in conversion from arbitrary JS or TS to flang. A JavaScript parser can identify a function body and its call sites. The person responsible for the pricing rule must specify whether the threshold includes 5000. Translating `>` mechanically would preserve the bug.

The proofs cover the flang function. The tests exercise reading the order, the generated JavaScript and the final total on the inputs shown. For records and variants, see [calling flang from other languages](embedding.html).
