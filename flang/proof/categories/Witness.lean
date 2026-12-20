module

public import Saturation
public import Endpoints

@[expose] public section
open CategoryTheory SSet
universe u

namespace Flang.Frames.Recognition.Smith

/-- A quasicategory replacement with countably many dependencies per simplex.
Restriction to a subcomplex closed under these dependencies still satisfies
the categorical equivalence test. -/
structure Replacement (X : SSet.{u}) where
  R : SSet.{u}
  j : X ⟶ R
  mono : Mono j
  quasicat : Quasicategory R
  weak : categorical j
  need : ∀ n : Index, R.obj n → ∀ m : Index, Set (R.obj m)
  small : ∀ n y m, (need n y m).Countable
  good : ∀ T : R.Subcomplex, (∀ n y, y ∈ T.obj n → ∀ m, need n y m ⊆ T.obj m) →
    ∃ k : (T.preimage j).toSSet ⟶ T.toSSet,
      k ≫ T.ι = (T.preimage j).ι ≫ j ∧ categorical k

end Flang.Frames.Recognition.Smith
end
