module
public import Filling
public import Mathlib.AlgebraicTopology.SimplicialSet.SubcomplexColimits

@[expose] public section
open CategoryTheory CategoryTheory.Limits Opposite HomotopicalAlgebra SSet
open SimplicialObject MonoidalCategory
open scoped Simplicial MonoidalCategory
noncomputable section
universe u

namespace Flang.Frames.Reedy
variable {W V : Space.{u}} {X Y : SSet.{u}}

/-- Include the image of the source and attach the first k degeneracies,
ordered by the pair of positions they identify. -/
def stage (i : W ⟶ V) (n k : ℕ) : (V _⦋n⦌).Subcomplex :=
  match n with
  | 0 => Subcomplex.range (i.app (op ⦋0⦌))
  | n + 1 => {
      obj m := {x | x ∈ Set.range ((i.app (op ⦋n+1⦌)).app m) ∨
        ∃ j : Fin (n+1), j.val < k ∧ x ∈ Set.range ((σ V j).app m)}
      map f := by
        rintro x (⟨y,rfl⟩|⟨j,hj,y,rfl⟩)
        · exact Or.inl ⟨_,NatTrans.naturality_apply (i.app (op ⦋n+1⦌)) f y⟩
        · exact Or.inr ⟨j,hj,_,NatTrans.naturality_apply (σ V j) f y⟩ }

abbrev relative (i : W ⟶ V) (n : ℕ) := stage i n n

theorem step (i : W ⟶ V) {n : ℕ} (j : Fin (n+1)) :
    stage i (n+1) (j.val+1) =
      stage i (n+1) j.val ⊔ Subcomplex.range (σ V j) := by
  ext m x
  constructor
  · rintro (h|⟨k,hk,y,e⟩)
    · exact Or.inl (Or.inl h)
    rcases Nat.lt_or_eq_of_le (Nat.le_of_lt_succ hk) with l | l
    · exact Or.inl (Or.inr ⟨k,l,y,e⟩)
    · rw [← Fin.ext l]
      exact Or.inr ⟨y,e⟩
  · rintro ((h|⟨k,hk,y,e⟩)|⟨y,e⟩)
    · exact Or.inl h
    · exact Or.inr ⟨k,Nat.lt_succ_of_lt hk,y,e⟩
    · exact Or.inr ⟨j,Nat.lt_succ_self _,y,e⟩

section
variable [ModelCategory SSet.{u}]
  (cof : ∀ {A B : SSet.{u}} (j : A ⟶ B), Cofibration j ↔ Mono j)

theorem range_weak (f : X ⟶ Y) [Mono f] [WeakEquivalence f] :
    WeakEquivalence (Subcomplex.range f).ι :=
  weakEquivalence_of_precomp_of_fac (Subcomplex.toRange_ι f)

include cof in
theorem adjoin (A : X.Subcomplex) (f : Y ⟶ X) [Mono f]
    [WeakEquivalence A.ι] [WeakEquivalence (A.preimage f).ι] :
    WeakEquivalence (A ⊔ Subcomplex.range f : X.Subcomplex).ι := by
  let B := Subcomplex.range f
  let D := A.preimage f
  let g := D.ι ≫ f
  let C := Subcomplex.range g
  have sq : Subcomplex.BicartSq C A B (A ⊔ B) := by
    refine ⟨rfl, ?_⟩
    ext m x
    constructor
    · rintro ⟨h, y, rfl⟩
      exact ⟨⟨y,h⟩,rfl⟩
    · rintro ⟨y,rfl⟩
      exact ⟨y.property,y.val,rfl⟩
  have stepWeak : WeakEquivalence (Subcomplex.homOfLE sq.le₁₃) :=
    weakEquivalence_of_precomp_of_fac
      (show Subcomplex.toRange g ≫ Subcomplex.homOfLE sq.le₁₃ = D.ι ≫ Subcomplex.toRange f from rfl)
  have hc : Cofibration (Subcomplex.homOfLE sq.le₁₃) := (cof _).mpr (mono_of_mono_fac
    (Subcomplex.homOfLE_ι sq.le₁₃))
  have hs := (trivialCofibrations SSet).of_isPushout sq.isPushout (mem_trivialCofibrations _)
  have := ((mem_trivialCofibrations_iff _).mp hs).2
  exact weakEquivalence_of_precomp_of_fac (Subcomplex.homOfLE_ι sq.le₂₄)

end

