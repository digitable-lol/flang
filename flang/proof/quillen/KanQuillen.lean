import TopCatModelCategory.ModelCategorySSet

/-!
# Realization and the singular complex

This project pins Joël Riou's formalization. Its Lean version and Mathlib
revision are isolated from the other category exercises and the flang kernel.
-/

open CategoryTheory CategoryTheory.Limits HomotopicalAlgebra SSet
open SSet.modelCategoryQuillen TopCat.modelCategory
universe u

namespace Flang.KanQuillen

noncomputable def model : ModelCategory SSet.{u} :=
  SSet.modelCategoryQuillen.inst

variable {X Y : SSet.{u}}

/-- Recognize both right lifting classes on the same arrow. -/
theorem lifts (p : X ⟶ Y) :
    (SSet.modelCategoryQuillen.J.rlp p ↔ Fibration p) ∧
    (SSet.modelCategoryQuillen.I.rlp p ↔ Fibration p ∧ WeakEquivalence p) := by
  refine ⟨(SSet.modelCategoryQuillen.fibration_iff p).symm, ?_⟩
  rw [rlp_I_eq_trivialFibrations, mem_trivialFibrations_iff]

theorem cofibrations (i : X ⟶ Y) : Cofibration i ↔ Mono i :=
  SSet.modelCategoryQuillen.cofibration_iff i

/-- Factor the same map with either of the two right lifting classes. -/
noncomputable def factorBoundary (p : X ⟶ Y) :=
  MorphismProperty.factorizationData (HomotopicalAlgebra.cofibrations SSet.{u})
    (trivialFibrations SSet.{u}) p

noncomputable def factorHorn (p : X ⟶ Y) :=
  MorphismProperty.factorizationData (trivialCofibrations SSet.{u})
    (fibrations SSet.{u}) p

theorem realization (f : X ⟶ Y) :
    WeakEquivalence f ↔ WeakEquivalence (SSet.toTop.map f) :=
  SSet.modelCategoryQuillen.weakEquivalence_iff f

/-- The adjunct of any continuous map is a weak equivalence exactly
when the original map is. No fibrancy hypothesis on X is needed. -/
theorem transpose {T : TopCat.{u}} (f : SSet.toTop.obj X ⟶ T) :
    WeakEquivalence (sSetTopAdj.homEquiv X T f) ↔ WeakEquivalence f := by
  rw [Adjunction.homEquiv_unit, weakEquivalence_precomp_iff,
    TopCat.weakEquivalence_toSSet_map_iff]

theorem compare : sSetTopAdj.{u}.IsQuillenEquivalence where
  toIsQuillenAdjunction := inferInstance
  weakEquivalence_homEquiv_iff f := transpose f

/-- A boundary-lifting map splits every lifting problem with a monic
left edge. Horn lifting alone is sufficient if that edge is also weak. -/
theorem liftsAgainstMono {A B : SSet.{u}} (i : A ⟶ B) [Mono i] (p : X ⟶ Y)
    (hp : SSet.modelCategoryQuillen.I.rlp p) : HasLiftingProperty i p := by
  obtain ⟨hf,hw⟩ := (lifts p).2.mp hp
  infer_instance

theorem liftsAgainstWeakMono {A B : SSet.{u}} (i : A ⟶ B) [Mono i] [WeakEquivalence i]
    (p : X ⟶ Y) (hp : SSet.modelCategoryQuillen.J.rlp p) : HasLiftingProperty i p := by
  have : Fibration p := (lifts p).1.mp hp
  have : Cofibration i := (cofibrations i).2 inferInstance
  infer_instance

/-- Apply the small object argument to the terminal map and read off
an actual replacement, including the horn lifting property. -/
theorem replace (X : SSet.{u}) :
    ∃ (R : SSet.{u}) (i : X ⟶ R), Mono i ∧ WeakEquivalence i ∧
      SSet.modelCategoryQuillen.J.rlp (terminal.from R) := by
  let d := factorHorn (terminal.from X)
  obtain ⟨hc,hw⟩ := (mem_trivialCofibrations_iff _).mp d.hi
  refine ⟨d.Z,d.i,(cofibrations d.i).mp hc,hw,?_⟩
  rw [Subsingleton.elim (terminal.from d.Z) d.p]
  exact (lifts d.p).1.mpr ((HomotopicalAlgebra.fibration_iff _).mpr d.hp)

end Flang.KanQuillen

#print axioms Flang.KanQuillen.model
#print axioms Flang.KanQuillen.lifts
#print axioms Flang.KanQuillen.cofibrations
#print axioms Flang.KanQuillen.factorBoundary
#print axioms Flang.KanQuillen.factorHorn
#print axioms Flang.KanQuillen.realization
#print axioms Flang.KanQuillen.transpose
#print axioms Flang.KanQuillen.compare
#print axioms Flang.KanQuillen.liftsAgainstMono
#print axioms Flang.KanQuillen.liftsAgainstWeakMono
#print axioms Flang.KanQuillen.replace
