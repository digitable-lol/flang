module

public import StandardModels

/-!
# From spines to inner horns

The combinatorial argument follows Joyal and Tierney, Lemma 3.5 and
Proposition 3.4, https://arxiv.org/abs/math/0607820. Right cancellation
below is proved directly for Kan fibrations using a relative homotopy.
-/

@[expose] public section
open CategoryTheory CategoryTheory.Limits MonoidalCategory SSet Opposite
open CategoryTheory.MorphismProperty HomotopicalAlgebra
open scoped Simplicial MonoidalCategory
noncomputable section
universe u

namespace Flang.Frames.Recognition.Rezk

def Chains (W : Space.{u}) : Prop :=
  ∀ n : ℕ, Local W (Spine.chain n).ι

namespace SpineCriterion

variable {W : Space.{u}} {A B C X Y Z : SSet.{u}} {n : ℕ}


open Subcomplex.unionProd

namespace Interval

abbrev I := (Δ[1] : SSet.{u})
abbrev ends := SSet.boundary.{u} 1

def atEnd (B : SSet.{u}) (k : Fin 2) : B ⟶ B ⊗ I where
  app _ := TypeCat.ofHom (fun t => (t,stdSimplex.objMk (OrderHom.const _ k)))
  naturality _ _ _ := rfl

def select (B : SSet.{u}) (k : Fin 2) : B ⟶ B ⊗ ends.toSSet where
  app _ := TypeCat.ofHom (fun t => (t,⟨stdSimplex.objMk (OrderHom.const _ k), by
    obtain ⟨j,hj⟩ := exists_ne k
    exact fun h => hj (h j |>.choose_spec.symm)⟩))
  naturality _ _ _ := rfl

lemma const_boundary {m : Index} (x : ends.toSSet.obj m) (i j) :
    stdSimplex.asOrderHom x.val i = stdSimplex.asOrderHom x.val j := by
  by_contra he
  apply x.property
  intro k
  by_cases h : stdSimplex.asOrderHom x.val i = k
  · exact ⟨i,h⟩
  exact ⟨j,by omega⟩

def onEnds (b c : B ⟶ Y) : B ⊗ ends.toSSet ⟶ Y where
  app m := TypeCat.ofHom (fun t =>
    if stdSimplex.asOrderHom t.2.val 0 = 0 then b.app m t.1 else c.app m t.1)
  naturality m n f := by
    ext x : 3
    change (if stdSimplex.asOrderHom x.2.val (f.unop.toOrderHom 0) = 0 then _
      else _) = Y.map f (if stdSimplex.asOrderHom x.2.val 0 = 0 then _ else _)
    rw [const_boundary x.2 _ 0]
    split <;> exact NatTrans.naturality_apply _ _ _

def proj (B : SSet.{u}) : B ⊗ I ⟶ B where
  app _ := TypeCat.ofHom (fun x => x.1)
  naturality _ _ _ := rfl