/-- A new degeneracy meets the preceding union in the same union one
degree lower. The section δ(j+1) preserves all earlier degeneracies. -/
theorem intersection (i : W ⟶ V) {n : ℕ} (j : Fin (n+1)) :
    (stage i (n+1) j.val).preimage (σ V j) = stage i n j.val := by
  ext m x
  have split : (δ V j.succ).app m ((σ V j).app m x) = x :=
    ConcreteCategory.congr_hom (NatTrans.congr_app (δ_comp_σ_succ V (i := j)) m) x
  constructor
  · rintro (⟨y,e⟩|⟨k,hk,y,e⟩)
    · have h : (i.app (op ⦋n⦌)).app m ((δ W j.succ).app m y) = x :=
        (across i (SimplexCategory.δ j.succ).op m y).trans
          ((congrArg ((δ V j.succ).app m) e).trans split)
      cases n with
      | zero => exact ⟨_,h⟩
      | succ _ => exact Or.inl ⟨_,h⟩
    · cases n with
      | zero => omega
      | succ n =>
        let l : Fin (n+1) := ⟨k.val, by omega⟩
        have hi : l.castSucc < j := hk
        have h := ConcreteCategory.congr_hom (NatTrans.congr_app (δ_comp_σ_of_gt V hi) m) y
        exact Or.inr ⟨l,hk,_, h.symm.trans ((congrArg ((δ V j.succ).app m) e).trans split)⟩
  · have src (y : (W _⦋n⦌).obj m) (e : (i.app (op ⦋n⦌)).app m y = x) :
        (σ V j).app m x ∈ Set.range ((i.app (op ⦋n+1⦌)).app m) := by
      subst x
      exact ⟨_,across i (SimplexCategory.σ j).op m y⟩
    cases n with
    | zero =>
      rintro ⟨y,e⟩
      exact Or.inl (src y e)
    | succ n =>
      rintro (⟨y,e⟩|⟨k,hk,y,rfl⟩)
      · exact Or.inl (src y e)
      · obtain ⟨l,rfl⟩ := Fin.eq_succ_of_ne_zero (show j ≠ 0 from fun e => by rw [e] at hk; exact Nat.not_lt_zero _ hk)
        have hkl : k ≤ l := Nat.le_of_lt_succ hk
        exact Or.inr ⟨k.castSucc,hk,_,ConcreteCategory.congr_hom
          (NatTrans.congr_app (σ_comp_σ V hkl) m) y⟩

theorem start (i : W ⟶ V) (n : ℕ) :
    stage i n 0 = Subcomplex.range (i.app (op ⦋n⦌)) := by
  cases n with
  | zero => rfl
  | succ n =>
    ext m x
    constructor
    · rintro (h|⟨j,h,_⟩)
      · exact h
      · omega
    · exact Or.inl

section
variable [ModelCategory SSet.{u}]
  (cof : ∀ {A B : SSet.{u}} (j : A ⟶ B), Cofibration j ↔ Mono j)
  (i : W ⟶ V) [Mono i] (h : Rowwise i)

include cof h

theorem stage_weak (n k : ℕ) (hk : k ≤ n) : WeakEquivalence (stage i n k).ι := by
  induction n generalizing k with
  | zero =>
    have : k = 0 := by omega
    subst k
    rw [start]
    have := h (op ⦋0⦌)
    exact range_weak _
  | succ n ih =>
    induction k with
    | zero =>
      rw [start]
      have := h (op ⦋n+1⦌)
      exact range_weak _
    | succ k hprev =>
      let j : Fin (n+1) := ⟨k,by omega⟩
      have := hprev (by omega)
      have : Mono (σ V j) := mono_of_mono_fac (δ_comp_σ_succ V (i := j))
      have : WeakEquivalence ((stage i (n+1) j.val).preimage (σ V j)).ι := by
        rw [intersection]
        exact ih _ (by omega)
      rw [step i j]
      exact adjoin cof _ _

theorem relative_weak (n : ℕ) : WeakEquivalence (relative i n).ι :=
  stage_weak cof i h n n le_rfl

end

section
variable (i : W ⟶ V) {n : ℕ}

def source (n : ℕ) : W _⦋n⦌ ⟶ (relative i n).toSSet :=
  (relative i n).lift (i.app (op ⦋n⦌)) (by
    cases n with
    | zero => exact le_rfl
    | succ n => exact fun m x h => Or.inl h)

def repeatAt (j : Fin (n+1)) : V _⦋n⦌ ⟶ (relative i (n+1)).toSSet :=
  (relative i (n+1)).lift (σ V j) (fun _ _ h => Or.inr ⟨j,j.isLt,h⟩)

theorem covered (m : Index) (x : (relative i (n+1)).toSSet.obj m) :
    (∃ y, (source i (n+1)).app m y = x) ∨ (∃ j y, (repeatAt i j).app m y = x) := by
  rcases x.property with ⟨y,e⟩ | ⟨j,_,y,e⟩
  · exact Or.inl ⟨y,Subtype.ext e⟩
  · exact Or.inr ⟨j,y,Subtype.ext e⟩

theorem on_overlap {m : Index} {j k : Fin (n+1)} (lt : k < j)
    {x y : (V _⦋n⦌).obj m}
    (h : (σ V k).app m x = (σ V j).app m y) :
    ∃ (l : ℕ) (u v : ⦋n⦌ ⟶ ⦋l⦌) (z : (V _⦋l⦌).obj m),
      l < n ∧ SimplexCategory.σ k ≫ u = SimplexCategory.σ j ≫ v ∧
        (V.map u.op).app m z = x ∧ (V.map v.op).app m z = y := by
  cases n with
  | zero => omega
  | succ n =>
    obtain ⟨b,rfl⟩ := Fin.eq_succ_of_ne_zero lt.ne_zero
    let a : Fin (n+1) := ⟨k.val, by omega⟩
    have hab : a ≤ b := Nat.le_of_lt_succ lt
    let z := (δ V b.succ).app m x
    have ey : (σ V a).app m z = y := by
      have l := ConcreteCategory.congr_hom (NatTrans.congr_app
        (δ_comp_σ_of_gt V (j := a) (i := b.succ) lt) m) x
      exact l.symm.trans ((congrArg ((δ V b.succ.succ).app m) h).trans
        (ConcreteCategory.congr_hom (NatTrans.congr_app (δ_comp_σ_succ V (i := b.succ)) m) y))
    refine ⟨n,SimplexCategory.σ b,SimplexCategory.σ a,z,Nat.lt_succ_self _,
      SimplexCategory.σ_comp_σ hab,?_,ey⟩
    have hm : Mono (σ V k) := mono_of_mono_fac (δ_comp_σ_succ V (i := k))
    apply injective_of_mono ((σ V k).app m)
    have l := ConcreteCategory.congr_hom (NatTrans.congr_app (σ_comp_σ V hab) m) z
    exact l.trans ((congrArg ((σ V b.succ).app m) ey).trans h.symm)

