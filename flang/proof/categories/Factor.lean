module

public import Filling
public import Mathlib.CategoryTheory.Presentable.Presheaf
public import Mathlib.CategoryTheory.Presentable.Type
public import Mathlib.AlgebraicTopology.SimplicialSet.Monomorphisms
public import Mathlib.CategoryTheory.MorphismProperty.FunctorCategory

/-!
# Small object factorization for the two recognition tests

The intermediate generators are obtained by pushing each boundary across
its square into a weak equivalence, then using the monomorphism factorization.
Only the sources of the chosen solutions need a presentability bound.
-/

@[expose] public section

open CategoryTheory CategoryTheory.Limits Opposite
open CategoryTheory.MorphismProperty HomotopicalAlgebra
open scoped Simplicial MonoidalCategory
noncomputable section
universe u v w

namespace Flang.Frames.Recognition
namespace Smith

variable {C : Type v} [Category.{u} C]

/-- The factorization on weak equivalences already has both desired classes. -/
def weakFactor (P : MorphismProperty C) [P.HasTwoOutOfThreeProperty]
    (one : HasFactorization (monomorphisms C) (monomorphisms C).rlp)
    (test : (monomorphisms C).rlp ≤ P) {X Y : C} {f : X ⟶ Y} (h : P f) :
    MapFactorizationData (monomorphisms C ⊓ P) (monomorphisms C ⊓ P).rlp f := by
  let d := factorizationData (monomorphisms C) (monomorphisms C).rlp f
  have w : P (d.i ≫ d.p) := by rw [d.fac]; exact h
  exact { d with
    hi := ⟨d.hi,P.of_postcomp _ _ (test d.p d.hp) w⟩
    hp := fun _ _ i hi => d.hp i hi.1 }

section
variable [HasPushouts C]
  [HasFactorization (monomorphisms C) (monomorphisms C).rlp]

/-- A square with a boundary on the left. -/
structure Square (C : Type v) [Category.{u} C] where
  A : C
  B : C
  X : C
  Y : C
  l : A ⟶ B
  r : X ⟶ Y
  t : A ⟶ X
  b : B ⟶ Y
  comm : t ≫ r = l ≫ b

namespace Square

variable (s : Square C)

def first := factorizationData (monomorphisms C) (monomorphisms C).rlp
  (pushout.desc s.r s.b s.comm : pushout s.t s.l ⟶ s.Y)

def generator := pushout.inl s.t s.l ≫ s.first.i
def upper := pushout.inr s.t s.l ≫ s.first.i

theorem upper_comm : s.t ≫ s.generator = s.l ≫ s.upper := by
  unfold generator upper
  rw [← Category.assoc, pushout.condition,Category.assoc]

theorem generator_fac : s.generator ≫ s.first.p = s.r := by
  unfold generator first
  rw [Category.assoc,MapFactorizationData.fac,pushout.inl_desc]

theorem upper_fac : s.upper ≫ s.first.p = s.b := by
  unfold upper first
  rw [Category.assoc,MapFactorizationData.fac,pushout.inr_desc]

theorem generator_mem [IsStableUnderCobaseChange (monomorphisms C)] (P : MorphismProperty C) [P.HasTwoOutOfThreeProperty]
    (test : (monomorphisms C).rlp ≤ P) (hl : Mono s.l) (hr : P s.r) :
    (monomorphisms C ⊓ P) s.generator := by
  have m : monomorphisms C (pushout.inl s.t s.l) :=
    of_isPushout (IsPushout.of_hasPushout s.t s.l) hl
  refine ⟨(monomorphisms C).comp_mem _ _ m s.first.hi,?_⟩
  apply P.of_postcomp _ _ (test _ s.first.hp)
  rw [s.generator_fac]
  exact hr

end Square

