# Optimization

A scooter rental charges 50 to unlock a scooter and 3 per minute. Trips of 0, 5 and 12
minutes should cost 50, 65 and 86. You can compute the time charge for every trip
first and add 50 to each charge in a second pass. Computing the full price of each
trip in one go avoids the intermediate list `[0, 15, 36]`.

## Combine two passes

Save both functions in `rental.flang`. In the first function, the outer `map`
consumes the list produced by the inner one. The second function performs both
operations on each element before moving to the next.

```flang
module «Rental»

total function «Two passes»
  accepts minutes: list floating-point number
  returns list floating-point number
  ensures «one charge per trip» (length result) equals (length minutes)
  example «three trips»
    given minutes equals [0, 5, 12]
    expected [50, 65, 86]
  map (map minutes as duration → duration times 3) as fee → fee plus 50

total function «One pass»
  accepts minutes: list floating-point number
  returns list floating-point number
  ensures «one charge per trip» (length result) equals (length minutes)
  example «the same trips»
    given minutes equals [0, 5, 12]
    expected [50, 65, 86]
  map minutes as duration → duration times 3 plus 50
```

```bash
flang test rental.flang
flang check rental.flang --proof --strict
```

Both examples pass. The compiler proves that each function returns one charge per
trip. Changing 50 to 51 preserves the length but makes the example fail.
In flang 0.9.8 the separate checker could replay both proofs for the Russian
listing. It could not replay either for this English listing, so adding
`--independent` here gives exit code 3.

Why do the prices agree? For trip *i*, the first pass stores `3 × minutes[i]`
in the intermediate list. The second adds 50 to that value. Neither operation
needs the neighbouring trips. Combining the passes preserves the order of the
two operations for each trip. This argument about prices goes beyond the length
property in the code. If a calculation can fail, changing traversal order can
also change which error surfaces first.

## How many steps did we save?

```bash
flang run rental.flang "Two passes" 'minutes=[0,5,12]' --cost
flang run rental.flang "One pass" 'minutes=[0,5,12]' --cost
```

```text title="Result of each call"
[50,65,86]
```

The `--cost` flag writes step count, peak memory and elapsed time to standard
error. The table shows interpreter measurements for this file on flang 0.9.8.
Alongside the three trips, the inputs were an empty list and sequences of
integers from 1 to the given length. The two results agreed in every row.

| Trips | Two passes, steps | One pass, steps | Steps saved |
| ---: | ---: | ---: | ---: |
| 0 | 19 | 16 | 3 |
| 3 | 55 | 46 | 9 |
| 10 | 139 | 116 | 23 |
| 100 | 1219 | 1016 | 203 |
| 1000 | 12019 | 10016 | 2003 |

Both functions do linear work. The difference matters if a call has a step
budget. Give the second version 50 steps.

```bash
flang run rental.flang "One pass" 'minutes=[0,5,12]' --cost --max-steps 50
```

It finishes in 46 steps. Substituting `"Two passes"` gives
`FLANG_RECURSION_LIMIT` when the interpreter attempts step 51. The interpreter
uses the same code for a call depth limit. The step budget is the limit reached here.

## Measure the compiled program

The build needs `make` and a C compiler. The command-line program reads one JSON
request per line. The `cost` field enables the C runtime counters.

```bash
flang emit rental.flang --target c --out rental-c
make -C rental-c
rental-c/flang_cli <<'END'
{"fn":"Two passes","args":[{"l":[{"n":"0"},{"n":"5"},{"n":"12"}]}],"cost":"1"}
{"fn":"One pass","args":[{"l":[{"n":"0"},{"n":"5"},{"n":"12"}]}],"cost":"1"}
END
```

The `value` field in both replies contains the same three charges. The `steps`
fields read 6 and 3. Compare these two numbers within the C runtime. Comparing
46 interpreter steps with three C steps cannot tell you the speedup.

When emitting C, flang removed two runtime length checks. In 0.9.8 the
[rule for removing a check](https://github.com/digitable-lol/flang/blob/4dc93ca88a76ade227efc9db8bedc4e5d7f04994/flang/self/bootstrap/compiler.flang#L513-L539)
requires an unconditional proof and a nonempty set of examples. Conditional
proofs keep their runtime checks. Run `flang test` to execute the examples.

The time reported by `flang run` includes reading and checking the file.
For a short input this can take longer than the calculation. To measure a service,
send repeated requests to one process with the same inputs, time startup separately
and compare medians. See [counters and upper bounds](cost.html) and
[performance measurements](performance.html).