end

/-- Maps out of the sources of the elementary degeneracies agree on
their intersections if they agree whenever two composites coincide. -/
def Compatible {n : ℕ} (a : Fin (n+1) → (V _⦋n⦌ ⊗ X ⟶ Y)) : Prop :=
  ∀ (k j : Fin (n+1)) (l : ℕ) (_ : l < n) (u v : ⦋n⦌ ⟶ ⦋l⦌),
    SimplexCategory.σ k ≫ u = SimplexCategory.σ j ≫ v →
      V.map u.op ▷ X ≫ a k = V.map v.op ▷ X ≫ a j

theorem repeat_agree {n : ℕ} {a : Fin (n+1) → (V _⦋n⦌ ⊗ X ⟶ Y)}
    (ha : Compatible a) {m : Index} {k j : Fin (n+1)}
    {x y : (V _⦋n⦌).obj m}
    (h : (σ V k).app m x = (σ V j).app m y) (z : X.obj m) :
    (a k).app m (x,z) = (a j).app m (y,z) := by
  rcases lt_trichotomy k j with l|rfl|r
  · obtain ⟨l,u,v,w,hl,e,rfl,rfl⟩ := on_overlap l h
    exact ConcreteCategory.congr_hom (NatTrans.congr_app (ha k j l hl u v e) m) (show (V _⦋l⦌ ⊗ X).obj m from (w,z))
  · have hm : Mono (σ V k) := mono_of_mono_fac (δ_comp_σ_succ V (i := k))
    rw [injective_of_mono ((σ V k).app m) h]
  · obtain ⟨l,u,v,w,hl,e,rfl,rfl⟩ := on_overlap r h.symm
    exact ConcreteCategory.congr_hom (NatTrans.congr_app (ha k j l hl v u e.symm) m) (show (V _⦋l⦌ ⊗ X).obj m from (w,z))

theorem source_agree (i : W ⟶ V) [Mono i] {n : ℕ}
    (a : W _⦋n+1⦌ ⊗ X ⟶ Y) {k : Fin (n+1)} (b : V _⦋n⦌ ⊗ X ⟶ Y)
    (h : σ W k ▷ X ≫ a = i.app (op ⦋n⦌) ▷ X ≫ b)
    {m : Index} {x : (W _⦋n+1⦌).obj m} {y : (V _⦋n⦌).obj m}
    (e : (i.app (op ⦋n+1⦌)).app m x = (σ V k).app m y) (z : X.obj m) :
    a.app m (x,z) = b.app m (y,z) := by
  let w := (δ W k.succ).app m x
  have ew : (i.app (op ⦋n⦌)).app m w = y :=
    (across i (SimplexCategory.δ k.succ).op m x).trans
      ((congrArg ((δ V k.succ).app m) e).trans
        (ConcreteCategory.congr_hom (NatTrans.congr_app (δ_comp_σ_succ V (i := k)) m) y))
  have ee : (σ W k).app m w = x := by
    apply injective_of_mono ((i.app (op ⦋n+1⦌)).app m)
    exact (across i (SimplexCategory.σ k).op m w).trans
      ((congrArg ((σ V k).app m) ew).trans e.symm)
  exact (congrArg (fun t => a.app m (t,z)) ee).symm.trans
    ((ConcreteCategory.congr_hom (NatTrans.congr_app h m) (show (W _⦋n⦌ ⊗ X).obj m from (w,z))).trans
      (congrArg (fun t => b.app m (t,z)) ew))

section
variable (i : W ⟶ V) [Mono i] {n : ℕ}
  (a : W _⦋n+1⦌ ⊗ X ⟶ Y)
  (b : Fin (n+1) → (V _⦋n⦌ ⊗ X ⟶ Y))
  (hb : Compatible b)
  (hab : ∀ j, σ W j ▷ X ≫ a = i.app (op ⦋n⦌) ▷ X ≫ b j)

def Assigned (m : Index) (x : (relative i (n+1)).toSSet.obj m) (t : X.obj m) (z : Y.obj m) : Prop :=
  (∀ w, (i.app (op ⦋n+1⦌)).app m w = x.val → z = a.app m (w,t)) ∧
  ∀ j v, (σ V j).app m v = x.val → z = (b j).app m (v,t)

include hb hab in
theorem exists_value (m : Index) (x : (relative i (n+1)).toSSet.obj m) (t : X.obj m) :
    ∃ z, Assigned i a b m x t z := by
  rcases covered i m x with ⟨w,rfl⟩|⟨j,v,rfl⟩
  · refine ⟨a.app m (w,t),?_,?_⟩
    · intro w' e
      rw [injective_of_mono ((i.app (op ⦋n+1⦌)).app m) e]
    · exact fun j y e => source_agree i a _ (hab j) e.symm t
  · refine ⟨(b j).app m (v,t),?_,?_⟩
    · exact fun w e => (source_agree i a _ (hab j) e t).symm
    · exact fun k y e => repeat_agree hb e.symm t