/-- Small solution set for the boundary squares. The entries need not
be monomorphisms on the right, and no diagonal filler is assumed. -/
structure Solutions (P : MorphismProperty C) where
  I : MorphismProperty C
  boundaries : I.rlp = (monomorphisms C).rlp
  ι : Type u
  s : ι → Square C
  m (k : ι) : Mono (s k).l
  w (k : ι) : P (s k).r
  cover {A B X Y : C} (i : A ⟶ B) (hi : I i) (f : X ⟶ Y) (hf : P f)
      (e : Arrow.mk i ⟶ Arrow.mk f) :
    ∃ (k : ι) (a : Arrow.mk i ⟶ Arrow.mk (s k).l) (b : Arrow.mk (s k).r ⟶ Arrow.mk f),
      a ≫ Arrow.homMk (g := Arrow.mk (s k).r) (s k).t (s k).b (s k).comm ≫ b = e

namespace Solutions

variable {P : MorphismProperty C} (S : Solutions P)

def cells : MorphismProperty C := .ofHoms fun k => (S.s k).generator

theorem weak_rlp : S.cells.rlp ⊓ P ≤ (monomorphisms C).rlp := by
  rw [← S.boundaries]
  intro X Y f hf A B i hi
  constructor
  intro t b e
  obtain ⟨k,a,c,h⟩ := S.cover i hi f hf.2 (Arrow.homMk t b e.w)
  let s := S.s k
  have := hf.1 s.generator (show S.cells s.generator from ⟨k⟩)
  have sq : CommSq c.left s.generator f (s.first.p ≫ c.right) :=
    ⟨by rw [← Category.assoc,s.generator_fac]; exact Arrow.w c⟩
  have ht : a.left ≫ s.t ≫ c.left = t := congrArg Arrow.Hom.left h
  have hb : a.right ≫ s.b ≫ c.right = b := congrArg Arrow.Hom.right h
  have hw : a.left ≫ s.l = i ≫ a.right := Arrow.w a
  refine ⟨⟨a.right ≫ s.upper ≫ sq.lift,?_,?_⟩⟩
  · rw [← Category.assoc, ← hw, Category.assoc, ← Category.assoc s.l, ← s.upper_comm,
      Category.assoc, sq.fac_left, ht]
  · rw [Category.assoc,Category.assoc,sq.fac_right,← Category.assoc s.upper,s.upper_fac,hb]

variable [LocallySmall.{u} C] [HasColimitsOfSize.{u,u} C]

theorem small (κ : Cardinal.{u}) [Fact κ.IsRegular] [OrderBot κ.ord.ToType]
    (h : ∀ k, IsCardinalPresentable (S.s k).X κ) :
    HasSmallObjectArgument.{u} S.cells := by
  refine ⟨κ, inferInstance, inferInstance, ?_⟩
  have : IsSmall.{u} S.cells := by unfold cells; infer_instance
  refine {preservesColimit := ?_}
  intro A B X Y i hi f hf
  obtain ⟨k⟩ := hi
  have : IsCardinalPresentable _ κ := h k
  have := preservesColimitsOfShape_of_isCardinalPresentable (S.s k).X κ κ.ord.ToType
  infer_instance

end Solutions
end

theorem leftMono [HasFactorization (monomorphisms C) (monomorphisms C).rlp] :
    (monomorphisms C).rlp.llp ≤ monomorphisms C := by
  intro X Y i h
  let d := factorizationData (monomorphisms C) (monomorphisms C).rlp i
  have := h _ d.hp
  exact of_retract (RetractArrow.ofLeftLiftingProperty d.fac) d.hi

abbrev Closed (P : MorphismProperty C) := (monomorphisms C ⊓ P).rlp.llp ≤ P


abbrev Cellular (P : MorphismProperty C) :=
  transfiniteCompositions.{u} (coproducts.{u} (monomorphisms C ⊓ P)).pushouts ≤ P

abbrev Functorial (P : MorphismProperty C) :=
  HasFunctorialFactorization (monomorphisms C ⊓ P) (monomorphisms C ⊓ P).rlp

