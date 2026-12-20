module

public import Generators
public import Countable

@[expose] public section
open CategoryTheory CategoryTheory.Limits Opposite MonoidalCategory SSet
open CategoryTheory.MorphismProperty
open scoped Simplicial MonoidalCategory
noncomputable section
universe u

namespace Flang.Frames.Recognition.Smith.Closure
variable {X Y Z : SSet.{u}}

/-- A countable collection of consequences for each simplex. -/
structure Rules (X Y : SSet.{u}) where
  out : ∀ n : Index, X.obj n → ∀ m : Index, Set (Y.obj m)
  small : ∀ n x m, (out n x m).Countable

namespace Rules

def union (a b : Rules X Y) : Rules X Y where
  out n x m := a.out n x m ∪ b.out n x m
  small _ _ _ := (a.small _ _ _).union (b.small _ _ _)

def orbit (X : SSet.{u}) : Rules X X where
  out n x m := Set.range (fun f : n ⟶ m => X.map f x)
  small n x m := by
    have := Double.countableHom n m
    exact Set.countable_range _

def along (f : X ⟶ Y) : Rules X Y where
  out n x m := Set.range (fun u : n ⟶ m => Y.map u (f.app n x))
  small n x m := by
    have := Double.countableHom n m
    exact Set.countable_range _

theorem mem_along (f : X ⟶ Y) (n : Index) (x : X.obj n) :
    f.app n x ∈ (along f).out n x n :=
  ⟨𝟙 _,by dsimp only; rw [Y.map_id]; rfl⟩

theorem interval_countable (n : Index) : Countable (J.{u}.obj n) :=
  inferInstanceAs (Countable (ULift.{u} (Fin (n.unop.len+1) → Fin 2)))

def track (h : X ⊗ J ⟶ Y) : Rules X Y where
  out n x m := ⋃ t : J.obj n, Set.range (fun u : n ⟶ m => Y.map u (h.app n (x,t)))
  small n x m := by
    have := Double.countableHom n m
    have := interval_countable.{u} n
    exact Set.countable_iUnion (fun _ => Set.countable_range _)

def Holds (r : Rules X Y) (A : X.Subcomplex) (B : Y.Subcomplex) : Prop :=
  ∀ n x, x ∈ A.obj n → ∀ m, r.out n x m ⊆ B.obj m

theorem split {r s : Rules X Y} {A : X.Subcomplex} {B : Y.Subcomplex}
    (h : (r.union s).Holds A B) : r.Holds A B ∧ s.Holds A B :=
  ⟨fun n x hx m _ hy => h n x hx m (.inl hy),fun n x hx m _ hy => h n x hx m (.inr hy)⟩

theorem induced {f : X ⟶ Y} {A : X.Subcomplex} {B : Y.Subcomplex}
    (h : (along f).Holds A B) :
    ∃ g : A.toSSet ⟶ B.toSSet, g ≫ B.ι = A.ι ≫ f := by
  have u : Subcomplex.range (A.ι ≫ f) ≤ B := by
    rintro n _ ⟨x,rfl⟩
    exact h n _ x.property n (mem_along f n x.val)
  exact ⟨_,Subcomplex.lift_ι _ u⟩