include hb hab in
theorem glue :
    ∃ g : (relative i (n+1)).toSSet ⊗ X ⟶ Y, source i (n+1) ▷ X ≫ g = a ∧
      ∀ j, repeatAt i j ▷ X ≫ g = b j := by
  choose v hv using exists_value i a b hb hab
  let g : (relative i (n+1)).toSSet ⊗ X ⟶ Y := {
    app m := TypeCat.ofHom (fun t => v m t.1 t.2)
    naturality m k f := by
      ext t : 3
      obtain ⟨x,t⟩ := t
      change v k ((relative i (n+1)).toSSet.map f x) (X.map f t) = Y.map f (v m x t)
      rcases covered i m x with ⟨w,rfl⟩|⟨j,y,rfl⟩
      · rw [(hv _ _ _).1 w rfl, ← NatTrans.naturality_apply,
          (hv _ _ _).1 _ rfl]
        exact NatTrans.naturality_apply a f (show (W _⦋n+1⦌ ⊗ X).obj m from (w,t))
      · rw [(hv _ _ _).2 j y rfl, ← NatTrans.naturality_apply,
          (hv _ _ _).2 j _ rfl]
        exact NatTrans.naturality_apply (b j) f (show (V _⦋n⦌ ⊗ X).obj m from (y,t)) }
  refine ⟨g, ?_, ?_⟩
  · ext m t : 4
    exact (hv _ _ _).1 t.1 rfl
  · intro j
    ext m t : 4
    exact (hv _ _ _).2 j t.1 rfl
end

/-- Canonical components of the coend. -/
def put (D : Weight.{u}) (V : Space.{u}) (n : ℕ) :
    V _⦋n⦌ ⊗ D.obj ⦋n⦌ ⟶ Weight.total D V where
  app m := TypeCat.ofHom (fun t => Quot.mk _ ⟨op ⦋n⦌, t.1,t.2⟩)
  naturality _ _ _ := by ext x : 3; rfl

theorem slide (D : Weight.{u}) (V : Space.{u}) {a b : ℕ}
    (j : ⦋a⦌ ⟶ ⦋b⦌) (m : Index) (x : (V _⦋b⦌).obj m) (y : (D.obj ⦋a⦌).obj m) :
    (put D V a).app m ((V.map j.op).app m x,y) =
      (put D V b).app m (x,(D.map j).app m y) :=
  Quot.sound (Weight.Slide.along j.op x y)

variable {D : Weight.{u}} {i : W ⟶ V} {p : X ⟶ Y} {a : Weight.total D W ⟶ X}
  {b : Weight.total D V ⟶ Y}

/-- A lift through all dimensions strictly below n. -/
structure Partial (i : W ⟶ V) (p : X ⟶ Y) {D : Weight.{u}} (a : Weight.total D W ⟶ X)
    (b : Weight.total D V ⟶ Y) (n : ℕ) where
  atDim : ∀ l, l < n → (V _⦋l⦌ ⊗ D.obj ⦋l⦌ ⟶ X)
  src : ∀ l hl, i.app (op ⦋l⦌) ▷ D.obj ⦋l⦌ ≫ atDim l hl = put D W l ≫ a
  tgt : ∀ l hl, atDim l hl ≫ p = put D V l ≫ b
  compat : ∀ {l k} (j : ⦋l⦌ ⟶ ⦋k⦌) (hl : l < n) (hk : k < n)
    (m : Index) (x : (V _⦋k⦌).obj m) (y : (D.obj ⦋l⦌).obj m),
    (atDim l hl).app m ((V.map j.op).app m x,y) =
      (atDim k hk).app m (x,(D.map j).app m y)

namespace Partial
variable {n : ℕ} (H : Partial i p a b n)

def faces : V _⦋n⦌ ⊗ Latching.object D ⦋n⦌ ⟶ X where
  app m := TypeCat.ofHom (fun t => Quot.lift
    (fun r : Latching.Face D ⦋n⦌ m =>
      (H.atDim r.a.len r.small).app m ((V.map r.j.op).app m t.1,r.x))
    (by
      rintro _ _ ⟨f,g,_,_,hl,hk,y⟩
      dsimp
      rw [V.map_comp]
      exact H.compat f hl hk m ((V.map g.op).app m t.1) y) t.2)
  naturality m k u := by
    ext z : 3
    obtain ⟨x,y⟩ := z
    induction y using Quot.inductionOn with
    | _ r =>
      change (H.atDim r.a.len r.small).app k ((V.map r.j.op).app k ((V _⦋n⦌).map u x),
        (D.obj r.a).map u r.x) = X.map u ((H.atDim r.a.len r.small).app m
          ((V.map r.j.op).app m x,r.x))
      rw [NatTrans.naturality_apply]
      exact NatTrans.naturality_apply (H.atDim r.a.len r.small) u
        (show (V.obj (op r.a) ⊗ D.obj r.a).obj m from ((V.map r.j.op).app m x,r.x))
end Partial

namespace Partial
variable {n : ℕ} (H : Partial i p a b (n+1))

def degen (j : Fin (n+1)) : V _⦋n⦌ ⊗ D.obj ⦋n+1⦌ ⟶ X :=
  V _⦋n⦌ ◁ D.map (SimplexCategory.σ j) ≫ H.atDim n (Nat.lt_succ_self _)