theorem cellular_of_closed {P : MorphismProperty C} (h : Closed P) : Cellular P :=
  (transfiniteCompositions_pushouts_coproducts_le_llp_rlp _).trans h

theorem closed_of_factor {P : MorphismProperty C} [P.IsStableUnderRetracts]
    (h : AcyclicFactor P) : Closed P := by
  intro X Y i hi
  let d := factorizationData (monomorphisms C ⊓ P) (monomorphisms C ⊓ P).rlp i
  have := hi _ d.hp
  exact of_retract (RetractArrow.ofLeftLiftingProperty d.fac) d.hi.2

section
variable [HasPushouts C] [IsStableUnderCobaseChange (monomorphisms C)]
  [HasFactorization (monomorphisms C) (monomorphisms C).rlp]
  {P : MorphismProperty C} [P.HasTwoOutOfThreeProperty]

theorem Solutions.cell_mem (S : Solutions P) (test : (monomorphisms C).rlp ≤ P) :
    S.cells ≤ monomorphisms C ⊓ P := by
  rintro _ _ _ ⟨k⟩
  exact (S.s k).generator_mem P test (S.m k) (S.w k)

theorem Solutions.factor [P.IsStableUnderRetracts] (S : Solutions P)
    (test : (monomorphisms C).rlp ≤ P) (closure : Cellular P)
    [HasSmallObjectArgument.{u} S.cells] : Functorial P := by
  let T := monomorphisms C ⊓ P
  have inc : S.cells.rlp.llp ≤ T := by
    have m : S.cells ≤ monomorphisms C := (S.cell_mem test).trans inf_le_left
    refine le_inf ((antitone_llp (antitone_rlp m)).trans leftMono) ?_
    rw [llp_rlp_of_hasSmallObjectArgument.{u}, retracts_le_iff]
    exact (transfiniteCompositions_monotone
      (pushouts_monotone (coproducts_monotone (S.cell_mem test)))).trans closure
  have gen : T ≤ S.cells.rlp.llp := by
    intro X Y f hf
    let d := factorizationData S.cells.rlp.llp S.cells.rlp f
    have hp : P d.p := P.of_precomp _ _ (inc _ d.hi).2 (by rw [d.fac]; exact hf.2)
    have := S.weak_rlp _ ⟨d.hp,hp⟩ f hf.1
    exact of_retract (RetractArrow.ofLeftLiftingProperty d.fac) d.hi
  have eq : T = S.cells.rlp.llp := le_antisymm gen inc
  change HasFunctorialFactorization T T.rlp
  rw [eq,rlp_llp_rlp]
  infer_instance
end

end Smith

variable {X Y : SSet.{u}} {U V : Space.{u}}

def categoricalWeakFactor {f : X ⟶ Y} (h : categorical f) :
    MapFactorizationData trivialMono testedFib f :=
  Smith.weakFactor categorical simplicialFactor injective_test h

def horizontalWeakFactor {f : U ⟶ V} (h : horizontalTests f) :
    MapFactorizationData (monomorphisms Space ⊓ horizontalTests)
      (monomorphisms Space ⊓ horizontalTests).rlp f :=
  Smith.weakFactor horizontalTests spaceFactor space_injective_test h

theorem horizontal_closed (s : Smith.Closed categorical.{u}) : Smith.Closed horizontalTests.{u} := by
  intro W V i hi
  apply s (realization.map i)
  intro X Y p hp
  rw [adj.hasLiftingProperty_iff]
  apply hi
  intro A B j hj
  rw [← adj.hasLiftingProperty_iff]
  have : Mono j := hj.1
  exact hp _ ⟨Support.mono j,hj.2⟩

