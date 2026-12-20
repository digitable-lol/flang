module

public import Witness

/-!
# Countably many dependencies in an inner horn resolution

The replacement attaches all inner horns at each of ω stages. For each
simplex born in a cell, record the image of that entire cell. A subcomplex
closed under these dependencies inherits an inner anodyne inclusion
from its preimage in the original simplicial set.

To prove this last assertion, embed the source of a lifting problem in
an injective simplicial set. While building the lift over the ambient
resolution, impose the original square only on the chosen subcomplex.
On each cell either this condition applies everywhere or it adds no
constraint beyond the attaching horn.
-/

@[expose] public section
open CategoryTheory CategoryTheory.Limits SSet Opposite
open CategoryTheory.MorphismProperty HomotopicalAlgebra
open scoped Simplicial MonoidalCategory
noncomputable section
universe u

namespace Flang.Frames.Recognition.CountableReplacement
variable {X Y Z D E I : SSet.{u}}

abbrev Rules (Y : SSet.{u}) := ∀ n : Index, Y.obj n → ∀ m : Index, Set (Y.obj m)
def SmallRules (r : Rules Y) : Prop := ∀ n y m, (r n y m).Countable
def Stable (r : Rules Y) (T : Y.Subcomplex) : Prop :=
  ∀ n y, y ∈ T.obj n → ∀ m, r n y m ⊆ T.obj m

abbrev Hits (b : X ⟶ Z) (T : Z.Subcomplex) :=
  ∀ n x, b.app n x ∈ T.obj n

def Accepts (ok : ∀ n : Index, Z.obj n → I.obj n → Prop) (b : X ⟶ Z) (g : X ⟶ I) : Prop :=
  ∀ n x, ok n (b.app n x) (g.app n x)

structure Test (Z I : SSet.{u}) where
  T : Z.Subcomplex
  ok : ∀ n : Index, Z.obj n → I.obj n → Prop
  outside : ∀ n z, z ∉ T.obj n → ∀ i, ok n z i
  horn {A B : SSet.{u}} (i : A ⟶ B) (hi : innerHornInclusions i)
      (b : B ⟶ Z) (f : A ⟶ I) (hb : Hits b T) (hf : Accepts ok (i ≫ b) f) :
      ∃ g, i ≫ g = f ∧ Accepts ok b g

def Sound (j : X ⟶ Y) (r : Rules Y) : Prop :=
  ∀ {Z I : SSet.{u}} [Injective I] (t : Test Z I) (b : Y ⟶ Z) (f : X ⟶ I),
    Stable r (t.T.preimage b) → Accepts t.ok (j ≫ b) f → ∃ g, j ≫ g = f ∧ Accepts t.ok b g

abbrev Horn := innerHornInclusions.{u}.homFamily
abbrev Layer (j : X ⟶ Y) := AttachCells.{u} Horn j

section
variable {j : X ⟶ Y} (c : Layer j)
abbrev dom (k : c.ι) := (c.π k).1.left
abbrev cod (k : c.ι) := (c.π k).1.right
abbrev hornAt (k : c.ι) : dom c k ⟶ cod c k := Horn (c.π k)
abbrev attach (k : c.ι) : dom c k ⟶ X := c.cofan₁.inj k ≫ c.g₁

theorem cellComm (k : c.ι) : hornAt c k ≫ c.cell k = attach c k ≫ j := by
  unfold attach
  rw [Category.assoc,c.isPushout.w,← Category.assoc,c.hm,Category.assoc]
  rfl

theorem countCod (k : c.ι) (n : Index) : Countable ((cod c k).obj n) := by
  have hc : ∀ {A B : SSet.{u}} (i : A ⟶ B) (_ : innerHornInclusions i), Countable (B.obj n) := by
    rintro _ _ _ ⟨k,h0,hn⟩
    infer_instance
  exact hc (hornAt c k) (c.π k).2