theorem degens_agree : Compatible H.degen := by
  intro j k l hl u v h
  ext m t : 4
  let w := t.1
  let z := t.2
  have E := H.compat u (Nat.lt_succ_self n) (Nat.lt_succ_of_lt hl) m w ((D.map (SimplexCategory.σ j)).app m z)
  have F := H.compat v (Nat.lt_succ_self n) (Nat.lt_succ_of_lt hl) m w ((D.map (SimplexCategory.σ k)).app m z)
  refine E.trans (Eq.trans ?_ F.symm)
  have G := ConcreteCategory.congr_hom (NatTrans.congr_app
    (show D.map (SimplexCategory.σ j) ≫ D.map u = D.map (SimplexCategory.σ k) ≫ D.map v by
      rw [← D.map_comp, h, D.map_comp]) m) z
  exact congrArg (fun y => (H.atDim l (Nat.lt_succ_of_lt hl)).app m (w,y)) G

theorem degen_source (j : Fin (n+1)) :
    σ W j ▷ D.obj ⦋n+1⦌ ≫ put D W (n+1) ≫ a = i.app (op ⦋n⦌) ▷ D.obj ⦋n+1⦌ ≫ H.degen j := by
  ext m t : 4
  let z := (D.map (SimplexCategory.σ j)).app m t.2
  have G := ConcreteCategory.congr_hom (NatTrans.congr_app (H.src n (Nat.lt_succ_self n)) m)
    (show (W _⦋n⦌ ⊗ D.obj ⦋n⦌).obj m from (t.1,z))
  exact (congrArg (a.app m) (slide D W (SimplexCategory.σ j) m t.1 t.2)).trans G.symm
end Partial

namespace Partial
variable {n : ℕ} (H : Partial i p a b n)

/-- Compatibility of all source and degeneracy constraints in the next degree. -/
theorem degeneracies [Mono i] :
    ∃ g : (relative i n).toSSet ⊗ D.obj ⦋n⦌ ⟶ X, source i n ▷ D.obj ⦋n⦌ ≫ g = put D W n ≫ a ∧
      ∀ l (e : l+1 = n) (j : Fin (l+1)) (m : Index) (x : (V _⦋l⦌).obj m) (y : (D.obj ⦋n⦌).obj m),
        g.app m (e ▸ (repeatAt i j).app m x,y) =
          (H.atDim l (by omega)).app m (x,(D.map
            (show ⦋n⦌ ⟶ ⦋l⦌ from e ▸ SimplexCategory.σ j)).app m y) := by
  cases n with
  | zero =>
    let f := Subcomplex.toRange (i.app (op ⦋0⦌))
    refine ⟨inv f ▷ D.obj ⦋0⦌ ≫ put D W 0 ≫ a, ?_, ?_⟩
    · change f ▷ _ ≫ inv f ▷ _ ≫ _ = _
      rw [← comp_whiskerRight_assoc,IsIso.hom_inv_id,id_whiskerRight,Category.id_comp]
    · intro l e; omega
  | succ n =>
    obtain ⟨g,f,h⟩ := glue i _ _ H.degens_agree H.degen_source
    refine ⟨g,f,?_⟩
    intro l e j m x y
    cases Nat.succ.inj e
    exact ConcreteCategory.congr_hom (NatTrans.congr_app (h j) m)
      (show (V _⦋n⦌ ⊗ D.obj ⦋n+1⦌).obj m from (x,y))
end Partial

/-- The part of the tensor product determined at the beginning of degree n. -/
def corner (D : Weight.{u}) (i : W ⟶ V) (n : ℕ) :=
  Functor.PushoutObjObj.ofHasPushout (curriedTensor SSet) (relative i n).ι
    (Latching.arrow D ⦋n⦌)

namespace Partial
variable {n : ℕ} (H : Partial i p a b n)

/-- At the intersection the two prescribed values agree, including when
a face is followed by a codegeneracy. -/
theorem match_faces (g : (relative i n).toSSet ⊗ D.obj ⦋n⦌ ⟶ X)
    (gs : source i n ▷ D.obj ⦋n⦌ ≫ g = put D W n ≫ a)
    (gd : ∀ l (e : l+1 = n) (j : Fin (l+1)) (m : Index) (x : (V _⦋l⦌).obj m) (y : (D.obj ⦋n⦌).obj m),
        g.app m (e ▸ (repeatAt i j).app m x,y) =
          (H.atDim l (by omega)).app m (x,(D.map
            (show ⦋n⦌ ⟶ ⦋l⦌ from e ▸ SimplexCategory.σ j)).app m y)) :
    (relative i n).ι ▷ Latching.object D ⦋n⦌ ≫ H.faces =
      (relative i n).toSSet ◁ Latching.arrow D ⦋n⦌ ≫ g := by
  ext m t : 4
  obtain ⟨x,y⟩ := t
  induction y using Quot.inductionOn with
  | _ r =>
    change (H.atDim r.a.len r.small).app m ((V.map r.j.op).app m x.val,r.x)
      = g.app m (x,(D.map r.j).app m r.x)
    cases n with
    | zero => exact False.elim (Nat.not_lt_zero _ r.small)
    | succ n =>
      rcases covered i m x with ⟨w,rfl⟩|⟨j,v,rfl⟩
      · change (H.atDim r.a.len r.small).app m
          ((V.map r.j.op).app m ((i.app _).app m w),r.x) = _
        rw [← across i]
        have e := ConcreteCategory.congr_hom (NatTrans.congr_app (H.src _ r.small) m)
          (show (W.obj (op r.a) ⊗ D.obj r.a).obj m from ((W.map r.j.op).app m w,r.x))
        have f := ConcreteCategory.congr_hom (NatTrans.congr_app gs m)
          (show (W _⦋n+1⦌ ⊗ D.obj ⦋n+1⦌).obj m from (w,(D.map r.j).app m r.x))
        exact e.trans ((congrArg (a.app m) (slide D W r.j m w r.x)).trans f.symm)
      · have e := H.compat (r.j ≫ SimplexCategory.σ j) r.small (Nat.lt_succ_self n) m v r.x
        rw [op_comp, V.map_comp, D.map_comp] at e
        exact e.trans (gd n rfl j m v ((D.map r.j).app m r.x)).symm

