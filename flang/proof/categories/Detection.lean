module

public import Filling
public import Mathlib.AlgebraicTopology.ModelCategory.Homotopy

@[expose] public section
open CategoryTheory CategoryTheory.Limits MonoidalCategory SSet Opposite
open CategoryTheory.MorphismProperty HomotopicalAlgebra
open scoped Simplicial MonoidalCategory
noncomputable section
universe u

namespace Flang.Frames.Recognition
variable {X Y Z : SSet.{u}} [ModelCategory SSet.{u}]
  (cof : ∀ {A B : SSet.{u}} (i : A ⟶ B), Cofibration i ↔ Mono i)
  (joyal : ∀ A : SSet.{u}, IsFibrant A ↔ Quasicategory A)

namespace Detection

include cof in
theorem cofibrant (A : SSet.{u}) : IsCofibrant A :=
  (isCofibrant_iff _).mpr ((cof _).mpr inferInstance)

/-- The walking isomorphism gives a cylinder in any model with the
monomorphisms as cofibrations. -/
def walking (A : SSet.{u}) : Cylinder A where
  I := A ⊗ J
  i₀ := endAt A 0
  i₁ := endAt A 1
  π := project A
  i₀_π := rfl
  i₁_π := rfl
  weakEquivalence_π := interval cof A

include cof in
theorem realize [IsFibrant Y] {f g : X ⟶ Y} (h : LeftHomotopyRel f g) :
    ∃ t : X ⊗ J ⟶ Y, endAt X 0 ≫ t = f ∧ endAt X 1 ≫ t = g := by
  obtain ⟨P, _, ⟨h⟩⟩ := h.exists_very_good_cylinder
  have : Cofibration (boundary X) := (cof _).mpr (boundary_mono X)
  have sq : CommSq (ends P.i₀ P.i₁) (boundary X) P.π (project X) := by
    constructor
    ext m x : 4
    obtain ⟨x,⟨t⟩⟩ := x
    fin_cases t
    · exact ConcreteCategory.congr_hom (NatTrans.congr_app P.i₀_π m) x
    · exact ConcreteCategory.congr_hom (NatTrans.congr_app P.i₁_π m) x
  refine ⟨sq.lift ≫ h.h,?_,?_⟩
  · have e : endAt X 0 ≫ sq.lift = P.i₀ := congrArg (pick X 0 ≫ ·) sq.fac_left
    rw [← Category.assoc,e,h.h₀]
  · have e : endAt X 1 ≫ sq.lift = P.i₁ := congrArg (pick X 1 ≫ ·) sq.fac_left
    rw [← Category.assoc,e,h.h₁]


include cof in
/-- On a fibrant target the quotient by elementary J-homotopies agrees
with the ordinary model category homotopy relation. -/
theorem right_eq [IsFibrant Y] (f g : X ⟶ Y) :
    Quot.mk (Step X Y) f = Quot.mk _ g ↔
      RightHomotopyClass.mk f = RightHomotopyClass.mk g := by
  have := cofibrant cof X
  constructor
  · let k : Classes X Y → RightHomotopyClass X Y :=
      Quot.lift (fun t => RightHomotopyClass.mk t) (by
        rintro _ _ ⟨t⟩
        rw [RightHomotopyClass.mk_eq_mk_iff, ← leftHomotopyRel_iff_rightHomotopyRel]
        exact ⟨walking cof X, ⟨⟨t, rfl, rfl⟩⟩⟩)
    exact fun h => congrArg k h
  · rw [RightHomotopyClass.mk_eq_mk_iff, ← leftHomotopyRel_iff_rightHomotopyRel]
    intro h
    obtain ⟨t, a, b⟩ := realize cof h
    rw [← a, ← b]
    exact Quot.sound (.join t)

include cof joyal in
theorem of_weak (f : X ⟶ Y) (hf : WeakEquivalence f) : JoyalTest f := by
  intro Q hQ
  have := cofibrant cof X
  have := cofibrant cof Y
  have := (joyal Q).mpr hQ
  have h := RightHomotopyClass.precomp_bijective_of_weakEquivalence Q f
  constructor
  · intro a b e
    induction a using Quot.inductionOn with
    | _ g =>
      induction b using Quot.inductionOn with
      | _ k =>
        apply (right_eq cof g k).mpr
        apply h.1
        exact (right_eq cof (f ≫ g) (f ≫ k)).mp e
  · intro a
    induction a using Quot.inductionOn with
    | _ g =>
      obtain ⟨b,e⟩ := h.2 (.mk g)
      obtain ⟨k,rfl⟩ := b.mk_surjective
      exact ⟨Quot.mk _ k,(right_eq cof (f ≫ k) g).mpr e⟩


