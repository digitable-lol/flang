# Categories and functors

**Reading the map.** In the [quasi-category lesson](category-map.html#topic/higher)
select “inner horn”. Two lift trips give two sides of a triangle. Restore
the direct trip and watch the TypeScript result change. In the
[sheaf lesson](category-map.html#sheaf), find out why two cameras must agree
on one bowl. Array indices start at zero. The second camera's first entry
is for bowl 1.

Choose a topic on the [category theory map](category-map.html).
In Practice, edit a function and compare two paths in a diagram.
In List, look up a theorem by name and follow the link to its proof.

Use a `.flang` program to implement operations on objects and arrows.
Run `flang check --proof` to see which laws the compiler proved, which
it tested on examples and which it could not check.

The [hands-on guide](learning.html) turns questions about quantifiers and bounds into flang programs.

## First lesson

Open [Where is Pip?](category-map.html#associations/basic).
Choose a kitten. The middle column shows its chair and the room that chair
is in. The last column holds your prediction. Update the room and click
Check. Now seat two kittens on the same chair. Could they end up in different
rooms?

Switch to Practice. The diagram keeps your seating plan. Here `A` is the set
of kittens, `B` the chairs and `C` the rooms. The arrow `f : A → B` specifies
the whole seating plan. The value `f(1)` is one chair. Read `g ∘ f` from right
to left. Look up a chair with `f`, then a room with `g`. Each object in this
example is a whole set. In other categories arrows may be paths or may
simply record an order relation.

| Try next | What to look for |
|---|---|
| [Mixed-up tags](category-map.html#associations/groupoid) | Why some functions have no inverse |
| [Favourite chairs](category-map.html#associations/karoubi) | Find every seat with `e(x) = x` and check `e ∘ e = e` |
| [Daily menu](category-map.html#associations/closed) | Turning a function of two arguments into a function returning a function |
| [A shared bowl](category-map.html#associations/limits/binary-product) | A lower bound versus a greatest lower bound |
| [Round up](category-map.html#associations/monad/basic) and [round down](category-map.html#associations/comonad) | A monad and a comonad on the same chain |
| [Two cameras](category-map.html#associations/sheaf) | Compatibility of observations on an overlap |

Lesson offers a hint and a worked solution for the starting data.
Practice lets you edit every input. Copy the page address to share the
current values. Your browser stores the list of solved problems locally.
The library panel links to a formal statement or construction checked
by the kernels.

## Removing an intermediate list

A warehouse has orders of 2, 0 and 3 boxes. Each box needs two labels,
with one spare pair per order. First count the pairs `[3, 1, 4]`, then
the labels `[6, 2, 8]`. Or compute `2 × (x + 1)` per order in one pass.
The composition law for the list functor gives the same result.

What changes if the first step reserves boxes and the second starts a
printer? Compare the order of the four events for two orders.
The [worked example in Russian](https://github.com/digitable-lol/flang/blob/main/docs/ct/map-fusion/README.ru.md)
shows both logs and how to check the two functor laws in flang.

## Translate a rule into logic

A courier checks three orders. Ship an order if it has at least one line
and every line is ready. Start with the [box puzzle](category-map.html#associations/quantifiers).
The [flang handbook](learning.html) implements both checks.

Let `X` be the lines and `Y` the orders. The function `f : X → Y` assigns
each line to its order. The fibre over `y` contains every `x` such that
`f(x) = y`. Predicate `P` picks ready lines and `Q` picks paid orders.
In the category of predicates an arrow `A ≤ B` means that `A` implies
`B` at every input.

| Question | Expression | How to refute it |
| --- | --- | --- |
| Is the order for this line paid? | `f*Q(x) = Q(f(x))` | Check its parent order |
| Is any line ready? | `∃f P(y)` | Find no ready line in the entire fibre |
| Is every line ready? | `∀f P(y)` | Find one delayed line in the fibre |
| Can it ship? | `∃f ⊤ ∧ ∀f P` | Show that the fibre is empty or find a delay |

`⊤` holds for every line. For the [empty order](category-map.html#practice/quantifiers?v=001110101),
`∀f P` holds and `∃f ⊤` fails. Fix only the last bit of `S`.
Now open the [order with a delay](category-map.html#practice/quantifiers?v=001100100).
It has a ready line. Why must it stay in the warehouse?

### Choose a quantifier

The manager wants every ready line to be paid for. Test `P ≤ f*Q`
on lines or `∃f P ≤ Q` on orders. If a ready line exists, apply the
first rule to it. In the other direction, use that same line to show that its order contains a ready line.

Reverse the arrow. Now every line of a paid order must be ready.
This gives `f*Q ≤ P` or equivalently `Q ≤ ∀f P`. The two
[adjunctions](category-map.html#quantifiers) fit together as
`∃f ⊣ f* ⊣ ∀f`. Recall the direction by asking which side needs one
example and which must handle an arbitrary line.

### Move a filter

Find paid orders with a ready book. Filter orders by payment or mark
their lines before grouping. [Frobenius reciprocity](category-map.html#quantifiers)
gives `∃f (P ∧ f*Q) = (∃f P) ∧ Q`. Payment is constant across the fibre.

Try replacing payment with “the book is a hardback”. Only the paperback
is ready and the hardback is still in print. Both properties occur but no
book satisfies both. Separate searches can find different books.

Now select a store. If the report includes all the lines of each selected
order, check readiness before or after selecting the orders.
This is [base change](category-map.html#predicate-change).
Drop a delayed line from the report. The answer to `∀` can change.
For `∃`, drop the only ready line. Which hypothesis failed in both cases?
Some members of the original fibre no longer appear in the report.

### Design an access rule

Let `A` mean “on shift”, `B` mean “has a permit”, and `C` mean “may open
the warehouse”. Proving `A ∧ B ≤ C` amounts to proving `A ≤ (B ⇒ C)`.
Given someone on shift, build a function that takes a permit and returns
authorization. Conversely, apply the function to the permit in a pair.
This is [implication as a right adjoint](category-map.html#predicate-order).

Tomorrow reconstruct the three rules from memory using project members
instead of books. Compare your results with [Steve Awodey's notes](https://awodey.github.io/catlog/notes/catlogdraft.pdf#page=176)
and the definition of a [hyperdoctrine](https://ncatlab.org/nlab/show/hyperdoctrine).

## Five advanced problems

For each problem predict the outcome on paper. Then change one assumption.
Two separate Lean projects check the general statements indicated below.
See the [instructions and dependencies](https://github.com/digitable-lol/flang/blob/main/docs/ct/categories.md)
to repeat the checks from source.

### When does the route matter?

A shop can send a book through either of two warehouses. Both deliver to
the same buyer. Existence gives one yes. Counting routes requires both
choices of warehouse. For a discrete category of warehouses `B`, composing
[profunctors](category-map.html#practice/profunctor) collects pairs of
legs with a common warehouse. In general the coend `∫ᵇ P(a,b) × Q(b,c)`
identifies moving a warehouse arrow between the two factors.

Add a carrier and a pickup point. Follow both routes around the pentagon
to regroup four legs. Both give the same canonical comparison.
[Relations.coherence](https://github.com/digitable-lol/flang/blob/main/flang/proof/categories/Applications.lean) works for any length and any inserted
units. A manual exchange of two warehouses falls outside this claim.

### Compare models of higher categories

Start with two objects and one irreversible arrow `0 → 1`. In the
[nerve](category-map.html#practice/horn) a string of arrows determines
a unique simplex. A quasi-category requires inner horn fillers but may
allow choices. Mark the edges invertible in the homotopy category. Only
identities get marked here. Add an inverse and impose both inverse laws.
Now every edge is marked.

| Model | What to track | Comparison |
| --- | --- | --- |
| Simplicial category | Mapping spaces between fixed objects | Take nerves degree by degree. Transitions in column zero are bijections |
| Naturally marked quasi-category | Edges representing equivalences | Forget the marks. They are uniquely recoverable and all simplicial maps preserve them |
| Complete Segal space | Spaces of strings, including a space of objects | Given a quasi-category `X`, take `W(m,n) = Hom(Δ[m] × E[n], X)`, where `E[n]` is the nerve of the groupoid with one arrow between each pair of its `n + 1` objects |

Set `n = 0` to get `W(m,0) = Xₘ`. At `m = 0, n = 1` you see an invertible
link between objects. Such a link between 0 and 1 exists only in the second
example. For an ordinary nerve compute `W(m,−)` as the nerve of the groupoid
of strings and natural isomorphisms.

[Diagrams and Markings](https://github.com/digitable-lol/flang/blob/main/flang/proof/categories/Applications.lean) check the first two comparisons.
The first gives strict Segal rows and recovery of the diagram. This alone
does not imply completeness. [Frames.retract](https://github.com/digitable-lol/flang/blob/main/flang/proof/categories/Applications.lean) implements the
third formula. The zeroth row is naturally isomorphic to `X`. The comparison
is therefore faithful and reflects isomorphisms.

**How do we turn the table back into strings?** Pick an element `x` of
`W(m,n)` and label each of its `m + 1` vertices with a number from 0 to
`n`. For `m = n = 1`, try listing all four labellings. Even `(1,0)` is
allowed because the groupoid `E[1]` has a reverse arrow. Remove that
arrow and the only labels left are `(0,0)`, `(0,1)` and `(1,1)`.

The functor `t!` collects these pairs and identifies two ways to reindex
them. You can move to another row of the table or transport the labels
along the same map. If all rows are `A` and the transition maps are
identities, send every label to 0. Each class then gives exactly one
simplex of `A`.

[The Lean proof](https://github.com/digitable-lol/flang/blob/main/flang/proof/categories/Comparison.lean) checks this calculation in `collapse`. A weak equivalence becomes invertible when we pass to the homotopy
category. For example, collapse the two objects of `E[1]` to a point.
Either object gives a way back, and there is a unique isomorphism
between the choices. Collapsing the ordinary arrow `0 → 1` without
an inverse would lose the distinction between its objects.

The adjunction `adj` gives two ways to express a problem. For a quasi-category
`X`, a map `t! W → X` is a weak equivalence exactly when the corresponding
map `W → t^! X` is. This tests whether a translation preserves an object
up to homotopy. In [standard_models](https://github.com/digitable-lol/flang/blob/main/flang/proof/categories/StandardModels.lean)
Lean checks this criterion for the Joyal and Rezk models.
See [Joyal and Tierney, Theorem 4.12](https://arxiv.org/abs/math/0607820).

**What can we check with two labels?** Suppose `a` assigns an answer to
each of the labels 0 and 1, and `v` is the selected label. Replacing `a`
with the constant function at `a(v)` preserves the selected answer. Can
we recover the original function up to homotopy? In `E[1]` the transition
between the labels is invertible. This lets us move from the constant
function back to the original one. Try this with only the arrow `0 → 1`
and `v = 1`. Which arrow is missing?

[Transport.lean](https://github.com/digitable-lol/flang/blob/main/flang/proof/categories/Transport.lean) works with any number of labels. Its
`comparison_test` proves that two tests on homotopy classes agree.

**Why switch from arrows to tables?** Start with two steps `x → y → z`.
In a quasi-category you can fill the triangle. A complete Segal space
lets you study the space of all such choices at once. This space is
contractible. The composite can vary, and the choices are related by
coherent deformations.

| What to check in Lean | Where to look |
| --- | --- |
| Every map on either side admits two factorizations. | [Second factorizations](https://github.com/digitable-lol/flang/blob/main/flang/proof/categories/Horizontal.lean) |
| Which objects are quasi-categories or complete Segal spaces? | [Inner horns](https://github.com/digitable-lol/flang/blob/main/flang/proof/categories/Endpoints.lean) and [Segal and completeness conditions](https://github.com/digitable-lol/flang/blob/main/flang/proof/categories/SegalSpaces.lean) |
| When does gluing rows preserve a weak equivalence? | [Reedy pairing](https://github.com/digitable-lol/flang/blob/main/flang/proof/categories/ProductRule.lean) for monomorphisms and weights with compatible faces |

For vertically Reedy fibrant spaces the [inner horn and spine conditions
are equivalent](https://github.com/digitable-lol/flang/blob/main/flang/proof/categories/SpineCriterion.lean).
It suffices to check chains of length two and above. Start with two steps in
`0 ≤ 1 ≤ 2` on the [map](category-map.html#horn). In this order the triangle
is unique.

**When is one row enough?** Draw the comparison of two tables.
The horizontal arrows compare the tables. The vertical arrows take
row 0 to row `n`.

```text
A₀ ──f──→ B₀
│         │
i         j
↓         ↓
Aₙ ──g──→ Bₙ
```

Assume `i` and `j` are weak equivalences and `j ∘ f = g ∘ i`.
If `f` is a weak equivalence, what can you conclude about `g`?
The composite `j ∘ f` is a weak equivalence, so `g ∘ i` is one too.
Now apply two out of three to `i`, `g` and `g ∘ i`. Try the argument
backwards. The [flang module](category-map.html#model) checks both
directions and extends the result to all rows.

### Glue two schedules

One shift schedule covers Monday and Tuesday, another Tuesday and Wednesday.
[Change Tuesday's assignment](category-map.html#practice/sheaf).
There is a unique combined schedule exactly when they agree on the overlap.
A sheaf provides compatible restrictions and such gluing.

In a topos of sheaves on a space, a proposition can hold on only part
of an open set. On the real line consider `U = (0, ∞)`. Its negation is
the interior of its complement, `(-∞, 0)`. The union with `U` misses zero.
This shows why excluded middle needs justification in the internal logic
of a topos.

[Sites.present and Sites.classify](https://github.com/digitable-lol/flang/blob/main/flang/proof/categories/Applications.lean) give the category of sheaves
of sets on a site and its subobject classifier. In general a truth value
is a closed sieve.

### When to add inverse paths

Try filling an outer horn with edges `0 → 1` and `0 → 0` in the nerve
of `0 ≤ 1`. You need the missing arrow `1 → 0`. This nerve is a
quasi-category. It fails fibrancy in the Kan–Quillen model even though
its realization is a contractible interval.

Find the diagonal in the [lifting problem](category-map.html#practice/model).
Now consider a map to the point. In [KanQuillen.replace](https://github.com/digitable-lol/flang/blob/main/flang/proof/quillen/KanQuillen.lean)
factorization gives a weak equivalence into a fibrant object in which
every horn fills. This model compares homotopy types of spaces. Passing
to it can lose the direction of an irreversible arrow.

### Detect information loss

Take two complexes concentrated in degree zero and multiply the integers
by two. The cone has differential `ℤ → ℤ` from degree −1 to degree zero.
Its kernel vanishes and its cokernel is `ℤ/2ℤ`. Parity survives.
Replace two with one. Both cohomology groups vanish.

Compare the [quasi-isomorphism exercise](category-map.html#practice/derived).
The distinguished triangle `K → L → Cone(f) → K[1]` records the defect
of the map. In the derived category the cone vanishes exactly when `f` is
a quasi-isomorphism. [Cones.complete](https://github.com/digitable-lol/flang/blob/main/flang/proof/categories/Applications.lean) completes even an arrow
given only after localization.

## When to use a `.ttsrc` module

Choose the type theory library to prove a theorem for every category
satisfying given assumptions. An arrow from `A` to `B` belongs to
`Hom(A, B)`. Composition of `f : A → B` with `g : B → C` produces
`g ∘ f : A → C`. This type checks the endpoints. A proof of associativity
must also show that both ways of composing three arrows are equal.

For example, the groupoid module proves that the inverse of an identity
arrow is the identity. To check it, follow the
[build instructions for the type theory library](https://github.com/digitable-lol/flang/blob/dev/docs/flang/type-theory-library.ru.md)
(in Russian). Then run the command below from the repository root.
Pass the dependencies first and the module to check last.

```sh
lib=flang/tt/library
plan=flang/tt/tools/check-library.fscript
PATH="$PWD/bootstrap:$PATH" flang io "$plan" --plan Проверка --timeout 1200000 -- \
  "$lib/logic/basic.ttsrc" "$lib/category/basic.ttsrc" \
  "$lib/category/isomorphism.ttsrc" "$lib/category/mono-epi.ttsrc" \
  "$lib/category/groupoid.ttsrc"
```

The command produces a `.ttr` proof record. The flang and Lean kernels
check it independently. Look for the last line of `result`.

```text
flang/tt/library/category/groupoid.ttsrc: ПРОВЕРЕНО — объявлений 78; аксиомы: Quot.sound (оба ядра)
```

The final marker `(оба ядра)` means both kernels accepted the record.
The count includes declarations from the dependencies. The line also
lists the axioms used, here `Quot.sound`.

The [category theory guide](https://github.com/digitable-lol/flang/blob/dev/docs/ct/categories.md)
(in Russian) works through the Grothendieck construction. Given a
pseudofunctor `F : C → Cat`, the category `∫ F` has objects `(c, x)`
with `x` in `F(c)`. The arrow `(f, id)` from `(c, x)` to
`(d, F(f)(x))` is a cocartesian lift of `f : c → d`. Every arrow from
`(c, x)` over `g ∘ f` factors uniquely through this lift by an arrow
over `g`.

## Comparing definitions

A [monad in spans](category-map.html#practice/span-equivalence) encodes
composition by multiplication. In the example with one object, edit
the multiplication table of two arrows. Which entries are fixed by
the unit laws? How many choices remain for the square of the other arrow?

In the [nerve of a category](category-map.html#practice/nerve-segal),
three consecutive edges determine all diagonals of a tetrahedron.
After changing edge `12`, check faces `012` and `123` first, then `023`
and `013`. The two answers for edge `03` agree by associativity.
The [Lean proof](https://github.com/digitable-lol/flang/blob/dev/flang/proof/lean/Segal.lean)
characterizes nerves of ordinary categories by the Segal maps in every degree.

## Diagram exercises

| Exercise | Question |
|---|---|
| [Interchange](category-map.html#practice/bicategory) | Do the two composites of four 2-cells agree? |
| [Inner horn](category-map.html#practice/horn) | Which edge completes a triangle in the nerve of an order? |
| [Sheaf](category-map.html#practice/sheaf) | When do two local functions glue to a single function? |
| [Topos of sets](category-map.html#practice/topos) | How can you recover a subset from its characteristic function? |
| [Lift](category-map.html#practice/model) | Which diagonal makes both triangles commute? |
| [Localization](category-map.html#practice/localization-functor) | When does a chosen arrow admit an inverse in sets? |
| [Derived category](category-map.html#practice/derived) | Can a quasi-isomorphism have noninvertible components? |

Counterexample changes one entry. Expand the checks below the diagram
to see every comparison. The page address stores the current values.
The browser checks a particular finite example. For a general theorem,
open the linked source module alongside the exercise.

The remaining examples use `.flang` programs.

## What the library establishes

The nLab entry on [categories](https://ncatlab.org/nlab/show/category)
collects definitions and examples from several areas of mathematics.
For a first course see Tom Leinster’s
[Basic Category Theory](https://www.maths.ed.ac.uk/~tl/bct/).
Each link in the table opens a module on the map. A module may give
axioms for a structure or prove consequences of those axioms.
The exercise shows one finite case.

| Topic | flang library | Conditions and independent checks |
|---|---|---|
| [EI-categories](category-map.html#endomorphism) | If every endomorphism is invertible, a return arrow makes the original arrow an isomorphism | The return arrow need not itself be the inverse |
| [Topological spaces](category-map.html#open-discrete) | Continuous maps give the arrows of Top. The discrete topology functor is left adjoint to the forgetful functor | Constructing the fundamental groupoid would also require paths and homotopies |
| [Exponentials](category-map.html#closed) | Currying and uncurrying are inverse | The products and the exponential must exist |
| [Comonads](category-map.html#comonad-category) | The co-Kleisli category and the [adjunction for coalgebras](category-map.html#comonad-algebra) are constructed | Rounding down is a special case on a chain |
| [Profunctors](category-map.html#profunctor) | A functor induces profunctors in both directions | Lean compares structural paths of any length via the free bicategory |
| [Coends](category-map.html#coend) | Comparison maps for two coends are inverse. The [co-Yoneda lemma](category-map.html#coend-yoneda) gives a unique factorization | A universal property alone does not ensure every coend exists |
| [Quasi-categories](category-map.html#horn-retract) | Horn filling passes to retracts | Lean checks degreewise nerves, natural markings and the adjunction. The Joyal and Rezk models are Quillen equivalent |
| [Sheaves](category-map.html#sheaf-retract) | On any site a retract of a sheaf in presheaves is a sheaf | Lean gives the topos of sheaves of sets on an arbitrary site within the stated universe bounds |
| [Model categories](category-map.html#model) | Lifting properties and a criterion for detecting weak equivalences at one component | Lean checks the Kan–Quillen structure and a Quillen equivalence with spaces |
| [Derived categories](category-map.html#derived) | Cohomology factors through localization at quasi-isomorphisms | Lean characterizes distinguished triangles by mapping cones up to isomorphism |

For the passage from two variables to coends, see Fosco Loregian’s
[Coend calculus](https://arxiv.org/abs/1501.02503). Compare the identification in
[Two labels, one parcel](category-map.html#associations/coend-yoneda)
with the [co-Yoneda formula](https://ncatlab.org/nlab/show/co-Yoneda%2Blemma).

## What the compiler does with each declaration

| Declaration | What the compiler does |
|---|---|
| `монада` | the kernel attempts to prove three laws. The compiler searches for a counterexample among the examples |
| statements about `отобразить` (map) over a list | identity and fusion of two maps are proved by the kernel |
| `функтор`, `преобразование` | the laws are handed to the kernel as statements; the report names each unproved one |
| `моноид` | the laws are handed to the kernel as statements; over `число` and `строка` they are not proved and are checked on tests only |
| `категория` with equality, `изоморфизм` | the laws are checked on tests only; the report names the number of values |
| `категория` without equality | the laws are not checked; `flang check` says so and exits with code 2 |
| `закон` (law) on a morphism | its examples are run by `flang test` |

If no violation was found, check the status of each law.

| Answer | What it means |
|---|---|
| proved | the kernel derived the law for all values of the type |
| checked on tests only | the law was computed on the values from the examples, with no violations |
| not checked | required information such as morphism equality is missing. Exit code 2 |

In the compiler output the three answers look like this:

```text
закон «Возможно — левая единица» — доказано сведением цели с телом функции: …
монада «Возможно»: сетка 3 значений, троек 3, нарушений 0 — ПОСЧИТАНО НА СЕТКЕ, не доказано
категория «Отгрузки»: НЕ СЧИТАЛАСЬ — своего равенства не объявлено: …
```

The first line says "proved", the second "computed on a grid, not proved", the
third "not computed: no equality of its own is declared". The word `сетка`
(grid) in the output is the finite set of values taken from the examples. The
word `носитель` (carrier) is the type of the values of a monoid or a monad.

## A monad

A monad is declared by a type and two functions: `возврат` (return) and
`соединение` (join). The file `maybe.flang`:

```flang
модуль «Maybe»

тип «Возможно» от «А»
  вариант «Ничего»
  вариант «Нечто» содержит значение: «А»

тотальная функция «Обернуть» от «А»
  принимает значение: «А»
  возвращает «Возможно» от «А»
  пример «число в обёртке»
    дано значение равно 5
    ожидается вариант «Нечто» с значение равным 5
  вариант «Нечто» с значение равным значение

тотальная функция «Сплющить» от «А»
  принимает вложенное: «Возможно» от («Возможно» от «А»)
  возвращает «Возможно» от «А»
  пример «две обёртки становятся одной»
    дано вложенное равно вариант «Нечто» с значение равным (вариант «Нечто» с значение равным 5)
    ожидается вариант «Нечто» с значение равным 5
  пример «пустое остаётся пустым»
    дано вложенное равно вариант «Ничего»
    ожидается вариант «Ничего»
  разбор вложенное
    случай вариант «Ничего»
      то вариант «Ничего»
    случай вариант «Нечто» с значение как внутри
      то внутри

монада «Возможно» от «А»
  возврат «Обернуть»
  соединение «Сплющить»
```

```text
$ flang check maybe.flang --proof --explain; echo "код $?"
…
законы как утверждения (ядро судит о ВСЕХ значениях носителя, а не о написанных):
  закон «Возможно — левая единица» — доказано сведением цели с телом функции: …
  закон «Возможно — правая единица» — доказано индукцией по «Возможно»: …
  закон «Возможно — ассоциативность связывания» — доказано индукцией по «Возможно»: …
  законов утверждениями 3: доказано ядром 3, не доказано 0
…
код 0
```

The kernel proves left identity, right identity and associativity.
Use `--proof --explain` to see a result for each law. Running
`flang check maybe.flang` gives a shorter report for the monad.

```text
монада «Возможно»: сетка 3 значений, троек 3, нарушений 0 — ПОСЧИТАНО НА СЕТКЕ, не доказано
```

This line reports only the checks on values from examples.
Provide examples for `возврат` or `соединение`. If neither function
has examples, the compiler reports `FLANG_MONAD`.

## The list functor

`отобразить` has two laws: mapping with the identity does not change the list,
and two maps in a row equal one. Both are written as statements, and the kernel
proves them. The file `listmap.flang`:

```flang
модуль «List functor»

утверждение «отображение тождеством не меняет список»
  для всех а: список числа
  утверждаем (отобразить а как э → э) равен а

утверждение «два отображения есть одно»
  для всех а: список числа
  утверждаем ((отобразить (отобразить а как э → э плюс 1) как э → э умножить на 2)
    равен (отобразить а как э → (э плюс 1) умножить на 2))
```

```text
$ flang check listmap.flang --proof; echo "код $?"
модуль «List functor»: функций 0, завершение доказано у 0
утверждение «отображение тождеством не меняет список» — доказано
утверждение «два отображения есть одно» — доказано
итог: постусловий и утверждений 2 — доказано 2, проверено только на тестах 0, не доказано 0
…
код 0
```

## A monoid

A monoid is declared by three lines: `носитель` (carrier), `операция`
(operation), `единица` (unit). The line `обратный элемент` (inverse) turns the
monoid into a group. The language has no separate word for a group. The file
`monoid.flang`:

```flang
модуль «Monoids»

тотальная функция «Сложить»
  принимает первое: число, второе: число
  возвращает число
  пример «два числа»
    дано первое равно 2
    дано второе равно 3
    ожидается 5
  первое плюс второе

тотальная функция «Обратить»
  принимает значение: число
  возвращает число
  пример «положительное»
    дано значение равно 3
    ожидается -3
  0 минус значение

моноид «Сумма»
  носитель число
  операция «Сложить»
  единица 0
  обратный элемент «Обратить»

тотальная функция «Склеить»
  принимает первая: строка, вторая: строка
  возвращает строка
  пример «две части»
    дано первая равно "аб"
    дано вторая равно "вг"
    ожидается "абвг"
  соединить первая с вторая

моноид «Склейка»
  носитель строка
  операция «Склеить»
  единица ""
```

```text
$ flang check monoid.flang; echo "код $?"
моноид «Сумма»: сетка 5 значений, троек 125, нарушений 0 — ПОСЧИТАНО НА СЕТКЕ, не доказано
моноид «Склейка»: сетка 4 значений, троек 64, нарушений 0 — ПОСЧИТАНО НА СЕТКЕ, не доказано
…
код 0
```

The compiler tried 5³ triples for addition and 4³ for concatenation.
A law may still fail for inputs outside those samples.

```text
$ flang check monoid.flang --proof --explain; echo "код $?"
…
  закон «Сумма — ассоциативность» — ядром НЕ доказан и доказан не будет: носитель — двоичное «число» …
…
  законов утверждениями 8: доказано ядром 0, не доказано 8
…
код 3
```

There are five laws for «Сумма» with its inverse and three for
«Склейка». All eight remain unproved, so the exit code is 3.

For «Сумма», rounding breaks associativity. Take `a = 2⁵³`, `b = 1`
and `c = −2⁵³`. In binary64, `a + b` rounds to `a`. This gives
`(a + b) + c = 0`, whereas `a + (b + c) = 1`. Use `точное целое`
(exact integer) for the kernel to prove the laws of integer addition.

## A category

A [category](https://ncatlab.org/nlab/show/category) has objects and
morphisms between them. For `f : A → B` and `g : B → C`, the composite
`g ∘ f` goes from `A` to `C`. Composition must be associative. Each
object has an identity morphism that leaves other morphisms unchanged
under composition.

| Law | Equation |
| --- | --- |
| Identity at the source | `f ∘ id_A = f` |
| Identity at the target | `id_B ∘ f = f` |
| Associativity for `h : C → D` | `h ∘ (g ∘ f) = (h ∘ g) ∘ f` |

In `shipments.flang` the objects are types for orders, shipments and
invoices. The morphisms are functions or compositions of functions.
For each type, give the compiler a function that compares two values.
It uses this equality to compare the results of applying morphisms
to the inputs from the examples.

```flang
модуль «Shipments»

объект «Заказ»
  сумма является числом

объект «Отгрузка»
  номер является числом

объект «Накладная»
  итог является числом

тотальная функция «Отгрузить заказ»
  принимает заказ: «Заказ»
  возвращает «Отгрузка»
  запись «Отгрузка» с номер равным заказ.сумма

тотальная функция «Выписать накладную»
  принимает отгрузка: «Отгрузка»
  возвращает «Накладная»
  запись «Накладная» с итог равным отгрузка.номер

тотальная функция «Заказы равны»
  принимает первый: «Заказ», второй: «Заказ»
  возвращает признак
  первый.сумма равен второй.сумма

тотальная функция «Отгрузки равны»
  принимает первая: «Отгрузка», вторая: «Отгрузка»
  возвращает признак
  первая.номер равен вторая.номер

тотальная функция «Накладные равны»
  принимает первая: «Накладная», вторая: «Накладная»
  возвращает признак
  первая.итог равен вторая.итог

морфизм «отгрузить» из «Заказ» в «Отгрузка»
  даёт «Отгрузить заказ»
  закон «номер отгрузки берётся из суммы заказа»
    пример «обычный заказ»
      дано заказ равно запись «Заказ» с сумма равным 500
      ожидается запись «Отгрузка» с номер равным 500
    пример «пустой заказ»
      дано заказ равно запись «Заказ» с сумма равным 0
      ожидается запись «Отгрузка» с номер равным 0

морфизм «выписать» из «Отгрузка» в «Накладная»
  даёт «Выписать накладную»
  закон «итог накладной равен номеру отгрузки»
    пример «обычная отгрузка»
      дано отгрузка равно запись «Отгрузка» с номер равным 500
      ожидается запись «Накладная» с итог равным 500

морфизм «оформить» это «выписать» после «отгрузить»

единица «Заказ»
единица «Отгрузка»
единица «Накладная»

категория «Отгрузки»
  морфизм «отгрузить»
  морфизм «выписать»
  морфизм «оформить»
  объект «Заказ» даёт «Заказы равны»
  объект «Отгрузка» даёт «Отгрузки равны»
  объект «Накладная» даёт «Накладные равны»
```

| Line | What it means |
|---|---|
| `морфизм … из … в …` | declares a morphism between two objects |
| `даёт` on a morphism | names the function that computes it |
| `закон` on a morphism | examples that `flang test` runs |
| `это … после …` | the composition of two morphisms |
| `единица «Заказ»` | the identity morphism of the object |
| `объект … даёт …` in a category | names the equality function for the values of the object; equality of morphisms is derived from it |

```text
$ flang check shipments.flang; echo "код $?"
категория «Отгрузки»: сетка 5 значений на 3 объектах, троек стрелок 0, нарушений 0 — ПОСЧИТАНО НА СЕТКЕ, не доказано
модуль «Shipments»: функций 5, из них с доказанным завершением 5; типов 3
shipments.flang: проверено — доказано 0, проверено только на тестах 0, не доказано 0 (постусловий и утверждений 0); замечаний нет
код 0
```

On the values from the examples the compiler checks:

| For | What is checked |
|---|---|
| a category | the declared equality is reflexive, symmetric and transitive |
| a category | composition preserves equality |
| a category | composition is associative |
| a transformation | the square commutes |
| an isomorphism | the forward and the inverse morphisms undo each other |

Read the counts as well as the exit code. This report lists five
values across three objects, but `троек стрелок 0` means there were
no composable triples of morphisms to test. Exit code 0 therefore
gives no evidence for associativity in this run.

For a pair of inverse morphisms, see [Isomorphism](#isomorphism).

## A violated law

A violated law is an error with exit code 1. In `shipments.flang`, replace the
body of the function «Заказы равны» with `первый.сумма не больше второй.сумма`.
Such an "equality" is not symmetric, and the compiler shows a pair of values:

```text
$ flang check shipments.flang; echo "код $?"
категория «Отгрузки»: сетка 5 значений на 3 объектах, троек стрелок 0, нарушений 1 — ПОСЧИТАНО НА СЕТКЕ, не доказано; оборвано: объявленное равенство не эквивалентность: …
…
FLANG_EQUALITY_NOT_SYMMETRIC в файле shipments.flang, строка 60, столбец 1: категория «Отгрузки»: равенство на «Заказ» не симметрично: {"сумма":500} и {"сумма":0} — нет, а {"сумма":0} и {"сумма":500} — да
shipments.flang: не проверено — замечаний 1
код 1
```

On such a file the command `flang emit` creates no file and exits with code 1:

```text
flang emit: печать отменена — программа не проходит проверку, замечаний 1.
```

The word `печать` (printing) in the output is code generation; the line says
it was cancelled because the program does not pass the check.

The compiler also checks the structure of the declarations:

| Error | Code |
|---|---|
| equality is not symmetric | `FLANG_EQUALITY_NOT_SYMMETRIC` |
| a composition is built from a morphism the category does not have | `FLANG_CATEGORY_NOT_CLOSED` |
| a transformation square does not commute | `FLANG_TRANSFORM_NOT_NATURAL` |
| a monad has no example at all | `FLANG_MONAD` |

Each of the four errors gives exit code 1.

A category without the lines `объект … даёт …` is not checked. The compiler
reports that no equality is declared and exits with code 2:

```text
категория «Отгрузки»: НЕ СЧИТАЛАСЬ — своего равенства не объявлено: равенство стрелок не выразимо, ассоциативность не считана
```

## A functor and a transformation

The compiler hands the laws of a functor and of a transformation to the kernel
as statements. How many of them are proved is shown by
`flang check --proof --explain`. For the file `flang/ct/yoneda-preorder.flang`
in the repository it is the line:

```text
  законов утверждениями 9: доказано ядром 9, не доказано 0
```

The full form of every declaration and all the error codes are described in the
file `docs/ct/spec.md` in the repository. Examples are in the directory
`flang/ct/`.

## Isomorphism

A payment can be converted to a receipt and recovered from it.
The `isomorphism` declaration relates two morphisms. If `f` issues
a receipt and `g` recovers the payment, then `g(f(p)) = p` for each
payment `p` and `f(g(r)) = r` for each receipt `r`. The example
preserves both the amount in cents and the refund flag.

Run the next three programs from a repository checkout.

```sh
cd docs/examples/reference/en/
flang test orders-and-payments.flang
flang test order-pairs.flang
flang test order-circles.flang
```

All five examples in `orders-and-payments.flang` pass. The command
`flang check orders-and-payments.flang` tests the inverse laws on two
values. It exits with code 2 because the categories «Orders» and
«Payments» lack an equality declaration. This limits the checks
on the category laws.

```flang insert docs/examples/reference/en/orders-and-payments.flang
module «Orders and payments»

object «Order»
  amount is number
  cancelled is number

object «Payment»
  cents is number
  refunded is number

object «Receipt»
  cents is number
  refunded is number

total function «Cancel order»
  accepts order: «Order»
  returns «Order»
  example «a plain order is cancelled»
    given order equals record «Order» with amount equal to 500 and cancelled equal to 0
    expected record «Order» with amount equal to 500 and cancelled equal to 1
  record «Order» with amount equal to order.amount and cancelled equal to 1

total function «Refund payment»
  accepts payment: «Payment»
  returns «Payment»
  example «a plain payment is refunded»
    given payment equals record «Payment» with cents equal to 50000 and refunded equal to 0
    expected record «Payment» with cents equal to 50000 and refunded equal to 1
  record «Payment» with cents equal to payment.cents and refunded equal to 1

total function «Payment for order»
  accepts order: «Order»
  returns «Payment»
  example «units become cents»
    given order equals record «Order» with amount equal to 500 and cancelled equal to 0
    expected record «Payment» with cents equal to 50000 and refunded equal to 0
  record «Payment» with cents equal to (order.amount times 100) and refunded equal to order.cancelled

total function «Receipt for payment»
  accepts payment: «Payment»
  returns «Receipt»
  example «cents go into the receipt»
    given payment equals record «Payment» with cents equal to 50000 and refunded equal to 0
    expected record «Receipt» with cents equal to 50000 and refunded equal to 0
  record «Receipt» with cents equal to payment.cents and refunded equal to payment.refunded

total function «Payment for receipt»
  accepts receipt: «Receipt»
  returns «Payment»
  example «cents come back into the payment»
    given receipt equals record «Receipt» with cents equal to 50000 and refunded equal to 0
    expected record «Payment» with cents equal to 50000 and refunded equal to 0
  record «Payment» with cents equal to receipt.cents and refunded equal to receipt.refunded

morphism «issue» from «Payment» to «Receipt»
  gives «Receipt for payment»

morphism «by receipt» from «Receipt» to «Payment»
  gives «Payment for receipt»

morphism «cancel order» from «Order» to «Order»
  gives «Cancel order»

morphism «refund payment» from «Payment» to «Payment»
  gives «Refund payment»

identity «Order»
identity «Payment»
identity «Receipt»

category «Orders»
  morphism «cancel order»

category «Payments»
  morphism «refund payment»

isomorphism «Payment and receipt» from «Payment» to «Receipt»
  forward morphism «issue»
  inverse morphism «by receipt»

functor «Order to payment» from «Orders» to «Payments»
  object «Order» maps to «Payment» gives «Payment for order»
  morphism «cancel order» maps to morphism «refund payment»
```

## Bifunctor

The functor «Order to payment» maps an order cancellation to a payment
refund. The bifunctor «Pair» takes two orders. It maps a pair of
cancellation morphisms to a single morphism that cancels both orders.
Inspect the pair in the example to see how the operation applies to each
component.

All four examples in `order-pairs.flang` pass. Here too, the categories
lack equality declarations, so `flang check order-pairs.flang` exits
with code 2.

```flang insert docs/examples/reference/en/order-pairs.flang
module «Order pairs»

object «Order»
  amount is number
  cancelled is number

object «Payment»
  cents is number
  refunded is number

object «Order pair»
  first is «Order»
  second is «Order»

total function «Cancel order»
  accepts order: «Order»
  returns «Order»
  example «an ordinary order is cancelled»
    given order equals record «Order» with amount equal to 500 and cancelled equal to 0
    expected record «Order» with amount equal to 500 and cancelled equal to 1
  record «Order» with amount equal to order.amount and cancelled equal to 1

total function «Refund payment»
  accepts payment: «Payment»
  returns «Payment»
  example «an ordinary payment is refunded»
    given payment equals record «Payment» with cents equal to 50000 and refunded equal to 0
    expected record «Payment» with cents equal to 50000 and refunded equal to 1
  record «Payment» with cents equal to payment.cents and refunded equal to 1

total function «Cancel both»
  accepts pair: «Order pair»
  returns «Order pair»
  example «both orders are cancelled»
    given pair equals record «Order pair» with first equal to (record «Order» with amount equal to 500 and cancelled equal to 0) and second equal to (record «Order» with amount equal to 300 and cancelled equal to 0)
    expected record «Order pair» with first equal to (record «Order» with amount equal to 500 and cancelled equal to 1) and second equal to (record «Order» with amount equal to 300 and cancelled equal to 1)
  record «Order pair» with first equal to («Cancel order» of pair.first) and second equal to («Cancel order» of pair.second)

total function «Payment for order»
  accepts order: «Order»
  returns «Payment»
  example «roubles become kopecks»
    given order equals record «Order» with amount equal to 500 and cancelled equal to 0
    expected record «Payment» with cents equal to 50000 and refunded equal to 0
  record «Payment» with cents equal to (order.amount times 100) and refunded equal to order.cancelled

morphism «cancel order» from «Order» to «Order»
  gives «Cancel order»

morphism «refund payment» from «Payment» to «Payment»
  gives «Refund payment»

morphism «cancel both» from «Order pair» to «Order pair»
  gives «Cancel both»

identity «Order»
identity «Payment»
identity «Order pair»

category «Orders»
  morphism «cancel order»
  morphism «cancel both»

category «Payments»
  morphism «refund payment»

functor «Order to payment» from «Orders» to «Payments»
  object «Order» maps to «Payment» gives «Payment for order»
    field «amount» maps to field «cents»
    field «cancelled» maps to field «refunded»
  morphism «cancel order» maps to morphism «refund payment»

bifunctor «Pair» from «Orders» and «Orders» to «Orders»
  objects «Order» and «Order» map to «Order pair»
  morphisms «cancel order» and «cancel order» map to morphism «cancel both»
```

## Embeddings and intersections

Urgent and paid orders have different types. Both embeddings map into
the common type «Order», where the images can be compared. The intersection
consists of pairs with equal images. In the examples, order number 2
appears in both sets. This construction over a common object is a pullback.

All three examples in `order-circles.flang` pass. The default check
returns 0. Running `flang check order-circles.flang --proof` returns 3
because the laws of both embeddings and the intersection have been tested
on examples only.

```flang insert docs/examples/reference/en/order-circles.flang
module «Order circles»

object «Order»
  number is number
  urgency is number

object «Urgent»
  number is number

object «Paid»
  number is number

total function «Urgent order»
  accepts urgent: «Urgent»
  returns «Order»
  example «the first»
    given urgent equals record «Urgent» with number equal to 1
    expected record «Order» with number equal to 1 and urgency equal to 1
  example «the second»
    given urgent equals record «Urgent» with number equal to 2
    expected record «Order» with number equal to 2 and urgency equal to 1
  record «Order» with number equal to urgent.number and urgency equal to 1

total function «Paid order»
  accepts paid: «Paid»
  returns «Order»
  example «the second»
    given paid equals record «Paid» with number equal to 2
    expected record «Order» with number equal to 2 and urgency equal to 1
  record «Order» with number equal to paid.number and urgency equal to 1

embedding «Urgent among orders» from «Urgent» to «Order» gives «Urgent order»
embedding «Paid among orders» from «Paid» to «Order» gives «Paid order»

intersection «Urgent and paid» from «Urgent» and «Paid» to «Order»
```

## Next

- [What is proved and what is not](what-is-proved.html) — the same line drawn across the whole language.
- [Processes, supervision, distribution](processes.html)
- [Practical guide](learning.html)