theorem faces_target :
    H.faces ≫ p = V _⦋n⦌ ◁ Latching.arrow D ⦋n⦌ ≫ put D V n ≫ b := by
  ext m t : 4
  obtain ⟨x,y⟩ := t
  induction y using Quot.inductionOn with
  | _ r =>
    have e := ConcreteCategory.congr_hom (NatTrans.congr_app (H.tgt _ r.small) m)
      (show (V.obj (op r.a) ⊗ D.obj r.a).obj m from ((V.map r.j.op).app m x,r.x))
    exact e.trans (congrArg (b.app m) (slide D V r.j m x r.x))

include H in
theorem degens_target (s : CommSq a ((Weight.realization D).map i) p b)
    (g : (relative i n).toSSet ⊗ D.obj ⦋n⦌ ⟶ X)
    (gs : source i n ▷ D.obj ⦋n⦌ ≫ g = put D W n ≫ a)
    (gd : ∀ l (e : l+1 = n) (j : Fin (l+1)) (m : Index) (x : (V _⦋l⦌).obj m) (y : (D.obj ⦋n⦌).obj m),
        g.app m (e ▸ (repeatAt i j).app m x,y) =
          (H.atDim l (by omega)).app m (x,(D.map
            (show ⦋n⦌ ⟶ ⦋l⦌ from e ▸ SimplexCategory.σ j)).app m y)) :
    g ≫ p = (relative i n).ι ▷ D.obj ⦋n⦌ ≫ put D V n ≫ b := by
  ext m t : 4
  obtain ⟨x,y⟩ := t
  have src (w : (W _⦋n⦌).obj m) : p.app m (g.app m ((source i n).app m w,y)) =
      b.app m ((put D V n).app m ((i.app _).app m w,y)) := by
    have e := ConcreteCategory.congr_hom (NatTrans.congr_app gs m)
      (show (W _⦋n⦌ ⊗ D.obj ⦋n⦌).obj m from (w,y))
    exact (congrArg (p.app m) e).trans
      (ConcreteCategory.congr_hom (NatTrans.congr_app s.w m) ((put D W n).app m (w,y)))
  cases n with
  | zero =>
    obtain ⟨_,⟨w,rfl⟩⟩ := x
    exact src w
  | succ n =>
    rcases covered i m x with ⟨w,rfl⟩|⟨j,v,rfl⟩
    · exact src w
    · have h := ConcreteCategory.congr_hom (NatTrans.congr_app (H.tgt n (Nat.lt_succ_self _)) m)
        (show (V _⦋n⦌ ⊗ D.obj ⦋n⦌).obj m from (v,(D.map (SimplexCategory.σ j)).app m y))
      exact (congrArg (p.app m) (gd n rfl j m v y)).trans
        (h.trans (congrArg (b.app m) (slide D V (SimplexCategory.σ j) m v y)).symm)
end Partial


namespace Partial
variable {n : ℕ} (H : Partial i p a b n)

/-- Solve the lifting problem in a single dimension, enforcing all constraints
from proper faces and elementary degeneracies. -/
theorem next [Mono i] (s : CommSq a ((Weight.realization D).map i) p b)
    (hp : HasLiftingProperty (corner D i n).ι p) :
    ∃ f : V _⦋n⦌ ⊗ D.obj ⦋n⦌ ⟶ X,
      i.app (op ⦋n⦌) ▷ D.obj ⦋n⦌ ≫ f = put D W n ≫ a ∧
      f ≫ p = put D V n ≫ b ∧
      (∀ l (j : ⦋l⦌ ⟶ ⦋n⦌) (hl : l < n) (_ : StrictMono j.toOrderHom)
        (m : Index) (x : (V _⦋n⦌).obj m) (y : (D.obj ⦋l⦌).obj m),
        (H.atDim l hl).app m ((V.map j.op).app m x,y) = f.app m (x,(D.map j).app m y)) ∧
      (∀ l (e : l+1 = n) (j : Fin (l+1)) (m : Index) (x : (V _⦋l⦌).obj m) (y : (D.obj ⦋n⦌).obj m),
        let r := (show ⦋n⦌ ⟶ ⦋l⦌ from e ▸ SimplexCategory.σ j)
        f.app m ((V.map r.op).app m x,y) =
          (H.atDim l (by omega)).app m (x,(D.map r).app m y)) := by
  obtain ⟨g,gs,gd⟩ := H.degeneracies
  let c := corner D i n
  let d := c.isPushout.desc H.faces g (H.match_faces g gs gd)
  have sq : CommSq d c.ι p (put D V n ≫ b) := by
    constructor
    apply c.isPushout.hom_ext
    · unfold d
      rw [← Category.assoc, ← Category.assoc c.inl c.ι, c.inl_ι, c.isPushout.inl_desc]
      exact H.faces_target
    · unfold d
      rw [← Category.assoc, ← Category.assoc c.inr c.ι, c.inr_ι, c.isPushout.inr_desc]
      exact H.degens_target s g gs gd
  have F : V _⦋n⦌ ◁ Latching.arrow D ⦋n⦌ ≫ sq.lift = H.faces := by
    change ((curriedTensor SSet).obj (V _⦋n⦌)).map _ ≫ _ = _
    rw [← c.inl_ι,Category.assoc,sq.fac_left]
    exact c.isPushout.inl_desc _ _ _
  have G : (relative i n).ι ▷ D.obj ⦋n⦌ ≫ sq.lift = g := by
    change ((curriedTensor SSet).map (relative i n).ι).app _ ≫ _ = _
    rw [← c.inr_ι,Category.assoc,sq.fac_left]
    exact c.isPushout.inr_desc _ _ _
  refine ⟨sq.lift,?_,sq.fac_right,?_,?_⟩
  · exact (congrArg (fun t => source i n ▷ D.obj ⦋n⦌ ≫ t) G).trans gs
  · intro l j hl hj m x y
    exact (ConcreteCategory.congr_hom (NatTrans.congr_app F m)
      (show (V _⦋n⦌ ⊗ Latching.object D ⦋n⦌).obj m from
        (x,Quot.mk _ ⟨⦋l⦌,j,hj,hl,y⟩))).symm
  · intro l e j m x y
    subst n
    exact (ConcreteCategory.congr_hom (NatTrans.congr_app G m)
      (show ((relative i (l+1)).toSSet ⊗ D.obj ⦋l+1⦌).obj m from
        ((repeatAt i j).app m x,y))).trans (gd l rfl j m x y)
