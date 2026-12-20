module

public import Closure

@[expose] public section
open CategoryTheory CategoryTheory.Limits Opposite MonoidalCategory SSet
open CategoryTheory.MorphismProperty
open scoped Simplicial MonoidalCategory
noncomputable section
universe u

namespace Flang.Frames.Recognition.Smith.Horizontal
open Closure
variable {W V A B : Space.{u}}

private theorem indices : Countable Index :=
  Function.Injective.countable (f := fun n : Index => n.unop.len)
    (fun _ _ h => Opposite.unop_injective (SimplexCategory.ext h))

private theorem words (n m : Index) : Countable (Word.{u} n m) :=
  inferInstanceAs (Countable (ULift.{u} (Fin (m.unop.len+1) → Fin (n.unop.len+1))))

abbrev Plot (W : Space.{u}) := Subfunctor (Functor.uncurry.obj W)

def Small (D : Plot W) : Prop := ∀ n m, (D.obj (n,m)).Countable

def space (D : Plot W) : Space := Functor.curry.obj D.toFunctor

def inc (D : Plot W) : space D ⟶ W :=
  Functor.curry.map D.ι ≫ (Functor.currying.unitIso.app W).inv

instance (D : Plot W) : Mono (inc D) := by
  apply (NatTrans.mono_iff_mono_app _).mpr
  intro n
  apply (NatTrans.mono_iff_mono_app _).mpr
  intro m
  rw [mono_iff_injective]
  exact fun _ _ e => Subtype.ext e

theorem lift {D : Plot W} (f : A ⟶ W)
    (h : ∀ n m x, (f.app n).app m x ∈ D.obj (n,m)) :
    ∃ t : A ⟶ space D, t ≫ inc D = f := by
  let g := Functor.uncurry.map f
  have e : Subfunctor.range g ≤ D := by
    rintro ⟨n,m⟩ _ ⟨x,rfl⟩
    exact h n m x
  exact ⟨(Functor.currying.unitIso.app A).hom ≫ Functor.curry.map (Subfunctor.lift g e),rfl⟩


def image (f : A ⟶ W) : Plot W := Subfunctor.range (Functor.uncurry.map f)

theorem small_image (f : A ⟶ W) (h : countableB A) : Small (image f) := by
  intro n m
  have := h n m
  exact Set.countable_range ((f.app n).app m)

theorem small_sup {D E : Plot W} (a : Small D) (b : Small E) : Small (D ⊔ E) :=
  fun n m => (a n m).union (b n m)

def cells (D : Plot W) (m : Index) : Set ((total W).obj m) :=
  ⋃ n : Index, ⋃ x ∈ D.obj (n,m),
    Set.range (fun v : Word.{u} n m => (leg W n).app m (x,v))

theorem small_cells {D : Plot W} (h : Small D) (m : Index) : (cells D m).Countable := by
  have := indices
  refine Set.countable_iUnion (fun n => (h n m).biUnion (fun x _ => ?_))
  have := words.{u} n m
  exact Set.countable_range _

theorem mem_cells {D : Plot W} (n m : Index) (x : (W.obj n).obj m)
    (hx : x ∈ D.obj (n,m)) (v : Word.{u} n m) : (leg W n).app m (x,v) ∈ cells D m :=
  Set.mem_iUnion.mpr ⟨n,Set.mem_iUnion.mpr ⟨x,Set.mem_iUnion.mpr ⟨hx,v,rfl⟩⟩⟩


def own (W : Space.{u}) {m : Index} (c : (total W).obj m) : Plot W :=
  Orbit.generated (B := Functor.uncurry.obj W) (j := (c.out.n,m)) c.out.x

theorem small_own (W : Space.{u}) {k : Index} (c : (total W).obj k) : Small (own W c) := by
  intro n m
  have := Double.homs (c.out.n,k) (n,m)
  change (Set.range (fun f : (c.out.n,k) ⟶ (n,m) => (Functor.uncurry.obj W).map f c.out.x)).Countable
  exact Set.countable_range _

theorem has_own (W : Space.{u}) {m : Index} (c : (total W).obj m) :
    c.out.x ∈ (own W c).obj (c.out.n,m) :=
  ⟨𝟙 _,by dsimp only; rw [(Functor.uncurry.obj W).map_id]; rfl⟩

def chosen (T : (total W).Subcomplex) : Plot W :=
  ⨆ m, ⨆ c : T.toSSet.obj m, own W c.val

theorem small_chosen {T : (total W).Subcomplex} (h : countableS T.toSSet) :
    Small (chosen T) := by
  intro n m
  have := indices
  unfold chosen
  rw [Subfunctor.iSup_obj]
  refine Set.countable_iUnion (fun k => ?_)
  rw [Subfunctor.iSup_obj]
  have := h k
  exact Set.countable_iUnion (fun c => small_own W c.val n m)


