module

public import Horizontal
public import SegalSpaces

/-!
# Comparing the Joyal and Rezk model structures

The two model structures are local to the statement. In particular importing
this module does not change the default choice of fibrations on simplicial sets.
The Rezk criterion uses the vertical Reedy, inner horn and completeness tests.
-/

@[expose] public section
open CategoryTheory HomotopicalAlgebra SSet
noncomputable section
universe u

namespace Flang.Frames
open Recognition

/-- Both identifications and the comparison, with no factorization,
endpoint extension or Reedy pairing hypothesis. -/
theorem standard_models :
    letI := simplicialModel Smith.Closure.factor.{u}
    letI := frameModel Smith.Horizontal.factor.{u}
    Models.{u} ∧ ReedyPairing.{u} ∧
      (∀ X : SSet.{u}, IsFibrant X ↔ Quasicategory X) ∧
      (∀ W : Space.{u}, IsFibrant W ↔ Rezk.CompleteSegalSpace W) ∧
      QuillenEquivalence.{u} := by
  let _ := simplicialModel Smith.Closure.factor.{u}
  let _ := frameModel Smith.Horizontal.factor.{u}
  have rule := tested_reedy Smith.Closure.factor.{u}
  have models := recognize Smith.Closure.factor Smith.Horizontal.factor rule
  exact ⟨models, rule, models.joyal, fun W =>
    (space_fibrancy Smith.Horizontal.factor W).trans (Rezk.complete_segal W),
    models_equivalence models⟩

end Flang.Frames
end
end

#print axioms Flang.Frames.standard_models
