module

public import Transport
public import Mathlib.AlgebraicTopology.SimplicialSet.AnodyneExtensions.Inner.PushoutProduct

/-!
# Lifting against categorically trivial monomorphisms

Factor an arbitrary map using inner horns. For a quasicategory admitting
endpoint extensions, straighten the resulting homotopy to a strict lift.
-/

@[expose] public section
open CategoryTheory CategoryTheory.Limits MonoidalCategory SSet Opposite
open CategoryTheory.MorphismProperty HomotopicalAlgebra
open scoped Simplicial MonoidalCategory
noncomputable section
universe u

namespace Flang.Frames.Recognition
variable {X Y Z Q : SSet.{u}} {W V : Space.{u}}

theorem innerMono {i : X ⟶ Y} (h : innerAnodyneExtensions i) : Mono i := by
  let := simplicialFactor.{u}
  let d := factorizationData (monomorphisms SSet) (monomorphisms SSet).rlp i
  have hp : innerFibrations d.p := antitone_rlp innerHornInclusions_le_monomorphisms d.p d.hp
  have := h d.p hp
  exact of_retract (P := monomorphisms _) (RetractArrow.ofLeftLiftingProperty d.fac) d.hi

theorem extendInner {i : X ⟶ Y} (h : innerAnodyneExtensions i)
    [Quasicategory Q] (a : X ⟶ Q) : ∃ b : Y ⟶ Q, i ≫ b = a := by
  have := h (terminal.from Q) (mem_innerFibrations _)
  let sq : CommSq a i (terminal.from Q) (terminal.from Y) := ⟨Subsingleton.elim _ _⟩
  exact ⟨sq.lift,sq.fac_left⟩

def tips : two.{u} ⟶ J where
  app _ := TypeCat.ofHom (fun t => ⟨fun _ => t.down⟩)
  naturality _ _ _ := rfl

instance : Mono tips.{u} := by
  rw [NatTrans.mono_iff_mono_app]
  intro n
  rw [mono_iff_injective]
  exact fun _ _ e => ULift.ext (congrFun (congrArg ULift.down e) 0)

def ends (a b : Y ⟶ Q) : Y ⊗ two ⟶ Q where
  app n := TypeCat.ofHom (fun x => if x.2.down = 0 then a.app n x.1 else b.app n x.1)
  naturality m n f := by
    ext x : 3
    change (if x.2.down = 0 then a.app n (Y.map f x.1) else b.app n (Y.map f x.1)) =
      Q.map f (if x.2.down = 0 then a.app m x.1 else b.app m x.1)
    split <;> exact NatTrans.naturality_apply _ _ _

