module

public import Detection
public import Pairing
public import Models

@[expose] public section
open CategoryTheory CategoryTheory.Limits MonoidalCategory SSet Opposite
open CategoryTheory.MorphismProperty HomotopicalAlgebra
open scoped Simplicial MonoidalCategory
noncomputable section
universe u

namespace Flang.Frames
open Recognition MonoidalClosed
namespace TensorTest

variable {K A B C D Q : SSet.{u}}

theorem curry_end (h : (K ⊗ A) ⊗ J ⟶ Q) (t : Fin 2) :
    curry (endAt _ t ≫ h) = endAt _ t ≫ curry ((α_ K A J).inv ≫ h) := by
  rw [← curry_natural_left, ← Category.assoc]
  rfl

theorem uncurry_end (h : A ⊗ J ⟶ (ihom K).obj Q) (t : Fin 2) :
    uncurry (endAt _ t ≫ h) = endAt _ t ≫ (α_ K A J).hom ≫ uncurry h := by
  rw [uncurry_natural_left, ← Category.assoc]
  rfl

def curryClasses (K A Q : SSet.{u}) :
    Classes (K ⊗ A) Q ≃ Classes A ((ihom K).obj Q) where
  toFun := Quot.lift (fun f => Quot.mk _ (curry f)) (by
    rintro _ _ ⟨h⟩
    rw [curry_end,curry_end]
    exact Quot.sound (.join _))
  invFun := Quot.lift (fun f => Quot.mk _ (uncurry f)) (by
    rintro _ _ ⟨h⟩
    rw [uncurry_end,uncurry_end]
    exact Quot.sound (.join _))
  left_inv x := by
    induction x using Quot.inductionOn with
    | _ g => exact congrArg (Quot.mk _) (uncurry_curry g)
  right_inv x := by
    induction x using Quot.inductionOn with
    | _ g => exact congrArg (Quot.mk _) (curry_uncurry g)

theorem left (K : SSet.{u}) {f : A ⟶ B} (h : JoyalTest f) : JoyalTest (K ◁ f) := by
  intro Q hQ
  have e : restrict (K ◁ f) Q = (curryClasses K A Q).symm ∘
      restrict f ((ihom K).obj Q) ∘ (curryClasses K B Q) := by
    funext x
    induction x using Quot.inductionOn with
    | _ g =>
      change Quot.mk _ (K ◁ f ≫ g) = Quot.mk _ (uncurry (f ≫ curry g))
      rw [uncurry_natural_left,uncurry_curry]
  rw [e]
  exact (curryClasses K A Q).symm.bijective.comp
    ((h ((ihom K).obj Q) inferInstance).comp (curryClasses K B Q).bijective)

theorem right {f : A ⟶ B} (h : JoyalTest f) (K : SSet.{u}) : JoyalTest (f ▷ K) := by
  have braiding (Y : SSet.{u}) : JoyalTest (β_ Y K).hom :=
    inner_test _ (innerAnodyneExtensions.of_isIso _)
  apply (test_post _ _ (braiding B)).mp
  rw [BraidedCategory.braiding_naturality_left]
  exact test_comp (braiding A) (left K h)

def imageIso (f : A ⟶ B) [Mono f] :
    Arrow.mk (Subcomplex.range f).ι ≅ Arrow.mk f :=
  Arrow.isoMk' _ _ (asIso (Subcomplex.toRange f)).symm (Iso.refl _) (by
    change inv (Subcomplex.toRange f) ≫ f = _
    rw [IsIso.inv_comp_eq]
    rfl)

theorem cornerMono (f : A ⟶ B) (g : C ⟶ D) [Mono f] [Mono g] :
    Mono (Functor.PushoutObjObj.ofHasPushout (curriedTensor SSet) f g).ι := by
  let L := MonoidalCategory.Arrow.pushoutProduct (C := SSet.{u})
  let e : Arrow.mk ((Subcomplex.range f).unionProd (Subcomplex.range g)).ι ≅
      Arrow.mk (Functor.PushoutObjObj.ofHasPushout (curriedTensor SSet) f g).ι :=
    Subcomplex.unionProd.ιIso _ _ ≪≫
      (L.mapIso (imageIso f)).app _ ≪≫ (L.obj (Arrow.mk f)).mapIso (imageIso g)
  exact ((monomorphisms SSet).arrow_mk_iso_iff e).mp (show Mono _ by infer_instance)