/-- A finite zigzag of J-homotopies can be restricted as soon as its
countable set of dependencies is included. -/
theorem zigzag {f g : X ⟶ Y} (e : Quot.mk (Step X Y) f = Quot.mk _ g) :
    ∃ r : Rules X Y, ∀ (A : X.Subcomplex) (B : Y.Subcomplex), r.Holds A B →
      ∃ (l k : A.toSSet ⟶ B.toSSet), l ≫ B.ι = A.ι ≫ f ∧ k ≫ B.ι = A.ι ≫ g ∧
        Quot.mk (Step A.toSSet B.toSSet) l = Quot.mk _ k := by
  have e' := Quot.eq.mp e
  clear e
  induction e' with
  | rel f g h =>
    obtain ⟨t⟩ := h
    refine ⟨track t,?_⟩
    intro A B hr
    have u : Subcomplex.range (A.ι ▷ J ≫ t) ≤ B := by
      rintro n _ ⟨⟨x,v⟩,rfl⟩
      exact hr n _ x.property n (Set.mem_iUnion.mpr
        ⟨v,𝟙 n,by dsimp only; rw [Y.map_id]; rfl⟩)
    let w := Subcomplex.lift _ u
    exact ⟨endAt _ 0 ≫ w,endAt _ 1 ≫ w,rfl,rfl,Quot.sound (.join w)⟩
  | refl f =>
    refine ⟨along f,?_⟩
    intro A B h
    obtain ⟨l,e⟩ := induced h
    exact ⟨l,l,e,e,rfl⟩
  | symm _ _ _ ih =>
    obtain ⟨r,h⟩ := ih
    refine ⟨r,?_⟩
    intro A B hr
    obtain ⟨l,k,a,b,e⟩ := h A B hr
    exact ⟨k,l,b,a,e.symm⟩
  | trans _ _ _ _ _ ih ik =>
    obtain ⟨r,h⟩ := ih
    obtain ⟨s,w⟩ := ik
    refine ⟨r.union s,?_⟩
    intro A B hr
    obtain ⟨l,k,a,b,e⟩ := h A B (split hr).1
    obtain ⟨m,n,c,d,z⟩ := w A B (split hr).2
    have eq : k = m := (cancel_mono B.ι).mp (b.trans c.symm)
    subst m
    exact ⟨l,n,a,d,e.trans z⟩


abbrev Family (X : SSet.{u}) := ∀ n : Index, Set (X.obj n)
def Small (a : Family X) : Prop := ∀ n, (a n).Countable

def spread (r : Rules X Y) (a : Family X) : Family Y :=
  fun m => ⋃ n, ⋃ x ∈ a n, r.out n x m

theorem small_spread (r : Rules X Y) {a : Family X} (ha : Small a) : Small (r.spread a) := by
  have : Countable Index := Function.Injective.countable (f := fun n : Index => n.unop.len)
    (fun _ _ h => Opposite.unop_injective (SimplexCategory.ext h))
  exact fun m => Set.countable_iUnion
    (fun n => (ha n).biUnion (fun x _ => r.small n x m))

theorem mem_spread (r : Rules X Y) {a : Family X} {n : Index} {x : X.obj n} (hx : x ∈ a n)
    (m : Index) : r.out n x m ⊆ r.spread a m :=
  fun _ hy => Set.mem_iUnion.mpr ⟨n,Set.mem_iUnion.mpr ⟨x,Set.mem_iUnion.mpr ⟨hx,hy⟩⟩⟩

theorem iterate (r : Rules X X) (s : Rules Y Y) (p : Rules X Y) (q : Rules Y X)
    (a : Family X) (b : Family Y) (ha : Small a) (hb : Small b) :
    ∃ (A : X.Subcomplex) (B : Y.Subcomplex), a ≤ A.obj ∧ b ≤ B.obj ∧
      Small A.obj ∧ Small B.obj ∧ r.Holds A A ∧ s.Holds B B ∧ p.Holds A B ∧ q.Holds B A := by
  let u := (orbit X).union r
  let v := (orbit Y).union s
  let step := fun w : Family X × Family Y =>
    (fun m => u.spread w.1 m ∪ q.spread w.2 m,fun m => v.spread w.2 m ∪ p.spread w.1 m)
  let H : ℕ → Family X × Family Y := Nat.rec (a,b) (fun _ => step)
  have sm (i : ℕ) : Small (H i).1 ∧ Small (H i).2 := by
    induction i with
    | zero => exact ⟨ha,hb⟩
    | succ i e =>
      exact ⟨fun m => (u.small_spread e.1 m).union (q.small_spread e.2 m),
        fun m => (v.small_spread e.2 m).union (p.small_spread e.1 m)⟩
  let A : X.Subcomplex := {
    obj n := ⋃ i, (H i).1 n
    map := by
      intro n m f x hx
      obtain ⟨i,hx⟩ := Set.mem_iUnion.mp hx
      exact Set.mem_iUnion.mpr ⟨i+1,Or.inl (u.mem_spread (a := (H i).1) hx m (.inl ⟨f,rfl⟩))⟩ }
  let B : Y.Subcomplex := {
    obj n := ⋃ i, (H i).2 n
    map := by
      intro n m f x hx
      obtain ⟨i,hx⟩ := Set.mem_iUnion.mp hx
      exact Set.mem_iUnion.mpr ⟨i+1,Or.inl (v.mem_spread (a := (H i).2) hx m (.inl ⟨f,rfl⟩))⟩ }
  refine ⟨A,B,fun n x h => Set.mem_iUnion.mpr ⟨0,h⟩,fun n x h => Set.mem_iUnion.mpr ⟨0,h⟩,
    fun m => Set.countable_iUnion (fun i => (sm i).1 m),
    fun m => Set.countable_iUnion (fun i => (sm i).2 m),?_,?_,?_,?_⟩
  all_goals
    intro n x hx m y hy
    obtain ⟨i,hx⟩ := Set.mem_iUnion.mp hx
    refine Set.mem_iUnion.mpr ⟨i+1,?_⟩
  · exact Or.inl (u.mem_spread (a := (H i).1) hx m (.inr hy))
  · exact Or.inl (v.mem_spread (a := (H i).2) hx m (.inr hy))
  · exact Or.inr (p.mem_spread (a := (H i).1) hx m hy)
  · exact Or.inr (q.mem_spread (a := (H i).2) hx m hy)