/-- Label a new simplex by its cell. All old simplices have the same empty label. -/
theorem labels (n : Index) :
    ∃ t : Y.obj n → Option c.ι, ∀ (k : c.ι) (x : (cod c k).obj n),
      x ∉ Set.range ((hornAt c k).app n) → t ((c.cell k).app n x) = some k := by
  classical
  let F := (evaluation Index (Type u)).obj n
  let h₁ := (Cofan.isColimitMapCoconeEquiv F _ c.cofan₁) (isColimitOfPreserves F c.isColimit₁)
  let h₂ := (Cofan.isColimitMapCoconeEquiv F _ c.cofan₂) (isColimitOfPreserves F c.isColimit₂)
  let a : X.obj n ⟶ Option c.ι := TypeCat.ofHom (fun _ => none)
  let b (k : c.ι) : (cod c k).obj n ⟶ Option c.ι :=
    TypeCat.ofHom fun x => if x ∈ Set.range ((hornAt c k).app n) then none else some k
  let d := Cofan.IsColimit.desc h₂ b
  have hd (k) : (c.cofan₂.inj k).app n ≫ d = b k := Cofan.IsColimit.fac h₂ b k
  have w : c.g₁.app n ≫ a = c.m.app n ≫ d := by
    apply Cofan.IsColimit.hom_ext h₁
    intro k
    change (c.cofan₁.inj k).app n ≫ _ = (c.cofan₁.inj k).app n ≫ _
    have eq : (c.cofan₁.inj k).app n ≫ c.m.app n = (hornAt c k).app n ≫ (c.cofan₂.inj k).app n := NatTrans.congr_app (c.hm k) n
    rw [← Category.assoc ((c.cofan₁.inj k).app n) (c.m.app n), eq, Category.assoc,hd]
    apply ConcreteCategory.hom_ext
    intro x
    exact (ite_eq_left (show (hornAt c k).app n x ∈ Set.range ((hornAt c k).app n) from ⟨x,rfl⟩)).symm
  let q := c.isPushout.map F
  refine ⟨q.desc a d w, ?_⟩
  intro k x h
  have eq : (c.cell k).app n ≫ q.desc a d w = b k := by
    change (c.cofan₂.inj k).app n ≫ F.map c.g₂ ≫ q.desc a d w = _
    rw [q.inr_desc,hd]
  exact (ConcreteCategory.congr_hom eq x).trans (ite_eq_right h)

theorem glue {f : X ⟶ I} (g : ∀ k, cod c k ⟶ I)
    (h : ∀ k, hornAt c k ≫ g k = attach c k ≫ f) :
    ∃ z, j ≫ z = f ∧ ∀ k, c.cell k ≫ z = g k := by
  let d := Cofan.IsColimit.desc c.isColimit₂ g
  have w : c.g₁ ≫ f = c.m ≫ d := by
    apply Cofan.IsColimit.hom_ext c.isColimit₁
    intro k
    rw [← Category.assoc, ← Category.assoc, c.hm,Category.assoc (Horn _),Cofan.IsColimit.fac]
    exact (h k).symm
  refine ⟨c.isPushout.desc f d w,c.isPushout.inl_desc _ _ _,?_⟩
  intro k
  rw [c.cell_def,Category.assoc,c.isPushout.inr_desc,Cofan.IsColimit.fac]

include c in
theorem cover (n : Index) (y : Y.obj n) :
    (∃ x, j.app n x = y) ∨ ∃ (k : c.ι) (x : (cod c k).obj n), (c.cell k).app n x = y := by
  let F := (evaluation Index (Type u)).obj n
  let q := c.isPushout.map F
  rcases Types.jointly_surjective_of_isColimit q.isColimit y with ⟨k,x,h⟩
  cases k with
  | none => exact Or.inl ⟨c.g₁.app n x,h⟩
  | some k =>
    cases k
    · exact Or.inl ⟨x,h⟩
    obtain ⟨⟨k⟩,a,rfl⟩ := Types.jointly_surjective_of_isColimit (isColimitOfPreserves F c.isColimit₂) x
    exact Or.inr ⟨k,a,h⟩