theorem joinInner {i : X ⟶ Y} (h : innerAnodyneExtensions i) [Quasicategory Q]
    (a b : Y ⟶ Q) (k : X ⊗ J ⟶ Q) (u : i ≫ a = endAt X 0 ≫ k)
    (v : i ≫ b = endAt X 1 ≫ k) : Quot.mk (Step Y Q) a = Quot.mk _ b := by
  let s := Functor.PushoutObjObj.ofHasPushout (curriedTensor SSet) i tips
  have w : ((curriedTensor SSet).map i).app two ≫ ends a b =
      ((curriedTensor SSet).obj X).map tips ≫ k := by
    ext m x : 4
    obtain ⟨x,⟨t⟩⟩ := x
    fin_cases t
    · exact ConcreteCategory.congr_hom (NatTrans.congr_app u m) x
    · exact ConcreteCategory.congr_hom (NatTrans.congr_app v m) x
  obtain ⟨l,e⟩ := extendInner (innerAnodyneExtensions_pushoutObjObjι' s h)
    (s.isPushout.desc (ends a b) k w)
  have f : boundary Y ≫ l = ends a b := by
    change ((curriedTensor SSet).obj Y).map tips ≫ l = _
    rw [← s.inl_ι, Category.assoc, e, IsPushout.inl_desc]
  have aa : endAt Y 0 ≫ l = a := congrArg (pick Y 0 ≫ ·) f
  have bb : endAt Y 1 ≫ l = b := congrArg (pick Y 1 ≫ ·) f
  rw [← aa, ← bb]
  exact Quot.sound (.join l)

/-- Inner anodyne maps induce bijections on interval homotopy classes.
Both endpoints are prescribed, including when a zig-zag reverses direction. -/
theorem inner_test : innerAnodyneExtensions.{u} ≤ categorical := by
  intro X Y i h Q hQ
  choose e he using extendInner (Q := Q) h
  let inv : Classes X Q → Classes Y Q := Quot.lift (fun a => Quot.mk _ (e a)) (by
    rintro _ _ ⟨k⟩
    exact joinInner h _ _ k (he _) (he _))
  refine ⟨Function.LeftInverse.injective (g := inv) ?_,
    Function.RightInverse.surjective (g := inv) ?_⟩
  · intro c
    induction c using Quot.inductionOn with
    | _ g =>
      apply joinInner h _ g (project X ≫ i ≫ g)
      · exact he _
      · rfl
  · intro c
    induction c using Quot.inductionOn with
    | _ a => exact congrArg (Quot.mk (Step X Q)) (he a)

abbrev trivialMono := monomorphisms SSet.{u} ⊓ categorical
abbrev testedFib := trivialMono.{u}.rlp

theorem inner_le : innerAnodyneExtensions.{u} ≤ trivialMono :=
  fun _ _ _ h => ⟨innerMono h, inner_test _ h⟩

theorem fib_inner {p : X ⟶ Y} (h : testedFib p) : InnerFibration p := by
  rw [innerFibration_iff]
  exact antitone_rlp ((le_llp_rlp innerHornInclusions).trans inner_le) p h

theorem fibrant_quasi (h : testedFib (terminal.from X)) : Quasicategory X :=
  (quasicategory_iff_innerFibration X).2 (fib_inner h)

theorem innerFactor : HasFactorization innerAnodyneExtensions.{u} innerFibrations := by
  unfold innerAnodyneExtensions innerFibrations
  infer_instance

/-- A functorial inner-fibration factorization supplies a monic categorical
equivalence as its first arrow. -/
theorem innerStage : HasFactorization trivialMono.{u} innerFibrations where
  nonempty_mapFactorizationData f := by
    let := innerFactor.{u}
    let d := factorizationData innerAnodyneExtensions innerFibrations f
    exact ⟨{ d with hi := inner_le _ d.hi }⟩

theorem replacement (X : SSet.{u}) :
    ∃ (R : SSet.{u}) (j : X ⟶ R), trivialMono j ∧ Quasicategory R := by
  let := innerStage.{u}
  let d := factorizationData trivialMono innerFibrations (terminal.from X)
  exact ⟨d.Z,d.i,d.hi,(quasicategory_iff_of_isTerminal d.p terminalIsTerminal).2
    ((innerFibration_iff _).2 d.hp)⟩

def tip (a : Fin 2) : J.{u}.Subcomplex where
  obj _ := { t | ∀ k, t.down k = a }
  map _ _ h _ := h _

def turn (a : Fin 2) : J.{u} ⊗ J ⟶ J where
  app _ := TypeCat.ofHom (fun t => ⟨fun k => if t.2.down k = 0 then a else t.1.down k⟩)
  naturality _ _ _ := rfl

def faceEnd (X : SSet.{u}) (a : Fin 2) : X ⟶ X ⊗ tip a where
  app _ := TypeCat.ofHom (fun t => (t,⟨⟨fun _ => a⟩, fun _ => rfl⟩))
  naturality _ _ _ := rfl

open SSet.Subcomplex.unionProd

def shrinkWall (A : X.Subcomplex) (a : Fin 2) :
    (A.unionProd (tip a)).toSSet ⊗ J ⟶ (A.unionProd (tip a)).toSSet where
  app n := TypeCat.ofHom (fun t => ⟨(t.1.val.1,(turn a).app n (t.1.val.2,t.2)), by
    apply (Subcomplex.mem_unionProd_iff A (tip a) _).mpr
    rcases (Subcomplex.mem_unionProd_iff A (tip a) t.1.val).mp t.1.property with h|h
    · left
      intro k
      change (if t.2.down k = 0 then a else t.1.val.2.down k) = a
      rw [show t.1.val.2.down k = a from h k]
      simp
    · exact Or.inr h⟩)
  naturality _ _ _ := by ext x : 3; rfl

theorem wall_trivial (A : X.Subcomplex) (a : Fin 2) :
    trivialMono (A.unionProd (tip a)).ι := by
  let j := (A.unionProd (tip a)).ι
  have t : JoyalTest (project X) := injective_test _ (fun _ _ i h => @projection_lift _ _ X i h)
  refine ⟨show Mono j by infer_instance, (test_post j _ t).mp ?_⟩
  refine retract_test (faceEnd X a ≫ ι₁ A (tip a)) _ ?_ (shrinkWall A a) ?_ ?_
  all_goals ext m x : 4; rfl

def EndpointExtension (Q : SSet.{u}) : Prop :=
  ∀ (X : SSet.{u}) (A : X.Subcomplex) (a : Fin 2)
    (g : (A.unionProd (tip a)).toSSet ⟶ Q), ∃ k, (A.unionProd (tip a)).ι ≫ k = g

theorem fib_endpoints (h : testedFib (terminal.from Q)) : EndpointExtension Q := by
  intro X A a g
  have := h _ (wall_trivial A a)
  let sq : CommSq g (A.unionProd (tip a)).ι (terminal.from Q) (terminal.from _) :=
    ⟨Subsingleton.elim _ _⟩
  exact ⟨sq.lift,sq.fac_left⟩

def Extends (A : X.Subcomplex) (f : A.toSSet ⟶ Q) : Prop := ∃ g, A.ι ≫ g = f

theorem transportEnd (e : EndpointExtension Q) (A : X.Subcomplex)
    (k : A.toSSet ⊗ J ⟶ Q) (a b : Fin 2) (ha : Extends A (endAt _ a ≫ k)) :
    Extends A (endAt _ b ≫ k) := by
  obtain ⟨g,hg⟩ := ha
  let l := (X ◁ (tip a).ι) ≫ project X ≫ g
  have hh : A.ι ▷ (tip a).toSSet ≫ l = A.toSSet ◁ (tip a).ι ≫ k := by
    ext m x : 4
    obtain ⟨x,⟨t,ht⟩⟩ := x
    have e : t = ⟨fun _ => a⟩ := ULift.ext (funext ht)
    subst t
    exact ConcreteCategory.congr_hom (NatTrans.congr_app hg m) x
  let d := Subcomplex.unionProd.isPushout A (tip a)
  obtain ⟨w,hw⟩ := e X A a (d.desc l k hh)
  have f : A.ι ▷ J ≫ w = k := by
    rw [← ι₂_ι A (tip a), Category.assoc, hw, IsPushout.inr_desc]
  exact ⟨endAt X b ≫ w,congrArg (endAt _ b ≫ ·) f⟩

theorem strictExtend (hq : Quasicategory Q) (he : EndpointExtension Q)
    (A : X.Subcomplex) (ha : JoyalTest A.ι) (f : A.toSSet ⟶ Q) : Extends A f := by
  let P : Classes A.toSSet Q → Prop := Quot.lift (Extends A) (by
    rintro _ _ ⟨k⟩
    exact propext ⟨transportEnd he A k 0 1,transportEnd he A k 1 0⟩)
  obtain ⟨x,hx⟩ := (ha Q hq).surjective (Quot.mk _ f)
  change P (Quot.mk _ f)
  rw [← hx]
  induction x using Quot.inductionOn with
  | _ g => exact ⟨g,rfl⟩

theorem tested_iff (Q : SSet.{u}) : testedFib (terminal.from Q) ↔
    Quasicategory Q ∧ EndpointExtension Q := by
  refine ⟨fun h => ⟨fibrant_quasi h,fib_endpoints h⟩, ?_⟩
  rintro ⟨hq,he⟩ X Y i hi
  have : Mono i := hi.1
  let A := Subcomplex.range i
  let j := Subcomplex.toRange i
  have tj : categorical j := by
    apply inner_test
    exact innerAnodyneExtensions.of_isIso _
  have t : categorical A.ι := categorical.of_precomp j _ tj hi.2
  constructor
  intro f g _
  obtain ⟨k,hk⟩ := strictExtend hq he A t (inv j ≫ f)
  exact ⟨⟨k,by rw [show i = j ≫ A.ι from rfl,Category.assoc,hk,IsIso.hom_inv_id_assoc],
    Subsingleton.elim _ _⟩⟩

end Flang.Frames.Recognition
end
end

#print axioms Flang.Frames.Recognition.inner_test
#print axioms Flang.Frames.Recognition.innerStage
#print axioms Flang.Frames.Recognition.tested_iff