end Rules


theorem inverse {f : X ⟶ Y} (hf : categorical f) (hx : Quasicategory X) (hy : Quasicategory Y) :
    ∃ g : Y ⟶ X, Quot.mk (Step X X) (f ≫ g) = Quot.mk _ (𝟙 X) ∧
      Quot.mk (Step Y Y) (g ≫ f) = Quot.mk _ (𝟙 Y) := by
  obtain ⟨c,e⟩ := (hf X hx).2 (Quot.mk _ (𝟙 X))
  obtain ⟨g,rfl⟩ := Quot.exists_rep c
  have E : Quot.mk (Step X X) (f ≫ g) = Quot.mk _ (𝟙 X) := e
  refine ⟨g,E,(hf Y hy).1 ?_⟩
  let post : Classes X X → Classes X Y := Quot.lift (fun t => Quot.mk _ (t ≫ f)) (by
    rintro _ _ ⟨w⟩
    exact Quot.sound (.join (w ≫ f)))
  change Quot.mk (Step X Y) (f ≫ g ≫ f) = Quot.mk _ (f ≫ 𝟙 _)
  have h : Quot.mk (Step X Y) ((f ≫ g) ≫ f) = Quot.mk _ (𝟙 X ≫ f) := congrArg post E
  simpa only [Category.assoc,Category.comp_id,Category.id_comp] using h

theorem of_inverse {f : X ⟶ Y} {g : Y ⟶ X}
    (e : Quot.mk (Step X X) (f ≫ g) = Quot.mk _ (𝟙 X))
    (d : Quot.mk (Step Y Y) (g ≫ f) = Quot.mk _ (𝟙 Y)) : categorical f := by
  intro Q _
  have cancels {A B : SSet.{u}} (p : A ⟶ B) (q : B ⟶ A)
      (w : Quot.mk (Step A A) (p ≫ q) = Quot.mk _ (𝟙 A)) :
      restrict p Q ∘ restrict q Q = id := by
    let l : Classes A A → Classes A Q → Classes A Q :=
      Quot.lift (fun t => restrict t Q) (by rintro _ _ ⟨k⟩; exact restrict_step k Q)
    rw [← restrict_comp,← restrict_id A Q]
    exact congrArg l w
  exact ⟨fun _ _ h => by
    have d := congrFun (cancels g f d)
    exact (d _).symm.trans ((congrArg (restrict g Q) h).trans (d _)),
    fun x => ⟨restrict g Q x,congrFun (cancels f g e) x⟩⟩