include c in
/-- In a single pushout, selecting a new simplex selects its whole cell. -/
theorem layer_rules : ∃ r : Rules Y, SmallRules r ∧ Sound j r := by
  classical
  choose t ht using labels c
  let r : Rules Y := fun n x m => match t n x with
    | none => ∅
    | some k => Set.range ((c.cell k).app m)
  refine ⟨r,?_,?_⟩
  · intro n y m
    unfold r
    split
    · exact Set.countable_empty
    · rename_i k _
      have := countCod c k m
      exact Set.countable_range _
  intro Z I inj d b f st hf
  have build (k : c.ι) :
      ∃ g : cod c k ⟶ I, hornAt c k ≫ g = attach c k ≫ f ∧ Accepts d.ok (c.cell k ≫ b) g := by
    have hu : Accepts d.ok (hornAt c k ≫ c.cell k ≫ b) (attach c k ≫ f) := by
      rw [← Category.assoc, cellComm, Category.assoc]
      exact fun n x => hf n ((attach c k).app n x)
    by_cases h : Hits (c.cell k ≫ b) d.T
    · exact d.horn _ (c.π k).2 _ _ h hu
    have : Mono (hornAt c k) := innerHornInclusions_le_monomorphisms _ (c.π k).2
    let l := Injective.factorThru (attach c k ≫ f) (hornAt c k)
    have hl : hornAt c k ≫ l = attach c k ≫ f := Injective.comp_factorThru _ _
    refine ⟨l,hl,?_⟩
    intro n x
    by_cases hx : x ∈ Set.range ((hornAt c k).app n)
    · obtain ⟨u,rfl⟩ := hx
      rw [← hl] at hu
      exact hu n u
    apply d.outside
    intro hx'
    apply h
    intro m y
    apply st n ((c.cell k).app n x) hx' m
    unfold r
    rw [ht n k x hx]
    exact ⟨y,rfl⟩
  choose g hg ok using build
  obtain ⟨z,hz,hg'⟩ := glue c g hg
  refine ⟨z,hz,?_⟩
  intro n y
  rcases cover c n y with ⟨x,rfl⟩|⟨k,x,rfl⟩
  · rw [← hz] at hf
    exact hf n x
  · have h := ok k
    rw [← hg' k] at h
    exact h n x
end

def Layers : MorphismProperty SSet.{u} := fun _ _ i => Nonempty (Layer i)

theorem layers_inner : Layers.{u} ≤ innerAnodyneExtensions := by
  intro X Y j hj
  obtain ⟨c⟩ := hj
  have hh := c.pushouts_coproducts
  unfold Horn at hh
  rw [ofHoms_homFamily] at hh
  have e : (coproducts.{u} innerHornInclusions.{u}).pushouts ≤ innerAnodyneExtensions := by
    rw [pushouts_le_iff,coproducts_le_iff]
    exact le_llp_rlp _
  exact e j hh

section
variable {j : X ⟶ Y} (c : Layers.TransfiniteCompositionOfShape ℕ j)

abbrev inc (k : ℕ) : c.F.obj k ⟶ Y := c.incl.app k
abbrev step (k : ℕ) : c.F.obj k ⟶ c.F.obj (k+1) := c.F.map (homOfLE (Nat.le_succ k))

theorem inc_mono (k : ℕ) : Mono (inc c k) := by
  have := IsStableUnderTransfiniteComposition.shrink₀.{u} innerAnodyneExtensions.{u}
  exact innerMono ((c.ofLE layers_inner).mem_incl_app k)

theorem step_inc (k : ℕ) : step c k ≫ inc c (k+1) = inc c k := by
  exact (c.incl.naturality (homOfLE (Nat.le_succ k))).trans (Category.comp_id _)

theorem zero_inc : c.isoBot.hom ≫ j = inc c 0 := by
  exact (congrArg (c.isoBot.hom ≫ ·) c.fac.symm).trans (Iso.hom_inv_id_assoc c.isoBot _)

theorem colimit_glue (g : ∀ k, c.F.obj k ⟶ I)
    (h : ∀ k, step c k ≫ g (k+1) = g k) :
    ∃ z : Y ⟶ I, ∀ k, inc c k ≫ z = g k := by
  have w (a b : ℕ) (u : a ≤ b) : c.F.map (homOfLE u) ≫ g b = g a := by
    induction u with
    | refl => change c.F.map (𝟙 a) ≫ g a = g a; rw [c.F.map_id,Category.id_comp]
    | @step b u ih =>
      rw [show homOfLE (Nat.le.step u) = homOfLE u ≫ homOfLE (Nat.le_succ b) from
        Subsingleton.elim _ _,Functor.map_comp,Category.assoc,h,ih]
  let d : Cocone c.F := { pt := I, ι := {
    app := g
    naturality := fun a b u => (w a b (leOfHom u)).trans (Category.comp_id _).symm }}
  exact ⟨c.isColimit.desc d,fun k => c.isColimit.fac d k⟩

include c in
/-- Transport the dependencies at all stages to the colimit. The stage maps
are monic, so a simplex has at most one representative at each stage. -/
theorem seq_rules : ∃ r : Rules Y, SmallRules r ∧ Sound j r := by
  have ex (k : ℕ) : ∃ r, SmallRules r ∧ Sound (step c k) r := by
    obtain ⟨t⟩ := c.map_mem k (not_isMax _)
    exact layer_rules t
  choose r hr hs using ex
  let fiber (n : Index) (y : Y.obj n) (k : ℕ) :=
    { x // (inc c (k+1)).app n x = y }
  let R : Rules Y := fun n y m => ⋃ k : ℕ, ⋃ x : fiber n y k,
    (inc c (k+1)).app m '' r k n x.val m
  refine ⟨R,?_,?_⟩
  · intro n y m
    apply Set.countable_iUnion
    intro k
    have q := (NatTrans.mono_iff_mono_app _).mp (inc_mono c (k+1)) n
    have : Subsingleton (fiber n y k) :=
      ⟨fun a b => Subtype.ext ((mono_iff_injective _).mp q (a.2.trans b.2.symm))⟩
    exact Set.countable_iUnion fun x => (hr k n x.val m).image _
  intro Z I inj d b f st hf
  let valid (k : ℕ) := { g : c.F.obj k ⟶ I // Accepts d.ok (inc c k ≫ b) g }
  have vb : Accepts d.ok (inc c 0 ≫ b) (c.isoBot.hom ≫ f) := by
    rw [← zero_inc,Category.assoc]
    exact fun n x => hf n (c.isoBot.hom.app n x)
  have ex (k : ℕ) (g : valid k) : ∃ g' : valid (k+1), step c k ≫ g'.val = g.val := by
    have h : Stable (r k) (d.T.preimage (inc c (k+1) ≫ b)) := by
      intro n y hy m x hx
      exact st n ((inc c (k+1)).app n y) hy m
        (Set.mem_iUnion.mpr ⟨k,Set.mem_iUnion.mpr ⟨⟨y,rfl⟩,x,hx,rfl⟩⟩)
    obtain ⟨u,hu,vu⟩ := hs k d _ g.val h (by rw [← Category.assoc,step_inc]; exact g.2)
    exact ⟨⟨u,vu⟩,hu⟩
  choose next hn using ex
  let g : ∀ k, valid k := Nat.rec (motive := valid) ⟨_,vb⟩ next
  obtain ⟨z,hz⟩ := colimit_glue c (fun k => (g k).val) (fun k => hn k (g k))
  refine ⟨z,?_,?_⟩
  · rw [← c.fac,Category.assoc]
    exact (congrArg (c.isoBot.inv ≫ ·) (hz 0)).trans (Iso.inv_hom_id_assoc c.isoBot f)
  intro n y
  obtain ⟨k,x,hx⟩ := Types.jointly_surjective_of_isColimit
    (isColimitOfPreserves ((evaluation Index (Type u)).obj n) c.isColimit) y
  change (inc c k).app n x = y at hx
  subst y
  have v := (g k).2
  rw [← hz k] at v
  exact v n x

end

section
variable (T : Y.Subcomplex) (a : E ⟶ I) (p : E ⟶ D) (y : T.toSSet ⟶ D)

def ok (n : Index) (z : Y.obj n) (i : I.obj n) : Prop :=
  ∀ h : z ∈ T.obj n, ∃ e, a.app n e = i ∧ p.app n e = y.app n ⟨z,h⟩

theorem okLift [Mono a] (b : X ⟶ T.toSSet) (f : X ⟶ I)
    (h : Accepts (ok T a p y) (b ≫ T.ι) f) :
    ∃ k : X ⟶ E, k ≫ a = f ∧ k ≫ p = b ≫ y := by
  choose v hv hy using fun n x => h n x (b.app n x).2
  let k : X ⟶ E := {
    app n := TypeCat.ofHom (v n)
    naturality := by
      intro m n u
      apply (cancel_mono (a.app n)).mp
      rw [Category.assoc,Category.assoc,a.naturality]
      apply ConcreteCategory.hom_ext
      intro x
      exact (hv n (X.map u x)).trans ((NatTrans.naturality_apply f u x).trans
        (congrArg (I.map u) (hv m x).symm)) }
  exact ⟨k,by ext n x : 4; exact hv n x,by ext n x : 4; exact hy n x⟩

theorem ok_of_lift {b : X ⟶ T.toSSet} {k : X ⟶ E} (h : k ≫ p = b ≫ y) :
    Accepts (ok T a p y) (b ≫ T.ι) (k ≫ a) := by
  intro n x _
  exact ⟨k.app n x,rfl,ConcreteCategory.congr_hom (NatTrans.congr_app h n) x⟩

def guard [Mono a] (hp : innerFibrations p) : Test Y I where
  T := T
  ok := ok T a p y
  outside _ _ h _ z := (h z).elim
  horn := by
    intro A B i hi b f hb hf
    let l := Subcomplex.lift b (B := T) (by
      rintro n _ ⟨x,rfl⟩
      exact hb n x)
    obtain ⟨k,hk,hp'⟩ := okLift T a p y (i ≫ l) f hf
    have := hp i hi
    have sq : CommSq k i p (l ≫ y) := ⟨hp'.trans (Category.assoc _ _ _)⟩
    exact ⟨sq.lift ≫ a,by rw [← Category.assoc,sq.fac_left,hk],
      ok_of_lift T a p y (b := l) sq.fac_right⟩
end

def restricted (j : X ⟶ Y) (T : Y.Subcomplex) :
    (T.preimage j).toSSet ⟶ T.toSSet :=
  Subcomplex.lift ((T.preimage j).ι ≫ j) (by
    rintro n _ ⟨x,rfl⟩
    exact x.2)

theorem inner_restricted {j : X ⟶ Y} {r : Rules Y} (h : Sound j r)
    {T : Y.Subcomplex} (ht : Stable r T) : innerAnodyneExtensions (restricted j T) := by
  intro E D p hp
  constructor
  intro f y w
  let : EnoughInjectives SSet.{u} := diagramInjectives (C := Type u)
  let a := Injective.ι E
  let g := Injective.factorThru (f ≫ a) (T.preimage j).ι
  have hg : (T.preimage j).ι ≫ g = f ≫ a := Injective.comp_factorThru _ _
  have okg : Accepts (ok T a p y) (j ≫ 𝟙 Y) g := by
    intro n x hx
    let x' : (T.preimage j).toSSet.obj n := ⟨x,hx⟩
    exact ⟨f.app n x',ConcreteCategory.congr_hom (NatTrans.congr_app hg.symm n) x',
      ConcreteCategory.congr_hom (NatTrans.congr_app w.w n) x'⟩
  obtain ⟨l,hl,v⟩ := h (guard T a p y hp) (𝟙 Y) g ht okg
  obtain ⟨k,hk,hp'⟩ := okLift T a p y (𝟙 T.toSSet) (T.ι ≫ l)
    (fun n x => v n x.val)
  refine ⟨⟨k,?_,hp'.trans (Category.id_comp _)⟩⟩
  apply (cancel_mono a).mp
  rw [Category.assoc,hk,← Category.assoc]
  change ((T.preimage j).ι ≫ j) ≫ l = _
  rw [Category.assoc,hl,hg]

attribute [local instance] Cardinal.fact_isRegular_aleph0 Cardinal.orderBotAleph0OrdToType

open SmallObject in
theorem nonempty_replacement (X : SSet.{u}) : Nonempty (Smith.Replacement X) := by
  let H := innerHornInclusions.{u}
  let j := ιObj H Cardinal.aleph0 (terminal.from X)
  let p := πObj H Cardinal.aleph0 (terminal.from X)
  have hj : innerAnodyneExtensions j := llp_rlp_ιObj H Cardinal.aleph0 (terminal.from X)
  have hp : innerFibrations p := rlp_πObj H Cardinal.aleph0 (terminal.from X)
  let c := relativeCellComplexιObj H Cardinal.aleph0 (terminal.from X)
  let d : Layers.TransfiniteCompositionOfShape Cardinal.aleph0.{u}.ord.ToType j :=
    { toTransfiniteCompositionOfShape := c.toTransfiniteCompositionOfShape
      map_mem := fun n hn => ⟨c.attachCells n hn⟩ }
  let e : ℕ ≃o Cardinal.aleph0.{u}.ord.ToType :=
    ULift.orderIso.{u}.symm.trans
      (OrderIso.ofRelIsoLT (Nonempty.some (by simp [← Ordinal.type_eq])))
  obtain ⟨r,hr,h⟩ := seq_rules (d.ofOrderIso e)
  exact ⟨{ R := obj H Cardinal.aleph0 (terminal.from X)
           j := j
           mono := innerMono hj
           weak := inner_test _ hj
           quasicat := (quasicategory_iff_of_isTerminal p terminalIsTerminal).2
             ((innerFibration_iff _).2 hp)
           need := r
           small := hr
           good := fun T ht => ⟨restricted j T,rfl,inner_test _ (inner_restricted h ht)⟩ }⟩

end Flang.Frames.Recognition.CountableReplacement

namespace Flang.Frames.Recognition.Smith

def countableReplacement (X : SSet.{u}) : Replacement X :=
  (CountableReplacement.nonempty_replacement X).some

end Flang.Frames.Recognition.Smith
end
end

#print axioms Flang.Frames.Recognition.CountableReplacement.layer_rules
#print axioms Flang.Frames.Recognition.CountableReplacement.seq_rules
#print axioms Flang.Frames.Recognition.CountableReplacement.inner_restricted
#print axioms Flang.Frames.Recognition.Smith.countableReplacement