include cof in
theorem classes_eq [IsFibrant Y] (f g : X ⟶ Y) :
    Quot.mk (Step X Y) f = Quot.mk _ g ↔ LeftHomotopyRel f g := by
  have := cofibrant cof X
  rw [right_eq cof, RightHomotopyClass.mk_eq_mk_iff, leftHomotopyRel_iff_rightHomotopyRel]

include cof joyal in
/-- A fibration between fibrant objects passing the test has a homotopy
inverse. Lift a homotopy to make it an actual section. -/
theorem of_fibration (p : X ⟶ Y) [Fibration p] [IsFibrant Y] (hp : JoyalTest p) :
    WeakEquivalence p := by
  have := isFibrant_of_fibration p
  have := cofibrant cof X
  obtain ⟨c,e⟩ := (hp X ((joyal X).mp inferInstance)).2 (Quot.mk _ (𝟙 X))
  obtain ⟨s,rfl⟩ := Quot.exists_rep c
  have hs : LeftHomotopyRel (p ≫ s) (𝟙 X) := (classes_eq cof _ _).mp e
  have ht : LeftHomotopyRel (s ≫ p) (𝟙 Y) := by
    apply (classes_eq cof _ _).mp
    apply (hp Y ((joyal Y).mp inferInstance)).1
    apply (classes_eq cof (p ≫ s ≫ p) (p ≫ 𝟙 Y)).mpr
    simpa only [Category.assoc,Category.id_comp,Category.comp_id] using hs.postcomp p
  obtain ⟨t,t₀,t₁⟩ := realize cof ht
  have f : endAt Y 0 ≫ project Y = 𝟙 Y := rfl
  have : Cofibration (endAt Y 0) := (cof _).mpr (mono_of_mono_fac f)
  have := interval cof Y
  have := weakEquivalence_of_postcomp_of_fac f
  let sq : CommSq s (endAt Y 0) p t := ⟨t₀.symm⟩
  let r := endAt Y 1 ≫ sq.lift
  have er : r ≫ p = 𝟙 Y := by
    unfold r
    rw [Category.assoc,sq.fac_right,t₁]
  have sr : LeftHomotopyRel s r := ⟨walking cof Y,⟨⟨sq.lift,sq.fac_left,rfl⟩⟩⟩
  obtain ⟨P,⟨H⟩⟩ := (sr.precomp p).symm.trans hs
  have : WeakEquivalence (p ≫ r) := (Cylinder.LeftHomotopy.weakEquivalence_iff P H).mpr inferInstance
  have := Flang.Frames.split r p er
  exact weakEquivalence_of_precomp_of_fac er

end Detection


include cof joyal in
/-- The categorical test detects the weak equivalences of every model on
simplicial sets with monic cofibrations and quasicategories as fibrant objects.
No presentation of the weak equivalences is assumed. -/
theorem detectJoyal (f : X ⟶ Y) : WeakEquivalence f ↔ JoyalTest f := by
  refine ⟨Detection.of_weak cof joyal f, fun hf => ?_⟩
  let y := factorizationData (trivialCofibrations SSet) (fibrations SSet) (terminal.from Y)
  have wy : WeakEquivalence y.i := (weakEquivalence_iff _).mpr y.hi.2
  have := (isFibrant_iff_of_isTerminal y.p terminalIsTerminal).mpr
    ((fibration_iff _).mpr y.hp)
  let x := factorizationData (trivialCofibrations SSet) (fibrations SSet) (f ≫ y.i)
  have wx : WeakEquivalence x.i := (weakEquivalence_iff _).mpr x.hi.2
  have : Fibration x.p := (fibration_iff _).mpr x.hp
  have hp : JoyalTest x.p := by
    apply (test_pre _ _ (Detection.of_weak cof joyal x.i wx)).mp
    rw [x.fac]
    exact test_comp hf (Detection.of_weak cof joyal y.i wy)
  have := Detection.of_fibration cof joyal x.p hp
  rw [← post f y.i, ← x.fac]
  infer_instance

end Flang.Frames.Recognition
end
end

#print axioms Flang.Frames.Recognition.detectJoyal