theorem Smith.Solutions.ofAccessible {C : Type v} [Category.{u} C]
    [HasPushouts C] [HasColimitsOfSize.{u,u} C]
    [IsStableUnderCobaseChange (monomorphisms C)]
    {P : MorphismProperty C} [P.HasTwoOutOfThreeProperty] [P.IsStableUnderRetracts]
    (S : Solutions P) (one : HasFactorization (monomorphisms C) (monomorphisms C).rlp)
    (test : (monomorphisms C).rlp ≤ P) (closure : Cellular P)
    {D : Type w} [Category.{u} D] [IsAccessibleCategory.{u} D] (e : C ≌ D) :
    Functorial P := by
  let d := fun k => e.functor.obj (S.s k).X
  obtain ⟨κ,hκ,h⟩ := ObjectProperty.le_isCardinalPresentable.{u} (ObjectProperty.ofObj d)
  have : Nonempty κ.ord.ToType := by simpa using Cardinal.IsRegular.ne_zero hκ.out
  have := WellFoundedLT.toOrderBot κ.ord.ToType
  have := S.small κ (fun k => (isCardinalPresentable_iff_of_isEquivalence _ κ e.functor).mp
    (h _ (ObjectProperty.ofObj_apply d k)))
  exact S.factor test closure

private def simplexLift : SSet.{u} ≌ (SmallModel.{u} SimplexCategory)ᵒᵖ ⥤ Type u :=
  (equivSmallModel.{u} SimplexCategory).op.congrLeft

theorem categorical_functorial (s : Smith.Solutions categorical.{u}) (h : Smith.Cellular categorical.{u}) :
    Smith.Functorial categorical.{u} :=
  s.ofAccessible simplicialFactor injective_test h simplexLift

theorem horizontal_functorial (s : Smith.Solutions horizontalTests.{u}) (h : AcyclicFactor categorical.{u}) :
    Smith.Functorial horizontalTests.{u} := by
  have : IsStableUnderCobaseChange (monomorphisms Space.{u}) := by
    unfold Space
    rw [← functorCategory_monomorphisms]
    infer_instance
  let e : Space.{u} ≌ (SmallModel.{u} SimplexCategory)ᵒᵖ ⥤
      (SmallModel.{u} SimplexCategory)ᵒᵖ ⥤ Type u :=
    ((equivSmallModel.{u} SimplexCategory).op.congrLeft).trans simplexLift.congrRight
  exact s.ofAccessible spaceFactor space_injective_test (Smith.cellular_of_closed
    (horizontal_closed (Smith.closed_of_factor h))) e

theorem categorical_factor (s : Smith.Solutions categorical.{u}) (h : Smith.Cellular categorical.{u}) :
    AcyclicFactor categorical.{u} := by
  have := categorical_functorial s h
  infer_instance

theorem horizontal_factor (s : Smith.Solutions horizontalTests.{u}) (h : AcyclicFactor categorical.{u}) :
    AcyclicFactor horizontalTests.{u} := by
  have := horizontal_functorial s h
  infer_instance

theorem smith_comparison (s : Smith.Solutions categorical.{u})
    (b : Smith.Solutions horizontalTests.{u}) (h : Smith.Cellular categorical.{u}) :
    letI := simplicialModel (categorical_factor s h)
    letI := frameModel (horizontal_factor b (categorical_factor s h))
    QuillenEquivalence.{u} :=
  conditional_equivalence (categorical_factor s h) (horizontal_factor b (categorical_factor s h))

end Flang.Frames.Recognition
end
end

#print axioms Flang.Frames.Recognition.categoricalWeakFactor
#print axioms Flang.Frames.Recognition.horizontalWeakFactor
#print axioms Flang.Frames.Recognition.Smith.Solutions.weak_rlp
#print axioms Flang.Frames.Recognition.Smith.Solutions.factor
#print axioms Flang.Frames.Recognition.categorical_functorial
#print axioms Flang.Frames.Recognition.horizontal_functorial
#print axioms Flang.Frames.Recognition.smith_comparison