/-- Two lifts over the same base that agree on a subcomplex have
a simplicial homotopy relative to the subcomplex. -/
lemma homotopy (S : B.Subcomplex) (p : Y ⟶ Z) (hp : (monomorphisms SSet).rlp p)
    (b c : B ⟶ Y) (e : S.ι ≫ b = S.ι ≫ c) (u : b ≫ p = c ≫ p) :
    ∃ k : B ⊗ I ⟶ Y, atEnd B 0 ≫ k = b ∧ atEnd B 1 ≫ k = c ∧
      S.ι ▷ I ≫ k = proj _ ≫ S.ι ≫ b := by
  let f := proj _ ≫ S.ι ≫ b
  have hh : S.ι ▷ ends.toSSet ≫ onEnds b c = S.toSSet ◁ ends.ι ≫ f := by
    ext m x : 4
    change (if stdSimplex.asOrderHom x.2.val 0 = 0 then _ else _) = _
    split
    · rfl
    · exact ConcreteCategory.congr_hom (NatTrans.congr_app e.symm m) x.1
  let d := Subcomplex.unionProd.isPushout S ends
  have := hp (S.unionProd ends).ι (show Mono _ by infer_instance)
  have sq : CommSq (d.desc (onEnds b c) f hh) (S.unionProd ends).ι p
      (proj B ≫ b ≫ p) := by
    constructor
    apply d.hom_ext
    · rw [← Category.assoc,IsPushout.inl_desc,← Category.assoc,ι₁_ι]
      ext m x : 4
      change p.app m (if stdSimplex.asOrderHom x.2.val 0 = 0 then _ else _) = _
      split
      · rfl
      · exact ConcreteCategory.congr_hom (NatTrans.congr_app u.symm m) x.1
    · rw [← Category.assoc,IsPushout.inr_desc,← Category.assoc,ι₂_ι]
      rfl
  have h : B ◁ ends.ι ≫ sq.lift = onEnds b c := by
    rw [← ι₁_ι S ends,Category.assoc,sq.fac_left,IsPushout.inl_desc]
  refine ⟨sq.lift,congrArg (select B 0 ≫ ·) h,congrArg (select B 1 ≫ ·) h,?_⟩
  rw [← ι₂_ι S ends,Category.assoc,sq.fac_left,IsPushout.inr_desc]

/-- Kan fibrations cancel on the right of trivial Kan fibrations. -/
theorem cancel (p : X ⟶ Y) (q : Y ⟶ Z) (hp : modelCategoryQuillen.J.rlp p)
    (hq : (monomorphisms SSet).rlp q) (hb : (monomorphisms SSet).rlp (p ≫ q)) :
    (monomorphisms SSet).rlp p := by
  rw [rlp_monomorphisms]
  rintro _ _ _ ⟨n⟩
  let S := SSet.boundary.{u} n
  let H := horn.{u} 1 0
  have := hb S.ι (show Mono _ by infer_instance)
  constructor
  intro f g w
  let sq : CommSq f S.ι (p ≫ q) (g ≫ q) :=
    ⟨by rw [← Category.assoc,w.w,Category.assoc]⟩
  obtain ⟨k,h₀,h₁,hk⟩ := homotopy S q hq (sq.lift ≫ p) g
    (by rw [← Category.assoc,sq.fac_left]; exact w.w) (by rw [Category.assoc,sq.fac_right])
  let a := Δ[n] ◁ H.ι ≫ proj _ ≫ sq.lift
  let b := proj _ ≫ f
  have e : S.ι ▷ H.toSSet ≫ a = S.toSSet ◁ H.ι ≫ b := by
    ext m x : 4
    exact ConcreteCategory.congr_hom (NatTrans.congr_app sq.fac_left m) x.1
  let d := Subcomplex.unionProd.isPushout S H
  have := anodyneExtensions_unionProd_ι S H (anodyneExtensions.horn_ι _) p hp
  have t : CommSq (d.desc a b e) (S.unionProd H).ι p k := by
    constructor
    apply d.hom_ext
    · rw [← Category.assoc,IsPushout.inl_desc,← Category.assoc,ι₁_ι]
      ext m x : 4
      have hz : x.2.val = stdSimplex.objMk (OrderHom.const _ 0) := by
        apply stdSimplex.ext
        intro i
        by_contra ht
        apply x.2.property
        rw [Set.eq_univ_iff_forall]
        intro j
        fin_cases j
        · exact Or.inr rfl
        · refine Or.inl ⟨i,?_⟩
          change stdSimplex.asOrderHom x.2.val i ≠ 0 at ht
          change stdSimplex.asOrderHom x.2.val i = (⟨1,by decide⟩ : Fin 2)
          exact (show ∀ z : Fin 2, z ≠ 0 → z = ⟨1,by decide⟩ from by decide) _ ht
      change ((sq.lift ≫ p).app m x.1) = k.app m (x.1,x.2.val)
      rw [hz]
      exact ConcreteCategory.congr_hom (NatTrans.congr_app h₀.symm m) x.1
    · rw [← Category.assoc,IsPushout.inr_desc,← Category.assoc,ι₂_ι,hk,
        ← Category.assoc S.ι,sq.fac_left]
      rfl
  have hr : S.ι ▷ I ≫ t.lift = b := by
    rw [← ι₂_ι S H,Category.assoc,t.fac_left,IsPushout.inr_desc]
  refine ⟨⟨atEnd _ 1 ≫ t.lift,congrArg (atEnd _ 1 ≫ ·) hr,?_⟩⟩
  rw [Category.assoc,t.fac_right,h₁]