variable [ModelCategory SSet.{u}]
  (cof : ∀ {A B : SSet.{u}} (i : A ⟶ B), Cofibration i ↔ Mono i)
  (detect : ∀ {A B : SSet.{u}} (i : A ⟶ B), WeakEquivalence i ↔ JoyalTest i)

include cof detect in
theorem product (f : A ⟶ B) (g : C ⟶ D) (mf : Mono f) (w : WeakEquivalence f) (mg : Mono g) :
    trivialCofibrations SSet (Functor.PushoutObjObj.ofHasPushout (curriedTensor SSet) f g).ι := by
  let s := Functor.PushoutObjObj.ofHasPushout (curriedTensor SSet) f g
  have t (K : SSet.{u}) : trivialCofibrations SSet (f ▷ K) := by
    refine (mem_trivialCofibrations_iff _).mpr ⟨(cof _).mpr ?_, (detect _).mpr (right ((detect f).mp w) K)⟩
    rw [NatTrans.mono_iff_mono_app]
    intro n
    rw [mono_iff_injective]
    intro x y e
    change (f.app n x.1,x.2) = (f.app n y.1,y.2) at e
    exact Prod.ext (injective_of_mono (f.app n) (congrArg Prod.fst e)) (congrArg (fun p : B.obj n × K.obj n => p.2) e)
  have l : trivialCofibrations SSet s.inr :=
    (trivialCofibrations SSet).of_isPushout s.isPushout.flip (t C)
  refine (mem_trivialCofibrations_iff _).mpr ⟨(cof _).mpr (cornerMono f g), ?_⟩
  have lw := ((mem_trivialCofibrations_iff _).mp l).2
  have : WeakEquivalence (s.inr ≫ s.ι) := by
    rw [s.inr_ι]
    exact ((mem_trivialCofibrations_iff _).mp (t D)).2
  exact (pre s.inr s.ι).mp this

include cof detect in
theorem reedy : ReedyPairing.{u} :=
  Reedy.reedyOfPushoutProduct cof (product cof detect)

end TensorTest

theorem reedy_pairing [ModelCategory SSet.{u}]
    (cof : ∀ {A B : SSet.{u}} (i : A ⟶ B), Cofibration i ↔ Mono i)
    (joyal : ∀ X : SSet.{u}, IsFibrant X ↔ Quasicategory X) : ReedyPairing.{u} :=
  TensorTest.reedy cof (detectJoyal cof joyal)

/-- The general Reedy rule supplies the coend step for the groupoid weight. -/
theorem models_equivalence [ModelCategory SSet.{u}] [ModelCategory Space.{u}]
    (M : Models.{u}) : QuillenEquivalence.{u} :=
  comparison_equivalence M (reedy_pairing M.sCof M.joyal)

theorem tested_reedy (s : AcyclicFactor categorical.{u}) :
    letI := simplicialModel s
    ReedyPairing.{u} := by
  let _ := simplicialModel s
  exact TensorTest.reedy (fun f => cofibration_iff f) (fun f => weakEquivalence_iff f)

theorem tested_models (s : AcyclicFactor categorical.{u}) (b : AcyclicFactor horizontalTests.{u})
    (e : ∀ X : SSet.{u}, Quasicategory X → EndpointExtension X) :
    letI := simplicialModel s
    letI := frameModel b
    Models.{u} := by
  let _ := simplicialModel s
  let _ := frameModel b
  exact identify_models s b (fun X h => (endpoint_boundaries X).mp (e X h)) (tested_reedy s)

end Flang.Frames
end
end

#print axioms Flang.Frames.TensorTest.right
#print axioms Flang.Frames.TensorTest.product
#print axioms Flang.Frames.reedy_pairing
#print axioms Flang.Frames.models_equivalence
#print axioms Flang.Frames.tested_reedy
#print axioms Flang.Frames.tested_models