theorem restrict_zigzag {f g : X ⟶ X}
    (e : Quot.mk (Step X X) f = Quot.mk _ g) :
    ∃ r : Rules X X, ∀ A : X.Subcomplex, r.Holds A A →
      ∀ l k : A.toSSet ⟶ A.toSSet, l ≫ A.ι = A.ι ≫ f → k ≫ A.ι = A.ι ≫ g →
        Quot.mk (Step A.toSSet A.toSSet) l = Quot.mk _ k := by
  obtain ⟨r,h⟩ := Rules.zigzag e
  refine ⟨r,?_⟩
  intro A hA l k hl hk
  obtain ⟨x,y,hx,hy,e⟩ := h A A hA
  have a : l = x := (cancel_mono A.ι).mp (hl.trans hx.symm)
  have b : k = y := (cancel_mono A.ι).mp (hk.trans hy.symm)
  rwa [a,b]


/-- Simultaneous countable closure under the two maps and their homotopy
zigzags produces an equivalence on the smaller subcomplexes. -/
theorem restrict_equivalence {f : X ⟶ Y} (hf : categorical f) (hx : Quasicategory X)
    (hy : Quasicategory Y) (r : Rules X X) (s : Rules Y Y)
    (a : Rules.Family X) (b : Rules.Family Y) (ha : Rules.Small a) (hb : Rules.Small b) :
    ∃ (A : X.Subcomplex) (B : Y.Subcomplex), a ≤ A.obj ∧ b ≤ B.obj ∧
      Rules.Small A.obj ∧ Rules.Small B.obj ∧ r.Holds A A ∧ s.Holds B B ∧
      ∃ l : A.toSSet ⟶ B.toSSet, l ≫ B.ι = A.ι ≫ f ∧ categorical l := by
  obtain ⟨g,e,d⟩ := inverse hf hx hy
  obtain ⟨u,hu⟩ := restrict_zigzag e
  obtain ⟨v,hv⟩ := restrict_zigzag d
  obtain ⟨A,B,hA,hB,sA,sB,ra,sb,p,q⟩ :=
    Rules.iterate (r.union u) (s.union v) (.along f) (.along g) a b ha hb
  obtain ⟨l,hl⟩ := Rules.induced p
  obtain ⟨k,hk⟩ := Rules.induced q
  refine ⟨A,B,hA,hB,sA,sB,(Rules.split ra).1,(Rules.split sb).1,l,hl,of_inverse (g := k) ?_ ?_⟩
  · apply hu A (Rules.split ra).2
    · rw [Category.assoc,hk,← Category.assoc,hl,Category.assoc]
    · simp
  · apply hv B (Rules.split sb).2
    · rw [Category.assoc,hl,← Category.assoc,hk,Category.assoc]
    · simp


theorem replace (A : Replacement X) (B : Replacement Y) (f : X ⟶ Y)
    (hf : categorical f) : ∃ t : A.R ⟶ B.R, A.j ≫ t = f ≫ B.j ∧ categorical t := by
  have := ((tested_quasi _).mpr B.quasicat) A.j ⟨A.mono,A.weak⟩
  let sq : CommSq (f ≫ B.j) A.j (terminal.from B.R) (terminal.from A.R) :=
    ⟨Subsingleton.elim _ _⟩
  exact ⟨sq.lift,sq.fac_left,(test_pre _ _ A.weak).mp (by
    rw [sq.fac_left]
    exact test_comp hf B.weak)⟩