end Interval

/-- Restrictions by vertical monomorphisms in the transposed space. -/
inductive Tests (W : Space.{u}) : MorphismProperty SSet.{u}
  | restriction {X Y : SSet.{u}} (j : X ⟶ Y) (mj : Mono j) :
      Tests W (pre (flip W) j)

lemma local_iff {i : A ⟶ B} : Local W i ↔ (Tests W).llp i := by
  constructor
  · rintro h _ _ _ ⟨j,mj⟩
    exact flip_lift (h j mj)
  · intro h X Y j mj
    exact flip_lift (h _ (.restriction j mj))

lemma cancel (h : ReedyFibrant W) (i : A ⟶ B) (j : B ⟶ C) [Mono j]
    (a : (Tests W).llp i) (b : (Tests W).llp (i ≫ j)) :
    (Tests W).llp j :=
  local_iff.mp (Interval.cancel (pre W j) (pre W i) (h _ inferInstance)
    (local_iff.mpr a) (local_iff.mpr b))

open Subcomplex

/-- Attaching a face preserves the lifting tests when they hold on the
part of that face already present. -/
lemma attach (U : X.Subcomplex) (f : Y ⟶ X) [Mono f]
    (h : (Tests W).llp (U.preimage f).ι) :
    (Tests W).llp (homOfLE (show U ≤ U ⊔ Subcomplex.range f from le_sup_left)) := by
  let V := Subcomplex.range f
  let D := U.preimage f
  let g := D.ι ≫ f
  let C := Subcomplex.range g
  have sq : Subcomplex.BicartSq C U V (U ⊔ V) := by
    refine ⟨rfl, ?_⟩
    ext m x
    constructor
    · rintro ⟨h, y, rfl⟩
      exact ⟨⟨y,h⟩,rfl⟩
    · rintro ⟨y,rfl⟩
      exact ⟨y.property,y.val,rfl⟩
  have b : (Tests W).llp (homOfLE sq.le₁₃) := by
    have e : Arrow.mk D.ι ≅ Arrow.mk (homOfLE sq.le₁₃) :=
      Arrow.isoMk (asIso (Subcomplex.toRange g)) (asIso (Subcomplex.toRange f)) rfl
    exact ((Tests W).llp.arrow_mk_iso_iff e).mp h
  exact of_isPushout sq.isPushout b

lemma attach_to (U V : X.Subcomplex) (f : Y ⟶ X) [Mono f]
    (eq : U ⊔ Subcomplex.range f = V)
    (h : (Tests W).llp (U.preimage f).ι) :
    (Tests W).llp (homOfLE (show U ≤ V by rw [← eq]; exact le_sup_left)) := by
  subst V
  exact attach _ _ h

lemma attach_local (v : ReedyFibrant W) (U V : X.Subcomplex)
    (hu : (Tests W).llp U.ι) (f : Y ⟶ X) [Mono f]
    (eq : U ⊔ Subcomplex.range f = V)
    (h : (Tests W).llp (U.preimage f).ι) : (Tests W).llp V.ι := by
  have he : U ≤ V := by rw [← eq]; exact le_sup_left
  apply cancel v (homOfLE he) V.ι (attach_to U V f eq h)
  rw [homOfLE_ι]
  exact hu

/-- Union of a specified finite family of codimension one faces. -/
def facets (T : Finset (Fin (n+1))) : (Δ[n] : SSet.{u}).Subcomplex where
  obj _ := {x | ∃ i ∈ T, ∀ j, stdSimplex.asOrderHom x j ≠ i}
  map f _ hx := by
    obtain ⟨i,hi,h⟩ := hx
    exact ⟨i,hi,fun j => h (f.unop.toOrderHom j)⟩