/-- The extra closure rule at a simplex of the replacement asks for the
entire orbit of one coend representative, with every possible word. -/
def supports (R : Replacement (total W)) : Rules R.R R.R where
  out n x m := ⋃ c ∈ (R.j.app n) ⁻¹' {x}, R.j.app m '' cells (own W c) m
  small n x m := by
    have := R.mono
    exact ((Set.countable_singleton x).preimage (injective_of_mono (R.j.app n))).biUnion
      (fun c _ => (small_cells (small_own W c) m).image _)

def Good (D : Plot W) (T : (total W).Subcomplex) : Prop :=
  ∀ n m x, x ∈ D.obj (n,m) → ∀ v : Word.{u} n m, (leg W n).app m (x,v) ∈ T.obj m

theorem good_chosen (R : Replacement (total W)) (U : R.R.Subcomplex)
    (h : (supports R).Holds U U) :
    Good (chosen (U.preimage R.j)) (U.preimage R.j) := by
  intro n m x hx v
  unfold chosen at hx
  simp only [Subfunctor.iSup_obj,Set.mem_iUnion] at hx
  obtain ⟨k,c,e⟩ := hx
  exact h k _ c.property m (Set.mem_iUnion.mpr ⟨c.val,Set.mem_iUnion.mpr
    ⟨rfl,_,mem_cells n m x e v,rfl⟩⟩)

theorem good_sup {T : (total W).Subcomplex} {D E : Plot W} (a : Good D T) (b : Good E T) :
    Good (D ⊔ E) T := by
  rintro n m x (hx|hx)
  · exact a n m x hx
  · exact b n m x hx


theorem compare {D : Plot W} {T : (total W).Subcomplex}
    (h : Good D T) (e : chosen T ≤ D) :
    ∃ k : total (space D) ⟶ T.toSSet, k ≫ T.ι = realization.map (inc D) ∧ IsIso k := by
  let f := realization.map (inc D)
  have incl : Subcomplex.range f ≤ T := by
    rintro m _ ⟨x,rfl⟩
    induction x using Quot.inductionOn with
    | _ r => exact h r.n m _ r.x.property r.v
  let g := Subcomplex.lift _ incl
  have fac : g ≫ T.ι = f := Subcomplex.lift_ι _ incl

  refine ⟨g,fac,(NatTrans.isIso_iff_isIso_app _).mpr ?_⟩
  intro m
  rw [isIso_iff_bijective]
  refine ⟨?_,?_⟩
  · intro x y he
    have inf := (NatTrans.mono_iff_mono_app _).mp (Support.mono (inc D)) m
    apply (mono_iff_injective _).mp inf
    exact congrArg (T.ι.app m) he
  intro x
  let c : (total W).obj m := x.val
  have a : own W c ≤ chosen T := le_iSup_of_le m (le_iSup_of_le x le_rfl)
  let y : (total (space D)).obj m :=
    Quot.mk _ ⟨c.out.n,⟨c.out.x,(a.trans e) _ (has_own W c)⟩,c.out.v⟩
  refine ⟨y,Subtype.ext ?_⟩
  exact (ConcreteCategory.congr_hom (NatTrans.congr_app fac m) y).trans c.out_eq


def start (i : A ⟶ W) (R : Replacement (total W)) : Rules.Family R.R :=
  fun m => R.j.app m '' cells (image i) m

theorem small_start (i : A ⟶ W) (R : Replacement (total W)) (h : countableB A) :
    Rules.Small (start i R) := fun m => (small_cells (small_image i h) m).image _

theorem good_start (i : A ⟶ W) (R : Replacement (total W)) {U : R.R.Subcomplex}
    (h : start i R ≤ U.obj) : Good (image i) (U.preimage R.j) :=
  fun n m x hx v => h m ⟨_,mem_cells n m x hx v,rfl⟩

theorem good_map {D : Plot W} {U : (total W).Subcomplex} {T : (total V).Subcomplex}
    (f : W ⟶ V) (g : U.toSSet ⟶ T.toSSet) (e : g ≫ T.ι = U.ι ≫ realization.map f)
    (h : Good D U) : Good (image (inc D ≫ f)) T := by
  rintro n m x ⟨y,rfl⟩ v
  let z : U.toSSet.obj m := ⟨_,h n m _ y.property v⟩
  have E := ConcreteCategory.congr_hom (NatTrans.congr_app e m) z
  have d : (g.app m z).val = (leg V n).app m (((inc D ≫ f).app n).app m y,v) := E
  exact d ▸ (g.app m z).property