end Partial

namespace Partial
variable {n : ℕ}

/-- Proper faces and elementary degeneracies generate all relations on a
truncated simplex diagram. -/
theorem all_maps (F : ∀ l, l < n → (V _⦋l⦌ ⊗ D.obj ⦋l⦌ ⟶ X))
    (hf : ∀ l k (j : ⦋l⦌ ⟶ ⦋k⦌) (hl : l < n) (hk : k < n),
      l < k → StrictMono j.toOrderHom → ∀ (m : Index) (x : (V _⦋k⦌).obj m) (y : (D.obj ⦋l⦌).obj m),
        (F l hl).app m ((V.map j.op).app m x,y) = (F k hk).app m (x,(D.map j).app m y))
    (hg : ∀ l (hl : l+1 < n) (j : Fin (l+1)) (m : Index) (x : (V _⦋l⦌).obj m)
        (y : (D.obj ⦋l+1⦌).obj m),
        (F (l+1) hl).app m ((V.map (SimplexCategory.σ j).op).app m x,y) =
          (F l (by omega)).app m (x,(D.map (SimplexCategory.σ j)).app m y))
    {l k} (j : ⦋l⦌ ⟶ ⦋k⦌) (hl : l < n) (hk : k < n)
    (m : Index) (x : (V _⦋k⦌).obj m) (y : (D.obj ⦋l⦌).obj m) :
    (F l hl).app m ((V.map j.op).app m x,y) = (F k hk).app m (x,(D.map j).app m y) := by
  induction l using Nat.strong_induction_on with
  | h l ih =>
    by_cases h : Function.Injective j.toOrderHom
    · have : Mono j := SimplexCategory.mono_iff_injective.mpr h
      rcases (SimplexCategory.le_of_mono j).eq_or_lt with rfl|e
      · rw [SimplexCategory.eq_id_of_mono j,op_id,V.map_id,D.map_id]
        rfl
      · exact hf _ _ j hl hk e (j.toOrderHom.monotone.strictMono_of_injective h) m x y
    · cases l with
      | zero => exact False.elim (h (fun x y _ => @Subsingleton.elim (Fin 1) _ x y))
      | succ l =>
        obtain ⟨r,j,rfl⟩ := SimplexCategory.eq_σ_comp_of_not_injective j h
        rw [op_comp, V.map_comp, D.map_comp]
        exact (hg l hl r m ((V.map j.op).app m x) y).trans
          (ih l (Nat.lt_succ_self _) j (by omega) ((D.map (SimplexCategory.σ r)).app m y))

variable (H : Partial i p a b n) (f : V _⦋n⦌ ⊗ D.obj ⦋n⦌ ⟶ X)

def append (l : ℕ) (hl : l < n+1) : V _⦋l⦌ ⊗ D.obj ⦋l⦌ ⟶ X :=
  if h : l < n then H.atDim l h else by
    have e : l = n := by omega
    subst l
    exact f

theorem append_old (l : ℕ) (hl : l < n) :
    H.append f l (Nat.lt_succ_of_lt hl) = H.atDim l hl := dite_eq_left hl

theorem append_new : H.append f n (Nat.lt_succ_self _) = f := by simp [append]

theorem extend [Mono i] (s : CommSq a ((Weight.realization D).map i) p b)
    (hp : HasLiftingProperty (corner D i n).ι p) :
    ∃ K : Partial i p a b (n+1), ∀ l (hl : l < n), K.atDim l (Nat.lt_succ_of_lt hl) = H.atDim l hl := by
  obtain ⟨g,gs,gt,gf,gd⟩ := H.next s hp
  refine ⟨⟨H.append g, ?_, ?_, ?_⟩, H.append_old g⟩
  · intro l hl
    rcases (Nat.le_of_lt_succ hl).eq_or_lt with rfl|h
    · rw [append_new]; exact gs
    · rw [append_old H g l h]; exact H.src _ _
  · intro l hl
    rcases (Nat.le_of_lt_succ hl).eq_or_lt with rfl|h
    · rw [append_new]; exact gt
    · rw [append_old H g l h]; exact H.tgt _ _
  · apply all_maps
    · intro l k j hl hk h hj m x y
      have e : l < n := by omega
      rw [append_old H g l e]
      rcases (Nat.le_of_lt_succ hk).eq_or_lt with rfl|u
      · rw [append_new]; exact gf _ j e hj m x y
      · rw [append_old H g k u]; exact H.compat j e u m x y
    · intro l hl j m x y
      have e : l < n := by omega
      rw [append_old H g l e]
      rcases (Nat.le_of_lt_succ hl).eq_or_lt with rfl|u
      · rw [append_new]; exact gd l rfl j m x y
      · rw [append_old H g (l+1) u]; exact H.compat _ u e m x y