lemma mem_facets (T : Finset (Fin (n+1))) {m : Index} (x : Δ[n].obj m) :
    x ∈ (facets.{u} T).obj m ↔ ∃ i ∈ T, ∀ j, stdSimplex.asOrderHom x j ≠ i := Iff.rfl

lemma mem_range (i : Fin (n+2)) {m : Index} (x : Δ[n+1].obj m) :
    x ∈ (Subcomplex.range (stdSimplex.δ.{u} i)).obj m ↔
      ∀ j, stdSimplex.asOrderHom x j ≠ i := by
  rw [stdSimplex.range_δ]
  change x ∈ (stdSimplex.face {i}ᶜ).obj (op ⦋m.unop.len⦌) ↔ _
  rw [stdSimplex.mem_face_iff]
  simp only [Finset.mem_compl,Finset.mem_singleton]
  rfl

lemma add_facet (T : Finset (Fin (n+2))) (i : Fin (n+2)) :
    facets.{u} T ⊔ Subcomplex.range (stdSimplex.δ i) = facets (Insert.insert i T) := by
  ext m x
  change _ ∨ _ ↔ _
  rw [mem_facets,mem_range,mem_facets]
  simp only [Finset.mem_insert]
  constructor
  · rintro (⟨j,hj,h⟩|h)
    · exact ⟨j,Or.inr hj,h⟩
    · exact ⟨i,Or.inl rfl,h⟩
  · rintro ⟨j,rfl|h,hh⟩
    · exact Or.inr hh
    · exact Or.inl ⟨j,h,hh⟩

lemma hit_horn (k : Fin (n+1)) :
    facets.{u} (Finset.univ.erase k) = horn n k := by
  ext m x
  rw [mem_facets,mem_horn_iff,ne_eq,Set.eq_univ_iff_forall]
  simp only [not_forall,Finset.mem_erase,Finset.mem_univ,and_true,
    Set.mem_union,Set.mem_range,Set.mem_singleton_iff,not_or,not_exists]
  exact exists_congr fun _ => and_comm

/-- Attach the face opposite the last vertex to the spine. -/
abbrev first (n : ℕ) :=
  Spine.chain.{u} n ⊔ stdSimplex.face {Fin.last n}ᶜ

lemma first_last (n : ℕ) : Spine.chain.{u} (n+1) ⊔
    Subcomplex.range (stdSimplex.δ (Fin.last (n+1))) = first (n+1) := by
  rw [stdSimplex.range_δ]

lemma chain_last (n : ℕ) : (Spine.chain.{u} (n+1)).preimage
    (stdSimplex.δ (Fin.last (n+1))) = Spine.chain n := by
  ext m x
  change (∀ i j,
      ((Fin.last (n+1)).succAbove (stdSimplex.asOrderHom x i)).val ≤
      ((Fin.last (n+1)).succAbove (stdSimplex.asOrderHom x j)).val + 1) ↔ _
  rw [Fin.succAbove_last]
  rfl

lemma first_local (v : ReedyFibrant W) (s : Chains W) (n : ℕ) :
    (Tests W).llp (first n).ι := by
  cases n with
  | zero =>
    have e : first.{u} 0 = Spine.chain 0 := by
      apply le_antisymm _ le_sup_left
      intro m x _ i j
      exact Nat.le_trans (Nat.le_of_lt_succ (stdSimplex.asOrderHom x i).isLt) (Nat.zero_le _)
    rw [e]
    exact local_iff.mp (s _)
  | succ n =>
    apply attach_local v _ _ (local_iff.mp (s _)) _ (first_last n)
    rw [chain_last]
    exact local_iff.mp (s n)