theorem compare_weak (f : W ⟶ V) {D : Plot W} {E : Plot V}
    {U : (total W).Subcomplex} {T : (total V).Subcomplex}
    (hD : Good D U) (d : chosen U ≤ D) (hE : Good E T) (e : chosen T ≤ E)
    (g : U.toSSet ⟶ T.toSSet) (w : g ≫ T.ι = U.ι ≫ realization.map f) (hg : categorical g)
    (p : space D ⟶ space E) (hp : p ≫ inc E = inc D ≫ f) :
    horizontalTests p := by
  obtain ⟨l,hl,il⟩ := compare hD d
  obtain ⟨r,hr,ir⟩ := compare hE e
  have eq : realization.map p ≫ r = l ≫ g := by
    apply (cancel_mono T.ι).mp
    erw [Category.assoc,hr,Category.assoc,w,← Category.assoc l,hl,
      ← realization.map_comp,← realization.map_comp,hp]
  change JoyalTest (realization.map p)
  apply (test_post _ r (inner_test _ (innerAnodyneExtensions.of_isIso _))).mp
  erw [eq]
  exact test_comp (inner_test l (innerAnodyneExtensions.of_isIso l)) hg


/-- Countable subspaces of the source and target can simultaneously be
enlarged inside a horizontal equivalence. -/
theorem enlargement : Enlargement countableB horizontalTests.{u} := by
  intro A B W V f hf i j _ _ hi hj
  let R := countableReplacement (total W)
  let S := countableReplacement (total V)
  obtain ⟨t,w,ht⟩ := replace R S (realization.map f) hf
  let r : Rules R.R R.R := ⟨R.need,R.small⟩
  let s : Rules S.R S.R := ⟨S.need,S.small⟩
  obtain ⟨U,T,hu,hv,su,sv,a,b,l,e,hl⟩ := restrict_equivalence ht R.quasicat S.quasicat
    (r.union (supports R)) (s.union (supports S)) _ _ (small_start i R hi) (small_start j S hj)
  obtain ⟨g,eg,hg⟩ := Closure.descend R S (realization.map f) t w U T
    (Rules.split a).1 (Rules.split b).1 l e hl
  let D := image i ⊔ chosen (U.preimage R.j)
  have cd : Small D := small_sup (small_image i hi) (small_chosen (preimage_countable R U su))
  have gd : Good D (U.preimage R.j) :=
    good_sup (good_start i R hu) (good_chosen R U (Rules.split a).2)
  let H := image (inc D ≫ f)
  let E := image j ⊔ chosen (T.preimage S.j) ⊔ H
  have sm : countableB (space D) := fun n m => (cd n m).to_subtype
  have ce : Small E := small_sup (small_sup (small_image j hj)
    (small_chosen (preimage_countable S T sv))) (small_image _ sm)
  have ge : Good E (T.preimage S.j) := good_sup (good_sup
    (good_start j S hv) (good_chosen S T (Rules.split b).2)) (good_map f g eg gd)
  obtain ⟨p,hp⟩ := lift (D := E) (inc D ≫ f) (fun _ _ x => Or.inr ⟨x,rfl⟩)
  obtain ⟨u,eu⟩ := lift (D := D) i (fun _ _ x => Or.inl ⟨x,rfl⟩)
  obtain ⟨v,ev⟩ := lift (D := E) j (fun _ _ x => Or.inl (Or.inl ⟨x,rfl⟩))
  exact ⟨_,_,p,sm,(fun n m => (ce n m).to_subtype),
    compare_weak f gd le_sup_right ge (le_sup_right.trans le_sup_left) g eg hg p hp,
    inc D,inc E,inferInstance,inferInstance,hp.symm,u,v,eu,ev⟩

def solutions : Solutions horizontalTests.{u} := horizontalSolutions enlargement

theorem functorial : Functorial horizontalTests.{u} :=
  horizontal_functorial solutions Closure.factor

theorem factor : AcyclicFactor horizontalTests.{u} := by
  have := functorial.{u}
  infer_instance


/-- Both factorizations now follow from the countability argument. -/
theorem comparison :
    letI := simplicialModel Closure.factor.{u}
    letI := frameModel factor.{u}
    QuillenEquivalence.{u} :=
  conditional_equivalence Closure.factor factor

end Flang.Frames.Recognition.Smith.Horizontal
end
end

#print axioms Flang.Frames.Recognition.Smith.Horizontal.enlargement
#print axioms Flang.Frames.Recognition.Smith.Horizontal.solutions
#print axioms Flang.Frames.Recognition.Smith.Horizontal.functorial
#print axioms Flang.Frames.Recognition.Smith.Horizontal.factor
#print axioms Flang.Frames.Recognition.Smith.Horizontal.comparison
