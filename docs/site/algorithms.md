# Data structures and algorithms

A shelf holds nine boxes numbered `[3, 7, 11, 19, 28, 42, 57, 81, 95]`.
A customer asks for box 42. With the boxes in random order you may have to check
each one. In sorted order a single check can rule out half the shelf.

A **data structure** determines how values are stored and what you can do with them.
Here a list records the order of the boxes. An **algorithm** determines the steps
to take. You can scan the same list from left to right or keep dividing it in half.

## Binary search

Start at position five. It holds box 28, so everything to the left is also below 42.
The remaining range covers positions six to nine. Check position seven. It holds box 57,
so you can discard everything to the right. Only position six remains. It holds box 42.

:::cost-binary-search

Each miss leaves at most half the previous range. Nine boxes take at most four
comparisons with the target. A thousand take at most ten. We write this growth
in the number of comparisons as `O(log n)`. If reaching the middle element is
expensive, running time can grow faster.

## Search a catalogue

Save the code as `shelf.flang`. Positions start at 1, so a return value of 0
can signal a missing box. `Position` supplies the shelf and a budget of four
steps. `Find` takes the current bounds. Before each lookup it checks that the
position is an integer within the list.

```flang
module «Catalogue»

total function «Find»
  accepts items: list number, target: number, low: number, high: number, steps: nat
  returns number
  ensures «no steps means no match» if steps is at most 0 then result equals 0 else yes
  if (steps is at most 0) or (low is greater than high)
    then 0
    else
      let pair equals low plus high
      let mid equals (pair minus (pair modulo 2)) divided by 2
      if ((mid modulo 1) equals 0) and also ((mid is at least 1) and also (mid is at most (length items)))
        then
          let found equals item mid in items
          if found equals target
            then mid
            else
              if found is less than target
                then «Find» of items and target and (mid plus 1) and high and (steps minus 1)
                else «Find» of items and target and low and (mid minus 1) and (steps minus 1)
        else 0

total function «Position»
  accepts code: number
  returns number
  example «in stock»
    given code equals 42
    expected 6
  example «out of stock»
    given code equals 43
    expected 0
  «Find» of [3, 7, 11, 19, 28, 42, 57, 81, 95] and code and 1 and 9 and 4
```

```bash
flang run shelf.flang --function Position --args '{"code":42}'
flang run shelf.flang Position code=43
```

```text title="Positions of boxes 42 and 43"
6
0
```

Check the boundaries on the same shelf. Box 3 comes first and box 95 comes last.
Change `code` in the command and check that you get 1 and 9.

## How to check the algorithm

```bash
flang test shelf.flang
flang check shelf.flang --proof --strict --independent
```

The two examples cover a hit and a miss. Each recursive call has fewer steps
left, so recursion terminates. The compiler also proves the postcondition
`no steps means no match`. With zero steps the function immediately returns 0.
A general proof of search correctness would also need to relate the result to
the order and contents of the list.

Swap 42 and 81 in the list. Now the comparison with 57 discards the position
holding 42. The first example catches the mistake. Which property of the data
should you preserve when adding a new box?

## Choosing a module

| Task | Module | How it works |
| --- | --- | --- |
| Find a number or sort a list | [Lists](lib/lists.html) | The built-in library function `Двоичный поиск` takes a sorted list and a target. |
| Define your own sort order | [Higher order](lib/higher-order.html) | Pass a comparison function as an argument. |
| Add numbers one by one and read them in order | [Number tree](lib/numtree.html) | Insert and search along branches. Traverse the tree for sorted output. |
| Remove duplicate names | [String sets](lib/sets.html) | Sets support union, intersection and difference. |
| Look up a product name by SKU | [Dictionary](lib/dictionary.html) | Search scans pairs of strings in order. Works well for short lists. |
| Look up a string key | [Tree map](lib/tree.html) or [Hash map](lib/hashmap.html) | The search tree compares keys. The hash table follows the digits of a hash. |
| Compute median shipping time | [Statistics](lib/stats.html) | Works on a list of numbers. Also provides mean, variance and quantiles. |
| Prove properties of lists | [List facts](lib/list-facts.html) | Lemmas cover length, sum, reversal and occurrence counts. |

To use the library search, add `uses «Lists» only «Двоичный поиск»` after the module declaration.
The call `«Двоичный поиск» of [3, 7, 11, 19, 28, 42, 57, 81, 95] and 42` gives 6.
Importing the library changes the set of proof obligations. To check the two examples
with the library implementation, use `flang test shelf.flang`.

To choose a combination of products for an order, try the [genetic algorithm example](genetic.html).