lemma first_zero (n : ℕ) :
    (first.{u} (n+1)).preimage (stdSimplex.δ 0) = first n := by
  ext m x
  let f := stdSimplex.asOrderHom x
  change ((∀ i j, ((0 : Fin (n+2)).succAbove (f i)).val ≤
      ((0 : Fin (n+2)).succAbove (f j)).val + 1) ∨
      (stdSimplex.δ 0).app m x ∈ (stdSimplex.face {Fin.last (n+1)}ᶜ).obj m) ↔
    ((∀ i j,(f i).val ≤ (f j).val + 1) ∨ x ∈ (stdSimplex.face {Fin.last n}ᶜ).obj m)
  apply or_congr
  · simp only [Fin.zero_succAbove,Fin.val_succ,Nat.add_le_add_iff_right]
  · change ((stdSimplex.δ 0).app m x ∈ (stdSimplex.face {Fin.last (n+1)}ᶜ).obj (op ⦋m.unop.len⦌)) ↔
      x ∈ (stdSimplex.face {Fin.last n}ᶜ).obj (op ⦋m.unop.len⦌)
    rw [stdSimplex.mem_face_iff,stdSimplex.mem_face_iff]
    simp only [Finset.mem_compl,Finset.mem_singleton]
    apply forall_congr'
    intro i
    change (0 : Fin (n+2)).succAbove (f i) ≠ Fin.last (n+1) ↔ f i ≠ Fin.last n
    simp only [Fin.zero_succAbove,ne_eq,Fin.ext_iff,Fin.val_succ,Fin.val_last,Nat.add_right_cancel_iff]

lemma outer (hn : 1 < n+1) :
    first.{u} (n+1) ⊔ Subcomplex.range (stdSimplex.δ 0) =
      facets ({0,Fin.last (n+1)} : Finset (Fin (n+2))) := by
  rw [← first_last]
  ext m x
  change (_ ∨ _) ∨ _ ↔ _
  rw [mem_range,mem_range,mem_facets]
  simp only [Finset.mem_insert,Finset.mem_singleton]
  constructor
  · rintro ((h|h)|h)
    · by_cases hh : ∀ i, stdSimplex.asOrderHom x i ≠ 0
      · exact ⟨0,Or.inl rfl,hh⟩
      obtain ⟨i,hi⟩ := not_forall.mp hh
      have ei := not_not.mp hi
      refine ⟨Fin.last _,Or.inr rfl,fun j e => ?_⟩
      have hu : (stdSimplex.asOrderHom x j).val ≤ (stdSimplex.asOrderHom x i).val+1 := h j i
      rw [ei,e,Fin.val_zero,Fin.val_last] at hu
      omega
    · exact ⟨_,Or.inr rfl,h⟩
    · exact ⟨_,Or.inl rfl,h⟩
  · rintro ⟨i,rfl|rfl,h⟩
    · exact Or.inr h
    · exact Or.inl (Or.inr h)

lemma outer_local (v : ReedyFibrant W) (s : Chains W) (hn : 1 < n+1) :
    (Tests W).llp (facets ({0,Fin.last (n+1)} : Finset (Fin (n+2)))).ι := by
  apply attach_local v _ _ (first_local v s (n+1)) _ (outer hn)
  rw [first_zero]
  exact first_local v s _

def smaller (T : Finset (Fin (n+2))) (i : Fin (n+2)) :=
  Finset.univ.filter (fun j => i.succAbove j ∈ T)

lemma decrease (T : Finset (Fin (n+2))) (i : Fin (n+2)) (hi : i ∉ T) :
    (facets.{u} T).preimage (stdSimplex.δ i) = facets (smaller T i) := by
  ext m x
  change (stdSimplex.δ i).app m x ∈ (facets T).obj m ↔ _
  rw [mem_facets,mem_facets]
  simp only [smaller,Finset.mem_filter,Finset.mem_univ,true_and]
  constructor
  · rintro ⟨j,hj,b⟩
    obtain ⟨k,rfl⟩ := Fin.exists_succAbove_eq (show j ≠ i by rintro rfl; exact hi hj)
    exact ⟨k,hj,fun l e => b l (congrArg i.succAbove e)⟩
  · rintro ⟨j,hj,b⟩
    exact ⟨_,hj,fun l e => b l (Fin.succAbove_right_injective (p := i) e)⟩