theorem descend (A : Replacement X) (B : Replacement Y) (f : X ⟶ Y)
    (t : A.R ⟶ B.R) (w : A.j ≫ t = f ≫ B.j)
    (U : A.R.Subcomplex) (V : B.R.Subcomplex)
    (a : ∀ n y, y ∈ U.obj n → ∀ m, A.need n y m ⊆ U.obj m)
    (b : ∀ n y, y ∈ V.obj n → ∀ m, B.need n y m ⊆ V.obj m)
    (l : U.toSSet ⟶ V.toSSet) (e : l ≫ V.ι = U.ι ≫ t) (hl : categorical l) :
    ∃ g : (U.preimage A.j).toSSet ⟶ (V.preimage B.j).toSSet,
      g ≫ (V.preimage B.j).ι = (U.preimage A.j).ι ≫ f ∧ categorical g := by
  obtain ⟨k,hk,hA⟩ := A.good U a
  obtain ⟨r,hr,hB⟩ := B.good V b
  let S := U.preimage A.j
  let T := V.preimage B.j
  have eq : (k ≫ l) ≫ V.ι = (S.ι ≫ f) ≫ B.j := by
    rw [Category.assoc,e,← Category.assoc,hk,Category.assoc,w,Category.assoc]
  have sub : Subcomplex.range (S.ι ≫ f) ≤ T := by
    rintro n _ ⟨x,rfl⟩
    change B.j.app n ((S.ι ≫ f).app n x) ∈ V.obj n
    have d := ConcreteCategory.congr_hom (NatTrans.congr_app eq n) (show S.toSSet.obj n from x)
    change ((k ≫ l).app n x).val = B.j.app n ((S.ι ≫ f).app n x) at d
    rw [← d]
    exact ((k ≫ l).app n x).property
  let g := Subcomplex.lift _ sub
  have hg : g ≫ T.ι = S.ι ≫ f := Subcomplex.lift_ι _ sub
  refine ⟨g,hg,(test_post _ r hB).mp ?_⟩
  have u : g ≫ r = k ≫ l := by
    apply (cancel_mono V.ι).mp
    rw [eq,Category.assoc,hr,← Category.assoc,hg]
  rw [u]
  exact test_comp hA hl


theorem preimage_countable (A : Replacement X) (U : A.R.Subcomplex)
    (h : Rules.Small U.obj) : countableS (U.preimage A.j).toSSet := by
  have := A.mono
  intro n
  exact ((h n).preimage (injective_of_mono (A.j.app n))).to_subtype

/-- Countable subobjects of the source and target of a categorical
equivalence extend to a countable subarrow which is again a categorical
equivalence. -/
theorem enlargement : Enlargement countableS categorical.{u} := by
  intro L K X Y f hf i j _ _ hi hj
  let A := countableReplacement X
  let B := countableReplacement Y
  obtain ⟨t,w,ht⟩ := replace A B f hf
  let a := Subcomplex.range (i ≫ A.j)
  let b := Subcomplex.range (j ≫ B.j)
  have ha : Rules.Small a.obj := by
    intro n
    have := hi n
    exact Set.countable_range ((i ≫ A.j).app n)
  have hb : Rules.Small b.obj := by
    intro n
    have := hj n
    exact Set.countable_range ((j ≫ B.j).app n)
  obtain ⟨U,V,hu,hv,su,sv,r,s,l,e,hl⟩ := restrict_equivalence ht A.quasicat B.quasicat
    ⟨A.need,A.small⟩ ⟨B.need,B.small⟩ a.obj b.obj ha hb
  obtain ⟨g,eg,hg⟩ := descend A B f t w U V r s l e hl
  have u : Subcomplex.range i ≤ U.preimage A.j := by
    rintro n _ ⟨x,rfl⟩
    exact hu n ⟨x,rfl⟩
  have v : Subcomplex.range j ≤ V.preimage B.j := by
    rintro n _ ⟨x,rfl⟩
    exact hv n ⟨x,rfl⟩
  exact ⟨_,_,g,preimage_countable A U su,preimage_countable B V sv,hg,_,_,
    inferInstance,inferInstance,eg.symm,_,_,Subcomplex.lift_ι _ u,Subcomplex.lift_ι _ v⟩

def solutions : Solutions categorical.{u} := categoricalSolutions enlargement

theorem functorial : Functorial categorical.{u} :=
  categorical_functorial solutions (cellular_of_endpoints (fun _ h => quasi_endpoints h))

theorem factor : AcyclicFactor categorical.{u} := by
  have := functorial.{u}
  infer_instance

end Flang.Frames.Recognition.Smith.Closure
end
end

#print axioms Flang.Frames.Recognition.Smith.Closure.enlargement
#print axioms Flang.Frames.Recognition.Smith.Closure.solutions
#print axioms Flang.Frames.Recognition.Smith.Closure.functorial
#print axioms Flang.Frames.Recognition.Smith.Closure.factor
