# Genetic algorithms

A customer ordered 51 parts. The warehouse has packs of 7 and packs of 4, up to nine of each.
Which packs should you ship to get as close as possible to the order?

You could try all 100 combinations. With dozens of pack sizes, exhaustive search
gets expensive. A genetic algorithm keeps several candidate solutions at once,
selects the better ones and combines parts of their solutions. The set of candidates
is called a **population**.

## How a generation works

Each candidate has a two-digit **genome**. The tens digit counts large packs and
the units digit counts small ones. Candidate `65` supplies 6 × 7 + 5 × 4 = 62 parts.
Its absolute error is 11. A smaller error means a better candidate.

1. **Selection.** Split `[26, 65, 66, 51]` into pairs. In the first pair `65` wins
   with an error of 11 against 13. In the second pair `51` wins with 12 against 15.
   The first candidate wins a tie.
2. **Crossover.** Swap the winners' units digits. The children are `61` and `55`.
3. **Mutation.** Increase the second child's units digit by 1. This gives `56`.
   The digit wraps from 9 to 0.
4. **Replacement.** Keep both winners and add both children. The next round compares
   `65` with `61` and `51` with `56`.

:::cost-genetic

## Run the search

Save the code as `packing.flang`. Each entry in `shifts` sets the mutation step
for one generation. Use whole numbers from 0 to 9. A fixed sequence lets you repeat
the experiment without a random number generator.

```flang
module «Packing»

total function «Error»
  accepts code: number
  returns number
  let small equals code modulo 10
  let large equals (code minus small) divided by 10
  let delta equals large times 7 plus small times 4 minus 51
  if delta is less than 0 then 0 minus delta else delta

total function «Better»
  accepts left: number, right: number
  returns number
  if («Error» of left) is at most («Error» of right)
    then left
    else right

total function «Generation»
  accepts pool: list number, shift: number
  returns list number
  ensures «size is preserved» (length result) equals (length pool)
  if (length pool) equals 4
    then
      let left equals «Better» of (item 1 in pool) and (item 2 in pool)
      let right equals «Better» of (item 3 in pool) and (item 4 in pool)
      let a equals left modulo 10
      let b equals right modulo 10
      let child equals left minus a plus b
      let mutant equals right minus b plus ((a plus shift) modulo 10)
      [left, child, right, mutant]
    else pool

total function «Search»
  accepts shifts: list number
  returns list number
  example «three generations»
    given shifts equals [1, 2, 3]
    expected [61, 63, 53, 54]
  fold shifts starting with [26, 65, 66, 51] as pool and step → «Generation» of pool and step
```

```bash
flang run packing.flang --function Search --args '{"shifts":[1,2,3]}'
```

```text title="Population after three generations"
[61,63,53,54]
```

Candidate `54` supplies exactly 5 × 7 + 4 × 4 = 51 parts. The shifts `[0,0,0]`
disable mutation. Can crossover alone produce the digit 4 when neither parent has it?

```bash
flang run packing.flang Search 'shifts=[0,0,0]'
```

```text title="Without mutation"
[61,65,55,51]
```

## What the proof covers

```bash
flang test packing.flang
flang check packing.flang --proof --strict --independent
```

The example checks all four candidates after three specific steps. The postcondition
`size is preserved` covers every input list. For four candidates, the function returns
two winners and two children. It passes a list of any other length through unchanged.
This property passes independent verification.

The outcome depends on the initial population and mutations. Preserving population
size gives no guarantee that the search will find the best solution.

Without mutation, the best candidate is `55`, with 55 parts. Reverse the shifts
to `[3,2,1]`. Do you get an exact match? Try `[3]` and `[3,2]` to see which
generation improved the best candidate.