/-- A union of faces containing both outer faces and missing at least
one inner face satisfies all the lifting tests. The outer induction drops
one dimension when passing to an intersection. The inner induction
removes an already attached face. -/
lemma family (v : ReedyFibrant W) (s : Chains W) (n : ℕ)
    (T : Finset (Fin (n+1))) (left : 0 ∈ T) (right : Fin.last n ∈ T)
    (k : Fin (n+1)) (missing : k ∉ T) : (Tests W).llp (facets T).ι := by
  induction n with
  | zero =>
    exact (missing (by rw [show k = 0 from @Subsingleton.elim (Fin 1) _ _ _]; exact left)).elim
  | succ n ih =>
    induction T using Finset.strongInductionOn with
    | _ T ht =>
      have nz : k ≠ 0 := by rintro rfl; exact missing left
      have nl : k ≠ Fin.last _ := by rintro rfl; exact missing right
      have hn : 1 < n+1 := by
        simp only [ne_eq,Fin.ext_iff,Fin.val_zero,Fin.val_last] at nz nl
        omega
      by_cases e : T = {0, Fin.last (n+1)}
      · rw [e]
        exact outer_local v s hn
      obtain ⟨i,hi,h₀,hₙ⟩ : ∃ i ∈ T, i ≠ 0 ∧ i ≠ Fin.last _ := by
        by_contra hb
        apply e
        ext i
        simp only [Finset.mem_insert,Finset.mem_singleton]
        constructor
        · intro hi
          by_contra h
          exact hb ⟨i,hi,(not_or.mp h).1,(not_or.mp h).2⟩
        · rintro (rfl|rfl)
          · exact left
          · exact right
      let U := T.erase i
      have a : 0 ∈ U := Finset.mem_erase.mpr ⟨Ne.symm h₀,left⟩
      have b : Fin.last (n+1) ∈ U := Finset.mem_erase.mpr ⟨Ne.symm hₙ,right⟩
      have t := ht U (Finset.erase_ssubset hi) a b (fun h => missing (Finset.erase_subset _ _ h))
      apply attach_local v _ _ t (stdSimplex.δ i)
        (by rw [add_facet,show Insert.insert i U = T from Finset.insert_erase hi])
      rw [decrease _ _ (Finset.notMem_erase i T)]
      obtain ⟨k',rfl⟩ := Fin.exists_succAbove_eq (show k ≠ i by rintro rfl; exact missing hi)
      apply ih _ _ _ k'
      · exact fun h => missing (Finset.erase_subset _ _ (Finset.mem_filter.mp h).2)
      · apply Finset.mem_filter.mpr
        refine ⟨Finset.mem_univ _,?_⟩
        rw [Fin.succAbove_of_castSucc_lt i 0 (show (0 : Fin (n+2)) < i from pos_of_ne_zero h₀)]
        exact a
      · apply Finset.mem_filter.mpr
        refine ⟨Finset.mem_univ _,?_⟩
        have hi' : i ≤ (Fin.last n).castSucc := by
          simp only [ne_eq,Fin.ext_iff,Fin.val_last] at hₙ
          change i.val ≤ n
          omega
        rw [Fin.succAbove_of_le_castSucc _ _ hi']
        exact b

end SpineCriterion

variable {W : Space.{u}}
open SpineCriterion

theorem segal_of_chains (v : ReedyFibrant W) (s : Chains W) : Segal W := by
  intro n k h₀ hₙ
  rw [← hit_horn]
  exact local_iff.mpr (family v s n _
    (Finset.mem_erase.mpr ⟨h₀.ne,Finset.mem_univ _⟩)
    (Finset.mem_erase.mpr ⟨hₙ.ne',Finset.mem_univ _⟩)
    k (Finset.notMem_erase _ _))

theorem segal_iff_chains (v : ReedyFibrant W) : Segal W ↔ Chains W :=
  ⟨Spine.local_chain, segal_of_chains v⟩

theorem segal_iff_inner_anodyne :
    Segal W ↔ ∀ {A B : SSet.{u}} (i : A ⟶ B), innerAnodyneExtensions i → Local W i := by
  constructor
  · intro h A B i hi X Y j mj
    exact flip_lift (hi (pre (flip W) j) ((innerFibration_iff _).mp (inner h mj)))
  · intro h n k h₀ hₙ
    exact h _ (innerAnodyneExtensions.horn_ι h₀ hₙ)

theorem segal_iff_all_restrictions :
    Segal W ↔ ∀ {X Y : SSet.{u}} (j : X ⟶ Y), Mono j → InnerFibration (pre (flip W) j) := by
  constructor
  · exact fun h _ _ _ mj => inner h mj
  · intro h n k h₀ hₙ X Y j mj
    exact flip_lift ((innerFibration_iff _).mp (h j mj) _
      (horn_ι_mem_innerHornInclusions h₀ hₙ))

theorem complete_iff_chains (W : Space.{u}) :
    CompleteSegalSpace W ↔ ReedyFibrant W ∧ Chains W ∧ Complete W :=
  ⟨fun h => ⟨h.vertical,Spine.local_chain h.segal,h.complete⟩,
    fun ⟨v,s,c⟩ => ⟨v,segal_of_chains v s,c⟩⟩

theorem frame_iff_chains (W : Space.{u}) :
    FrameFibrant W ↔ ReedyFibrant W ∧ Chains W ∧ Complete W :=
  (complete_segal W).trans (complete_iff_chains W)

theorem segal_iff_boundary_restrictions :
    Segal W ↔ ∀ n : ℕ, InnerFibration (pre (flip W) (SSet.boundary n).ι) := by
  constructor
  · exact fun h n => inner h inferInstance
  · intro h n k h₀ hₙ
    unfold Local
    rw [rlp_monomorphisms]
    rintro _ _ _ ⟨m⟩
    exact flip_lift ((innerFibration_iff _).mp (h m) _
      (horn_ι_mem_innerHornInclusions h₀ hₙ))

/-- The two short spines are the entire standard simplices. -/
theorem chains_iff_from_two :
    Chains W ↔ ∀ n : ℕ, 2 ≤ n → Local W (Spine.chain n).ι := by
  refine ⟨fun h n _ => h n,fun h n => ?_⟩
  by_cases hn : 2 ≤ n
  · exact h n hn
  have e : Spine.chain.{u} n = ⊤ := by
    refine top_unique ?_
    intro m x _ i j
    have le : (stdSimplex.asOrderHom x i).val < n+1 := (stdSimplex.asOrderHom x i).isLt
    change (stdSimplex.asOrderHom x i).val ≤ (stdSimplex.asOrderHom x j).val + 1
    omega
  rw [e]
  apply local_iff.mpr
  apply llp_of_isIso

theorem standard_criterion (W : Space.{u}) :
    letI := frameModel Smith.Horizontal.factor.{u}
    IsFibrant W ↔ ReedyFibrant W ∧
      (∀ n : ℕ, 2 ≤ n → Local W (Spine.chain n).ι) ∧ Complete W := by
  let _ := frameModel Smith.Horizontal.factor.{u}
  rw [space_fibrancy,frame_iff_chains,chains_iff_from_two]

end Flang.Frames.Recognition.Rezk
end
end

#print axioms Flang.Frames.Recognition.Rezk.SpineCriterion.Interval.cancel
#print axioms Flang.Frames.Recognition.Rezk.SpineCriterion.family
#print axioms Flang.Frames.Recognition.Rezk.segal_of_chains
#print axioms Flang.Frames.Recognition.Rezk.segal_iff_chains
#print axioms Flang.Frames.Recognition.Rezk.segal_iff_inner_anodyne
#print axioms Flang.Frames.Recognition.Rezk.segal_iff_all_restrictions
#print axioms Flang.Frames.Recognition.Rezk.segal_iff_boundary_restrictions
#print axioms Flang.Frames.Recognition.Rezk.chains_iff_from_two
#print axioms Flang.Frames.Recognition.Rezk.complete_iff_chains
#print axioms Flang.Frames.Recognition.Rezk.frame_iff_chains
#print axioms Flang.Frames.Recognition.Rezk.standard_criterion