end Partial

namespace Partial
variable [Mono i] (s : CommSq a ((Weight.realization D).map i) p b)
  (hp : ∀ n, HasLiftingProperty (corner D i n).ι p)

def tower : ∀ n, Partial i p a b n
  | 0 => ⟨fun _ h => False.elim (Nat.not_lt_zero _ h),
      fun _ h => False.elim (Nat.not_lt_zero _ h),
      fun _ h => False.elim (Nat.not_lt_zero _ h),
      fun _ h => False.elim (Nat.not_lt_zero _ h)⟩
  | n+1 => ((tower n).extend s (hp n)).choose

theorem stable {l n : ℕ} (h : l < n) :
    (tower s hp n).atDim l h = (tower s hp (l+1)).atDim l (Nat.lt_succ_self _) := by
  induction n with
  | zero => omega
  | succ n ih =>
    rcases (Nat.le_of_lt_succ h).eq_or_lt with rfl|e
    · rfl
    · exact (((tower s hp n).extend s (hp n)).choose_spec l e).trans (ih e)

/-- Assemble the degreewise lifts using the coend relations. -/
def descent : Weight.total D V ⟶ X where
  app m := TypeCat.ofHom (Quot.lift
    (fun r : Weight.Rep D V m =>
      ((tower s hp (r.n.unop.len+1)).atDim r.n.unop.len (Nat.lt_succ_self _)).app m (r.x,r.v))
    (by
      rintro _ _ ⟨j,x,y⟩
      rename_i a' b'
      have h := (tower s hp (a'.unop.len+b'.unop.len+1)).compat j.unop
        (Nat.lt_succ_of_le (Nat.le_add_left _ _)) (Nat.lt_succ_of_le (Nat.le_add_right _ _)) m x y
      rw [stable (l := b'.unop.len),stable (l := a'.unop.len)] at h
      exact h))
  naturality m k u := by
    ext z : 3
    induction z using Quot.inductionOn with
    | _ r =>
      exact NatTrans.naturality_apply
        ((tower s hp (r.n.unop.len+1)).atDim r.n.unop.len (Nat.lt_succ_self _)) u
          (show (V.obj r.n ⊗ D.obj r.n.unop).obj m from (r.x,r.v))
end Partial

/-- A lift against every relative latching pushout-product gives a lift against
the full weighted realization. -/
theorem pairing [Mono i] (hp : ∀ n, HasLiftingProperty (corner D i n).ι p) :
    HasLiftingProperty ((Weight.realization D).map i) p := by
  constructor
  intro a b s
  refine ⟨⟨Partial.descent s hp,?_,?_⟩⟩
  · ext m z : 4
    induction z using Quot.inductionOn with
    | _ r =>
      exact ConcreteCategory.congr_hom (NatTrans.congr_app
        ((Partial.tower s hp (r.n.unop.len+1)).src r.n.unop.len (Nat.lt_succ_self _)) m)
          (show (W.obj r.n ⊗ D.obj r.n.unop).obj m from (r.x,r.v))
  · ext m z : 4
    induction z using Quot.inductionOn with
    | _ r =>
      exact ConcreteCategory.congr_hom (NatTrans.congr_app
        ((Partial.tower s hp (r.n.unop.len+1)).tgt r.n.unop.len (Nat.lt_succ_self _)) m)
          (show (V.obj r.n ⊗ D.obj r.n.unop).obj m from (r.x,r.v))

/-- The Reedy pairing rule follows from the pushout-product property for
a trivial monomorphism and an arbitrary monomorphism. -/
theorem reedyOfPushoutProduct [ModelCategory SSet.{u}]
    (cof : ∀ {A B : SSet.{u}} (j : A ⟶ B), Cofibration j ↔ Mono j)
    (product : ∀ {A B C E : SSet.{u}} (f : A ⟶ B) (g : C ⟶ E),
      Mono f → WeakEquivalence f → Mono g →
        (trivialCofibrations SSet)
          (Functor.PushoutObjObj.ofHasPushout (curriedTensor SSet) f g).ι) :
    ReedyPairing.{u} := by
  intro D hD W V i mi hi
  suffices h : (trivialCofibrations SSet) ((Weight.realization D).map i) from
    ((mem_trivialCofibrations_iff _).mp h).2
  rw [← fibrations_llp]
  intro X Y p hp
  apply pairing
  intro n
  have hc : (trivialCofibrations SSet) (corner D i n).ι :=
    product _ _ inferInstance (relative_weak cof i hi n) (Latching.mono _ _ hD)
  rw [← fibrations_llp] at hc
  exact hc p hp

end Flang.Frames.Reedy
end
end

#print axioms Flang.Frames.Reedy.intersection
#print axioms Flang.Frames.Reedy.relative_weak
#print axioms Flang.Frames.Reedy.glue
#print axioms Flang.Frames.Reedy.Partial.extend
#print axioms Flang.Frames.Reedy.pairing
#print axioms Flang.Frames.Reedy.reedyOfPushoutProduct
