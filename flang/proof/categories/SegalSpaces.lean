module

public import Endpoints
public import Saturation
public import Pairing
public import Closure
public import ProductRule
public import Mathlib.AlgebraicTopology.SimplicialSet.AnodyneExtensions.PushoutProduct

/-!
# The vertical tests for complete Segal spaces

We use the lifting version of the Segal condition (Joyal--Tierney,
Proposition 3.4) and of completeness (Lemma 4.2).
https://arxiv.org/abs/math/0607820
-/

@[expose] public section
open CategoryTheory CategoryTheory.Limits MonoidalCategory SSet Opposite
open CategoryTheory.MorphismProperty HomotopicalAlgebra
open scoped Simplicial MonoidalCategory
noncomputable section
universe u

namespace Flang.Frames.Recognition.Rezk
variable {W : Space.{u}} {A B X Y : SSet.{u}} {n : ℕ}

def maps (W : Space.{u}) (B : SSet.{u}) : SSet.{u} where
  obj n := B ⟶ W.obj n
  map j := TypeCat.ofHom (fun t => t ≫ W.map j)
  map_id _ := by ext t : 3; simp
  map_comp _ _ := by ext t : 3; simp

def pre (W : Space.{u}) (i : A ⟶ B) : maps W B ⟶ maps W A where
  app _ := TypeCat.ofHom (fun t => i ≫ t)
  naturality _ _ _ := by ext t : 3; exact (Category.assoc _ _ _).symm

def ReedyFibrant (W : Space.{u}) : Prop :=
  ∀ {A B : SSet.{u}} (i : A ⟶ B), Mono i → modelCategoryQuillen.J.rlp (pre W i)

def Local (W : Space.{u}) (i : A ⟶ B) : Prop :=
  (monomorphisms SSet).rlp (pre W i)

/-- The inner horn criterion for the Segal condition. -/
def Segal (W : Space.{u}) : Prop :=
  ∀ (n : ℕ) (k : Fin (n+1)), 0 < k → k < Fin.last n → Local W (horn n k).ι

def Complete (W : Space.{u}) : Prop := Local W (tip 0).ι

structure CompleteSegalSpace (W : Space.{u}) : Prop where
  vertical : ReedyFibrant W
  segal : Segal W
  complete : Complete W

variable (S : B.Subcomplex) (K : X.Subcomplex)
def slice (m : Index) : SSet.{u} where
  obj k := { t : X.obj m × B.obj k // t.1 ∈ K.obj m ∨ t.2 ∈ S.obj k }
  map {k l} f := TypeCat.ofHom (fun t => ⟨(t.1.1,B.map f t.1.2),t.2.imp_right (fun h => S.map f h)⟩)
  map_id _ := by ext t : 3; apply Subtype.ext; simp
  map_comp _ _ := by ext t : 3; apply Subtype.ext; simp

def box : Space.{u} where
  obj m := slice S K m
  map f := {
    app _ := TypeCat.ofHom (fun t => ⟨(X.map f t.1.1,t.1.2),t.2.imp_left (fun h => K.map f h)⟩)
    naturality _ _ _ := by ext t : 3; rfl }
  map_id _ := by ext k t : 4; apply Subtype.ext; simp; rfl
  map_comp _ _ := by ext k t : 4; apply Subtype.ext; simp; rfl

abbrev whole (B X : SSet.{u}) := box (⊤ : B.Subcomplex) (⊤ : X.Subcomplex)

def incl : box S K ⟶ whole B X where
  app _ := {
    app _ := TypeCat.ofHom (fun t => ⟨t.1,Or.inl trivial⟩)
    naturality _ _ _ := by ext t : 3; rfl }
  naturality _ _ _ := by ext k t : 4; rfl

instance : Mono (incl S K) := by
  rw [NatTrans.mono_iff_mono_app]
  intro m
  rw [NatTrans.mono_iff_mono_app]
  intro k
  rw [mono_iff_injective]
  exact fun _ _ e => Subtype.ext (congrArg (fun t : ((whole B X).obj m).obj k => t.val) e)

variable (f : K.toSSet ⟶ maps W B) (g : X ⟶ maps W S.toSSet)
    (sq : CommSq f K.ι (pre W S.ι) g)

open Classical in
def val (m k : Index) (t : (slice S K m).obj k) : (W.obj m).obj k :=
  if h : t.val.1 ∈ K.obj m then ((f.app m ⟨t.val.1,h⟩).app k) t.val.2
  else (g.app m t.val.1).app k ⟨t.val.2,t.property.resolve_left h⟩

lemma val_left (m k : Index) (t : (slice S K m).obj k) (h : t.val.1 ∈ K.obj m) :
    val S K f g m k t = (f.app m ⟨t.val.1,h⟩).app k t.val.2 := by
  unfold val
  rw [dite_eq_left h]

include sq in
lemma val_right (m k : Index) (t : (slice S K m).obj k) (h : t.val.2 ∈ S.obj k) :
    val S K f g m k t = (g.app m t.val.1).app k ⟨t.val.2,h⟩ := by
  unfold val
  split
  · rename_i ht
    have e : S.ι ≫ f.app m ⟨t.val.1,ht⟩ = g.app m t.val.1 :=
      ConcreteCategory.congr_hom (NatTrans.congr_app sq.w m) ⟨t.val.1,ht⟩
    exact ConcreteCategory.congr_hom (NatTrans.congr_app e k) ⟨t.val.2,h⟩
  · rfl

def patch (sq : CommSq f K.ι (pre W S.ι) g) : box S K ⟶ W where
  app m := {
    app k := TypeCat.ofHom (val S K f g m k)
    naturality k l j := by
      ext t : 3
      change val S K f g m l ((slice S K m).map j t) = (W.obj m).map j (val S K f g m k t)
      rcases t.property with h|h
      · rw [val_left S K f g m l ((slice S K m).map j t) h,val_left S K f g m k t h]
        exact NatTrans.naturality_apply (f.app m ⟨t.val.1,h⟩) j t.val.2
      · rw [val_right S K f g sq m l ((slice S K m).map j t) (S.map j h),val_right S K f g sq m k t h]
        exact NatTrans.naturality_apply (g.app m t.val.1) j ⟨t.val.2,h⟩ }
  naturality m n j := by
    ext k t : 4
    change val S K f g n k (((box S K).map j).app k t) =
      (W.map j).app k (val S K f g m k t)
    rcases t.property with h|h
    · rw [val_left S K f g n k (((box S K).map j).app k t) (K.map j h),val_left S K f g m k t h]
      have e : f.app n (K.toSSet.map j ⟨t.val.1,h⟩) = f.app m ⟨t.val.1,h⟩ ≫ W.map j :=
        NatTrans.naturality_apply f j _
      exact ConcreteCategory.congr_hom (NatTrans.congr_app e k) t.val.2
    · rw [val_right S K f g sq n k (((box S K).map j).app k t) h,val_right S K f g sq m k t h]
      have e : g.app n (X.map j t.val.1) = g.app m t.val.1 ≫ W.map j :=
        NatTrans.naturality_apply g j _
      exact ConcreteCategory.congr_hom (NatTrans.congr_app e k) ⟨t.val.2,h⟩

def view (q : whole B X ⟶ W) : X ⟶ maps W B where
  app m := TypeCat.ofHom (fun t => {
    app k := TypeCat.ofHom (fun x => (q.app m).app k ⟨(t,x),Or.inl trivial⟩)
    naturality k l j := by
      ext x : 3
      exact NatTrans.naturality_apply (q.app m) j ⟨(t,x),Or.inl trivial⟩ })
  naturality m n j := by
    ext t : 3
    apply NatTrans.ext
    funext k
    apply ConcreteCategory.hom_ext
    intro x
    exact ConcreteCategory.congr_hom (NatTrans.congr_app (q.naturality j) k) ⟨(t,x),Or.inl trivial⟩

lemma lift_box (h : HasLiftingProperty (incl S K) (terminal.from W)) :
    HasLiftingProperty K.ι (pre W S.ι) := by
  constructor
  intro f g w
  let d : CommSq (patch S K f g w) (incl S K) (terminal.from W) (terminal.from _) :=
    ⟨Subsingleton.elim _ _⟩
  have e (m k : Index) (t : (slice S K m).obj k) :
      (d.lift.app m).app k ⟨t.val,Or.inl trivial⟩ = val S K f g m k t :=
    ConcreteCategory.congr_hom (NatTrans.congr_app (NatTrans.congr_app d.fac_left m) k) t
  refine ⟨⟨view d.lift,?_,?_⟩⟩
  · ext m s : 4
    apply NatTrans.ext
    funext k
    apply ConcreteCategory.hom_ext
    intro x
    exact (e m k ⟨(s.val,x),Or.inl s.property⟩).trans (val_left S K f g m k ⟨(s.val,x),Or.inl s.property⟩ s.property)
  · ext m s : 4
    apply NatTrans.ext
    funext k
    apply ConcreteCategory.hom_ext
    intro x
    exact (e m k ⟨(s,x.val),Or.inr x.property⟩).trans (val_right S K f g w m k ⟨(s,x.val),Or.inr x.property⟩ x.property)

def part {m : Index} (t : X.obj m) : S.toSSet ⟶ slice S K m where
  app _ := TypeCat.ofHom (fun x => ⟨(t,x.val),Or.inr x.property⟩)
  naturality _ _ _ := by ext x : 3; rfl

def entire {m : Index} (t : X.obj m) (ht : t ∈ K.obj m) : B ⟶ slice S K m where
  app _ := TypeCat.ofHom (fun x => ⟨(t,x),Or.inl ht⟩)
  naturality _ _ _ := by ext x : 3; rfl

def atPoint {m : Index} (t : X.obj m) : B ⟶ (whole B X).obj m :=
  entire _ _ t trivial

theorem row_test (m : Index) (hi : trivialMono S.ι) :
    categorical ((incl S K).app m) := by
  apply closed_of_endpoints (fun _ => quasi_endpoints)
  intro Y Z p hp
  have := hp S.ι hi
  constructor
  intro u v w
  have hh (t : X.obj m) :
      ∃ l : B ⟶ Y, S.ι ≫ l = part S K t ≫ u ∧ l ≫ p = atPoint t ≫ v ∧
        ∀ h : t ∈ K.obj m, l = entire S K t h ≫ u := by
    by_cases h : t ∈ K.obj m
    · refine ⟨entire S K t h ≫ u,rfl,?_,fun _ => rfl⟩
      erw [Category.assoc,w.w]
      rfl
    · have sq : CommSq (part S K t ≫ u) S.ι p (atPoint t ≫ v) := by
        constructor
        erw [Category.assoc,w.w]
        rfl
      exact ⟨sq.lift,sq.fac_left,sq.fac_right,fun e => (h e).elim⟩
  choose l hl hr ht using hh
  let d : (whole B X).obj m ⟶ Y := {
    app k := TypeCat.ofHom (fun x => (l x.val.1).app k x.val.2)
    naturality k j f := by
      ext t : 3
      exact NatTrans.naturality_apply (l t.val.1) f t.val.2 }
  refine ⟨⟨d,?_,?_⟩⟩
  · ext k t : 4
    rcases t.property with h|h
    · exact ConcreteCategory.congr_hom (NatTrans.congr_app (ht _ h) k) t.val.2
    · exact ConcreteCategory.congr_hom (NatTrans.congr_app (hl t.val.1) k) ⟨t.val.2,h⟩
  · ext k t : 4
    exact ConcreteCategory.congr_hom (NatTrans.congr_app (hr t.val.1) k) t.val.2

theorem tip_test (a : Fin 2) : trivialMono (tip.{u} a).ι := by
  let p : J.{u} ⟶ (tip a).toSSet :=
    { app _ := TypeCat.ofHom (fun _ => ⟨⟨fun _ => a⟩,fun _ => rfl⟩)
      naturality _ _ _ := rfl }
  have e : (tip a).ι ≫ p = 𝟙 _ := by
    ext m x : 4
    exact Subtype.ext (ULift.ext (funext fun i => (x.property i).symm))
  have b := retract_test _ _ e (turn a) rfl rfl
  refine ⟨show Mono _ by infer_instance,(test_post _ _ b).mp ?_⟩
  rw [e]
  exact inner_test _ (innerAnodyneExtensions.of_isIso _)

namespace Cone
variable (L : (Δ[n] : SSet.{u}).Subcomplex)

def out : total (box S L) ⟶ B ⊗ E.obj ⦋n⦌ where
  app k := TypeCat.ofHom (Quot.lift (fun r : Weight.Rep E (box S L) k =>
    (r.x.val.2,(E.map (stdSimplex.objEquiv r.x.val.1)).app k r.v)) (by
      rintro _ _ ⟨_,_,_⟩
      rfl))
  naturality _ _ _ := by ext x : 3; induction x using Quot.inductionOn; rfl

def put : B ⊗ E.obj ⦋n⦌ ⟶ total (whole B Δ[n]) where
  app _ := TypeCat.ofHom (fun t => Quot.mk _ ⟨op ⦋n⦌,
    ⟨(stdSimplex.objEquiv.symm (𝟙 _),t.1),Or.inl trivial⟩,t.2⟩)
  naturality _ _ _ := rfl

lemma out_put : out S L ≫ put = realization.map (incl S L) := by
  ext m x : 4
  induction x using Quot.inductionOn with
  | _ r =>
    let f := (stdSimplex.objEquiv r.x.val.1).op
    let y : ((whole B Δ[n]).obj (op ⦋n⦌)).obj m :=
      ⟨(stdSimplex.objEquiv.symm (𝟙 _),r.x.val.2),Or.inl trivial⟩
    refine (Quot.sound (@Weight.Slide.along E (whole B Δ[n]) m _ _ f y r.v)).symm.trans ?_
    have e : ((whole B Δ[n]).map f).app m y = ((incl S L).app r.n).app m r.x := by
      apply Subtype.ext
      refine Prod.ext ?_ rfl
      change stdSimplex.objEquiv.symm (stdSimplex.objEquiv r.x.val.1 ≫ 𝟙 _) = _
      rw [Category.comp_id,Equiv.symm_apply_apply]
      rfl
    exact congrArg (fun z => Quot.mk (Slide (whole B Δ[n]) m) ⟨r.n,z,r.v⟩) e

instance : Mono (out S L) := by
  exact @mono_of_mono_fac _ _ _ _ _ _ _ _ (Support.mono (incl S L)) (out_put S L)

lemma into {D : SSet.{u}} (p : D ⟶ B ⊗ E.obj ⦋n⦌)
    (h : ∀ m t, ∃ x, (out S L).app m x = p.app m t) :
    ∃ b, b ≫ out S L = p := by
  choose f hf using h
  refine ⟨{app m := TypeCat.ofHom (f m), naturality := ?_},?_⟩
  · intro i j k
    ext x : 3
    apply injective_of_mono ((out S L).app j)
    change (out S L).app j (f j (D.map k x)) = (out S L).app j ((total (box S L)).map k (f i x))
    rw [hf,NatTrans.naturality_apply,NatTrans.naturality_apply,hf]
  · apply NatTrans.ext
    funext m
    apply ConcreteCategory.hom_ext
    exact hf m

def turnAt (B : SSet.{u}) (k : Fin (n+1)) :
    (B ⊗ E.obj ⦋n⦌) ⊗ J ⟶ B ⊗ E.obj ⦋n⦌ where
  app _ := TypeCat.ofHom (fun t =>
    (t.1.1,⟨fun i => if t.2.down i = 0 then k else t.1.2.down i⟩))
  naturality _ _ _ := rfl

def pin (B : SSet.{u}) (k : Fin (n+1)) : B ⟶ B ⊗ E.obj ⦋n⦌ where
  app _ := TypeCat.ofHom (fun x => (x,⟨fun _ => k⟩))
  naturality _ _ _ := rfl

def forget (B : SSet.{u}) (n : ℕ) : B ⊗ E.obj ⦋n⦌ ⟶ B where
  app _ := TypeCat.ofHom (fun x => x.1)
  naturality _ _ _ := rfl

lemma through (k : Fin (n+1))
    (h : ∀ m t, ∃ x, (out S L).app m x =
      (out S L ▷ J ≫ turnAt B k).app m t)
    (b : ∀ m t, ∃ x, (out S L).app m x = (pin B k).app m t) :
    JoyalTest (out S L ≫ forget B n) := by
  obtain ⟨s,hs⟩ := into S L _ b
  obtain ⟨p,hp⟩ := into S L _ h
  refine retract_test s _ ?_ p ?_ ?_
  · rw [← Category.assoc,hs]
    rfl
  · apply (cancel_mono (out S L)).mp
    rw [Category.assoc,hp,Category.assoc,hs]
    rfl
  · apply (cancel_mono (out S L)).mp
    rw [Category.assoc,hp,Category.id_comp]
    rfl

lemma full (m : Index) (t : (B ⊗ E.obj ⦋n⦌).obj m)
    (h : t.1 ∈ S.obj m) :
    ∃ x, (out S L).app m x = t :=
  ⟨Quot.mk _ ⟨op ⦋n⦌,⟨(stdSimplex.objEquiv.symm (𝟙 _),t.1),Or.inr h⟩,t.2⟩,rfl⟩

lemma skip (k : Fin (n+2)) (m : Index) (t : (B ⊗ E.obj ⦋n+1⦌).obj m)
    (i : Fin (n+2)) (hi : i ≠ k) (h : ∀ j, t.2.down j ≠ i) :
    ∃ x, (out S (horn (n+1) k)).app m x = t := by
  choose v hv using fun j => Fin.exists_succAbove_eq (h j)
  refine ⟨Quot.mk _ ⟨op ⦋n⦌,⟨(stdSimplex.objEquiv.symm (SimplexCategory.δ i),t.1),
    Or.inl ((objEquiv_symm_δ_mem_horn_iff i k).mpr hi)⟩,⟨v⟩⟩,?_⟩
  exact Prod.ext rfl (ULift.ext (funext hv))

lemma horn_test (k : Fin (n+2)) :
    horizontalTests (incl S (horn (n+1) k)) := by
  have hh : JoyalTest (out (⊤ : B.Subcomplex) (⊤ : (Δ[n+1] : SSet).Subcomplex)
      ≫ forget B (n+1)) :=
    through _ _ k (fun m t => full _ _ _ _ trivial) (fun m t => full _ _ _ _ trivial)
  have he : realization.map (incl S (horn (n+1) k)) ≫
      (out (⊤ : B.Subcomplex) (⊤ : (Δ[n+1] : SSet).Subcomplex) ≫ forget B (n+1)) =
      out S (horn (n+1) k) ≫ forget B (n+1) := by
    ext m x : 4
    induction x using Quot.inductionOn
    rfl
  apply (test_post _ _ hh).mp
  erw [he]
  apply through _ _ k
  · intro m t
    obtain ⟨z,t⟩ := t
    induction z using Quot.inductionOn with
    | _ r =>
      rcases r.x.property with h|h
      · rw [mem_horn_iff,ne_eq,Set.eq_univ_iff_forall] at h
        obtain ⟨i,hi⟩ := not_forall.mp h
        have ne : i ≠ k := fun e => hi (Or.inr e)
        apply skip S k m _ i ne
        intro j
        change (if t.down j = 0 then k else
          (stdSimplex.asOrderHom r.x.val.1) (r.v.down j)) ≠ i
        split
        · exact Ne.symm ne
        · exact fun e => hi (Or.inl ⟨_,e⟩)
      · exact full S _ _ _ h
  · intro m t
    obtain ⟨i,hi⟩ := exists_ne k
    exact skip S k m _ i hi (fun _ => Ne.symm hi)

end Cone

theorem vertical (h : FrameFibrant W) : ReedyFibrant W := by
  intro A B i mi X Y j hj
  simp only [modelCategoryQuillen.J,iSup_iff] at hj
  obtain ⟨n,⟨k⟩⟩ := hj
  let R := Subcomplex.range i
  let r := Subcomplex.toRange i
  let v := horn (n+1) k
  have hh := lift_box R v (h _ ⟨show Mono (incl R v) by infer_instance,Cone.horn_test R k⟩)
  have e : pre W R.ι ≫ pre W r = pre W i := rfl
  have iso : IsIso (pre W r) := by
    refine ⟨pre W (inv r),?_,?_⟩
    · ext m t : 4
      change inv r ≫ r ≫ t = _
      exact IsIso.inv_hom_id_assoc _ _
    · ext m t : 4
      change r ≫ inv r ≫ t = _
      exact IsIso.hom_inv_id_assoc _ _
  rw [← e]
  infer_instance

def flip (W : Space.{u}) : Space.{u} where
  obj n := W ⋙ (evaluation Index (Type u)).obj n
  map j := Functor.whiskerLeft W ((evaluation Index (Type u)).map j)
  map_id _ := by ext m x : 4; exact ConcreteCategory.congr_hom ((W.obj m).map_id _) x
  map_comp _ _ := by ext m x : 4; exact ConcreteCategory.congr_hom ((W.obj m).map_comp _ _) x

def swap (g : X ⟶ maps W B) : B ⟶ maps (flip W) X where
  app m := TypeCat.ofHom (fun t => {
    app k := TypeCat.ofHom (fun x => (g.app k x).app m t)
    naturality k l j := by
      ext x : 3
      have e : g.app l (X.map j x) = g.app k x ≫ W.map j :=
        NatTrans.naturality_apply g j x
      exact ConcreteCategory.congr_hom (NatTrans.congr_app e m) t })
  naturality m n j := by
    ext t : 3
    apply NatTrans.ext
    funext k
    apply ConcreteCategory.hom_ext
    intro x
    exact NatTrans.naturality_apply (g.app k x) j t

lemma flip_lift {i : A ⟶ B} {j : X ⟶ Y} (h : HasLiftingProperty j (pre W i)) :
    HasLiftingProperty i (pre (flip W) j) := by
  constructor
  intro u v w
  have sq : CommSq (swap v) j (pre W i) (swap u) := by
    constructor
    exact congrArg swap w.w.symm
  have hsq : sq.HasLift := @HasLiftingProperty.sq_hasLift _ _ _ _ _ _ j (pre W i) h _ _ sq
  exact ⟨⟨swap sq.lift,congrArg swap sq.fac_right,congrArg swap sq.fac_left⟩⟩

lemma inner {j : X ⟶ Y} (h : Segal W) (mj : Mono j) : InnerFibration (pre (flip W) j) := by
  rw [innerFibration_iff]
  rintro _ _ _ ⟨k,h0,hn⟩
  exact flip_lift (h _ k h0 hn _ mj)

lemma endpoint {j : X ⟶ Y} (h : Complete W) (mj : Mono j) :
    HasLiftingProperty (tip 0).ι (pre (flip W) j) :=
  flip_lift (h _ mj)

open MonoidalClosed Saturation

lemma zero_wall (p : X ⟶ Y) (e : HasLiftingProperty (tip 0).ι p) :
    HasLiftingProperty (Wall.wall 0 0).ι p := by
  let d : J.{u} ⟶ Wall.strip 0 := {
    app _ := TypeCat.ofHom (fun t => (stdSimplex.objMk (OrderHom.const _ 0),t))
    naturality _ _ _ := rfl }
  let u : (tip 0).toSSet ⟶ (Wall.wall 0 0).toSSet := {
    app _ := TypeCat.ofHom (fun t => ⟨(stdSimplex.objMk (OrderHom.const _ 0),t.val),
      (Subcomplex.mem_unionProd_iff _ _ _).mpr (Or.inl t.property)⟩)
    naturality _ _ _ := by ext x : 3; rfl }
  let v : Wall.strip.{u} 0 ⟶ J := {
    app _ := TypeCat.ofHom (fun t => t.2)
    naturality _ _ _ := rfl }
  have eq (m : Index) (t : Δ[0].obj m) :
      stdSimplex.objMk (OrderHom.const _ 0) = t := by
    apply stdSimplex.ext
    intro i
    exact @Subsingleton.elim (Fin 1) _ _ _
  constructor
  intro f g w
  have sq : CommSq (u ≫ f) (tip 0).ι p (d ≫ g) := by
    constructor
    erw [Category.assoc,w.w]
    rfl
  refine ⟨⟨v ≫ sq.lift,?_,?_⟩⟩
  · ext m t : 4
    rcases t with ⟨⟨x,t⟩,h⟩
    rcases (Subcomplex.mem_unionProd_iff (SSet.boundary 0) (tip 0) (x,t)).mp h with ht|hx
    · refine (ConcreteCategory.congr_hom (NatTrans.congr_app sq.fac_left m) ⟨t,ht⟩).trans ?_
      apply congrArg (f.app m)
      exact Subtype.ext (Prod.ext (eq m x) rfl)
    · rw [SSet.boundary_zero] at hx
      exact False.elim hx
  · have h : v ≫ d = 𝟙 _ := by
      apply NatTrans.ext
      funext m
      apply ConcreteCategory.hom_ext
      intro t
      exact Prod.ext (eq m t.1) rfl
    erw [Category.assoc,sq.fac_right,← Category.assoc,h,Category.id_comp]

lemma relative_wall (p : X ⟶ Y) (h : InnerFibration p)
    (e : HasLiftingProperty (tip 0).ι p) (S : B.Subcomplex) :
    HasLiftingProperty (S.unionProd (tip 0)).ι p := by
  let r := Functor.PullbackObjObj.ofHasPullback MonoidalClosed.internalHom (tip.{u} 0).ι p
  have hr : (monomorphisms SSet).rlp r.π := by
    rw [rlp_monomorphisms]
    rintro _ _ _ ⟨n⟩
    let s := Subcomplex.unionProd.pushoutObjObj (SSet.boundary n) (tip 0)
    rw [← internalHomAdjunction₂.hasLiftingProperty_iff s.flipTensor]
    have w : Arrow.mk s.ι ≅ Arrow.mk s.flipTensor.ι :=
      Arrow.isoMk (Iso.refl _) (β_ _ _)
    rw [HasLiftingProperty.iff_of_arrow_iso_left w.symm]
    cases n with
    | zero => exact zero_wall p e
    | succ n => exact Wall.inner_wall (Nat.succ_pos n) 0 p (mem_innerFibrations p)
  let s := Subcomplex.unionProd.pushoutObjObj S (tip 0)
  change HasLiftingProperty s.ι p
  rw [HasLiftingProperty.iff_of_arrow_iso_left
    (show Arrow.mk s.ι ≅ Arrow.mk s.flipTensor.ι from
      Arrow.isoMk (Iso.refl _) (β_ _ _))]
  rw [internalHomAdjunction₂.hasLiftingProperty_iff _ r]
  exact hr _ (show Mono S.ι by infer_instance)

lemma rel_path {Q : SSet.{u}} [Quasicategory Q] (hi : trivialMono S.ι)
    (a b : B ⟶ Q) (t : S.toSSet ⟶ Q) (u : S.ι ≫ a = t) (v : S.ι ≫ b = t) :
    ∃ l : B ⊗ J ⟶ Q, endAt B 0 ≫ l = a ∧ endAt B 1 ≫ l = b ∧
      S.ι ▷ J ≫ l = project _ ≫ t := by
  let k := project S.toSSet ≫ t
  let f := curry ((β_ J S.toSSet).hom ≫ k)
  let g := curry ((β_ two B).hom ≫ ends a b)
  have := tested_res (Q := Q) (fun _ => quasi_endpoints) tips _ hi
  have sq : CommSq f S.ι (res tips Q) g := by
    constructor
    apply uncurry_injective
    unfold f g res
    rw [uncurry_pre_app,uncurry_natural_left,uncurry_curry,uncurry_curry]
    ext n x : 4
    obtain ⟨⟨z⟩,x⟩ := x
    fin_cases z
    · exact ConcreteCategory.congr_hom (NatTrans.congr_app u.symm n) x
    · exact ConcreteCategory.congr_hom (NatTrans.congr_app v.symm n) x
  let l := (β_ B J).hom ≫ uncurry sq.lift
  have h := congrArg uncurry sq.fac_right
  unfold g res at h
  rw [uncurry_pre_app,uncurry_curry] at h
  have r : boundary B ≫ l = ends a b := congrArg ((β_ B two).hom ≫ ·) h
  refine ⟨l,congrArg (pick B 0 ≫ ·) r,congrArg (pick B 1 ≫ ·) r,?_⟩
  have he := congrArg uncurry sq.fac_left
  unfold f at he
  rw [uncurry_natural_left,uncurry_curry] at he
  exact congrArg ((β_ S.toSSet J).hom ≫ ·) he

lemma rel_lift {p : X ⟶ Y} [Quasicategory X] [Quasicategory Y]
    (h : InnerFibration p) (e : HasLiftingProperty (tip 0).ι p)
    (hi : trivialMono S.ι) : HasLiftingProperty S.ι p := by
  constructor
  intro f g w
  obtain ⟨a,ha⟩ := strictExtend inferInstance (quasi_endpoints inferInstance) S hi.2 f
  obtain ⟨l,l₀,l₁,lh⟩ := rel_path S hi (a ≫ p) g (f ≫ p)
    (by rw [← Category.assoc,ha]) w.w.symm
  let t := (B ◁ (tip 0).ι) ≫ project B ≫ a
  let k := project S.toSSet ≫ f
  have hh : S.ι ▷ (tip 0).toSSet ≫ t = S.toSSet ◁ (tip 0).ι ≫ k := by
    ext m x : 4
    exact ConcreteCategory.congr_hom (NatTrans.congr_app ha m) x.1
  let d := Subcomplex.unionProd.isPushout S (tip 0)
  have := relative_wall p h e S
  have sq : CommSq (d.desc t k hh) (S.unionProd (tip 0)).ι p l := by
    constructor
    apply d.hom_ext
    · rw [← Category.assoc,IsPushout.inl_desc,← Category.assoc,Subcomplex.unionProd.ι₁_ι]
      ext m x : 4
      obtain ⟨x,⟨t,ht⟩⟩ := x
      have et : t = ⟨fun _ => 0⟩ := ULift.ext (funext ht)
      subst t
      exact ConcreteCategory.congr_hom (NatTrans.congr_app l₀.symm m) x
    · rw [← Category.assoc,IsPushout.inr_desc,← Category.assoc,Subcomplex.unionProd.ι₂_ι,lh]
      rfl
  have hc : S.ι ▷ J ≫ sq.lift = k := by
    rw [← Subcomplex.unionProd.ι₂_ι S (tip 0),Category.assoc,sq.fac_left,IsPushout.inr_desc]
  refine ⟨⟨endAt B 1 ≫ sq.lift,congrArg (endAt _ 1 ≫ ·) hc,?_⟩⟩
  rw [Category.assoc,sq.fac_right,l₁]

lemma maps_quasi (h : Segal W) (X : SSet.{u}) : Quasicategory (maps (flip W) X) := by
  let j := initial.to X
  have t : IsTerminal (maps (flip W) (⊥_ SSet.{u})) := by
    refine IsTerminal.ofUniqueHom (fun A => {
      app _ := TypeCat.ofHom (fun _ => initial.to _)
      naturality _ _ _ := by ext x : 3; exact initialIsInitial.hom_ext _ _ }) ?_
    intro A f
    ext m x : 4
    exact initialIsInitial.hom_ext _ _
  exact (quasicategory_iff_of_isTerminal (pre (flip W) j) t).mpr (inner h inferInstance)

lemma all_local (h : Segal W) (c : Complete W) (hi : trivialMono S.ι) :
    Local W S.ι := by
  intro X Y j mj
  have := maps_quasi h X
  have := maps_quasi h Y
  have l := rel_lift S (inner h mj) (endpoint c mj) hi
  exact flip_lift l

lemma tip_local (h : Segal W) (c : Complete W) (a : Fin 2) :
    Local W (tip a).ι := all_local _ h c (tip_test a)

open SimplicialObject Reedy

namespace Assembly
variable {U V : Space.{u}} {i : U ⟶ V} {a : U ⟶ W}

structure Stage (i : U ⟶ V) (a : U ⟶ W) (n : ℕ) where
  row : ∀ l, l < n → (V _⦋l⦌ ⟶ W _⦋l⦌)
  src : ∀ l (hl : l < n), i.app (op ⦋l⦌) ≫ row l hl = a.app (op ⦋l⦌)
  nat : ∀ {l k} (j : ⦋l⦌ ⟶ ⦋k⦌) (hl : l < n) (hk : k < n),
    V.map j.op ≫ row l hl = row k hk ≫ W.map j.op

namespace Stage
variable (H : Stage i a n)

lemma short {m : Index} (x : ∂Δ[n].toSSet.obj m) :
    (image (stdSimplex.objEquiv x.val)).len < n := by
  let f := stdSimplex.objEquiv x.val
  have hn : ¬ Epi f := fun he => x.property (SimplexCategory.epi_iff_surjective.mp he)
  have le : (image f).len ≤ n := SimplexCategory.len_le_of_mono (image.ι f)
  refine lt_of_le_of_ne le ?_
  intro e
  have hi : Function.Injective (image.ι f).toOrderHom :=
    SimplexCategory.mono_iff_injective.mp inferInstance
  have sur : Function.Surjective (image.ι f).toOrderHom :=
    (Fintype.bijective_iff_injective_and_card _).mpr ⟨hi,by simp; exact e⟩ |>.surjective
  have : Epi (image.ι f) := SimplexCategory.epi_iff_surjective.mpr sur
  apply hn
  rw [← image.fac f]
  infer_instance

def face {m : Index} (x : ∂Δ[n].toSSet.obj m) : V _⦋n⦌ ⟶ W.obj m :=
  let f := stdSimplex.objEquiv x.val
  V.map (image.ι f).op ≫ H.row _ (short x) ≫ W.map (factorThruImage f).op

lemma face_eq {m : Index} (x : ∂Δ[n].toSSet.obj m)
    {l : ℕ} (u : m.unop ⟶ ⦋l⦌) (j : ⦋l⦌ ⟶ ⦋n⦌)
    (hj : Mono j) (hl : l < n) (eq : stdSimplex.objEquiv x.val = u ≫ j) :
    H.face x = V.map j.op ≫ H.row l hl ≫ W.map u.op := by
  let f := stdSimplex.objEquiv x.val
  let r := factorThruImage f
  have := isSplitEpi_of_epi r
  let t := section_ r ≫ u
  have tj : t ≫ j = image.ι f := by
    unfold t
    rw [Category.assoc,← eq]
    change section_ r ≫ f = _
    conv_lhs => rhs; rw [← image.fac f]
    exact IsSplitEpi.id_assoc r _
  have rt : r ≫ t = u := by
    apply (cancel_mono j).mp
    rw [Category.assoc,tj]
    exact (image.fac f).trans eq
  change V.map (image.ι f).op ≫ H.row _ (short x) ≫ W.map r.op = _
  rw [← tj,op_comp,V.map_comp,Category.assoc,← Category.assoc (V.map t.op),
    H.nat t (short x) hl,Category.assoc,← W.map_comp,← op_comp,rt]

def faces : ∂Δ[n].toSSet ⟶ maps W (V _⦋n⦌) where
  app _ := TypeCat.ofHom (H.face)
  naturality m k j := by
    ext x : 3
    let f := stdSimplex.objEquiv x.val
    change H.face (∂Δ[n].toSSet.map j x) = H.face x ≫ W.map j
    rw [H.face_eq _ (j.unop ≫ factorThruImage f) (image.ι f) inferInstance (short x)
      (by rw [Category.assoc,image.fac]; rfl)]
    unfold face
    rw [op_comp,Quiver.Hom.op_unop,W.map_comp,Category.assoc,Category.assoc]

lemma combine [Mono i] :
    ∃ b : (relative i n).toSSet ⟶ W _⦋n⦌, source i n ≫ b = a.app (op ⦋n⦌) ∧
      ∀ l (e : l+1 = n) (j : Fin (l+1)),
        let v : ⦋n⦌ ⟶ ⦋l⦌ := e ▸ SimplexCategory.σ j
        ∀ m x, b.app m ⟨(V.map v.op).app m x,by subst n; exact Or.inr ⟨j,j.isLt,x,rfl⟩⟩ =
          (H.row l (by omega) ≫ W.map v.op).app m x := by
  cases n with
  | zero =>
    let t := Subcomplex.toRange (i.app (op ⦋0⦌))
    have : IsIso t := by unfold t; infer_instance
    let y := inv t
    have e : t ≫ y ≫ a.app (op ⦋0⦌) = a.app _ := IsIso.hom_inv_id_assoc t _
    exact ⟨y ≫ a.app (op ⦋0⦌),e,fun _ e => by omega⟩
  | succ n =>
    let b := fun j : Fin (n+1) => H.row n (Nat.lt_succ_self _) ≫ σ W j
    let u := a.app (op ⦋n+1⦌)
    have hb : Compatible (fun j => project _ ≫ b j) := by
      intro k j l hl r t e
      have hh (k : Fin (n+1)) (r : ⦋n⦌ ⟶ ⦋l⦌) :
          V.map r.op ≫ b k = H.row l (by omega) ≫ W.map (SimplexCategory.σ k ≫ r).op := by
        unfold b
        rw [← Category.assoc,H.nat,Category.assoc,op_comp,W.map_comp]
        rfl
      have eq : V.map r.op ≫ b k = V.map t.op ≫ b j := by rw [hh,hh,e]
      exact congrArg (project _ ≫ ·) eq
    have hab (j) : σ U j ▷ J ≫ project _ ≫ u = i.app (op ⦋n⦌) ▷ J ≫ project _ ≫ b j := by
      have eq : σ U j ≫ u = i.app (op ⦋n⦌) ≫ b j := by
        unfold b
        rw [← Category.assoc,H.src]
        exact a.naturality _
      exact congrArg (project _ ≫ ·) eq
    obtain ⟨g,gs,gd⟩ := glue i (project _ ≫ u) _ hb hab
    refine ⟨endAt _ 0 ≫ g,congrArg (endAt _ 0 ≫ ·) gs,?_⟩
    rintro l e j
    obtain rfl := Nat.succ.inj e
    intro v m x
    exact ConcreteCategory.congr_hom (NatTrans.congr_app
      (congrArg (endAt _ 0 ≫ ·) (gd j)) m) x

lemma compatible [Mono i] :
    ∃ b : (relative i n).toSSet ⟶ W _⦋n⦌,
      source i n ≫ b = a.app (op ⦋n⦌) ∧
      (∀ l (e : l+1 = n) (j : Fin (l+1)),
        let v : ⦋n⦌ ⟶ ⦋l⦌ := e ▸ SimplexCategory.σ j
        ∀ m x, b.app m ⟨(V.map v.op).app m x,by subst n; exact Or.inr ⟨j,j.isLt,x,rfl⟩⟩ =
          (H.row l (by omega) ≫ W.map v.op).app m x) ∧
      CommSq H.faces ∂Δ[n].ι (pre W (relative i n).ι)
        (SSet.yonedaEquiv.symm (show (maps W (relative i n).toSSet).obj (op ⦋n⦌) from b)) := by
  obtain ⟨b,hb,bd⟩ := H.combine
  refine ⟨b,hb,bd,⟨?_⟩⟩
  ext m t : 4
  let f := stdSimplex.objEquiv t.val
  let j := image.ι f
  let r := factorThruImage f
  change (relative i n).ι ≫ H.face t = b ≫ W.map f.op
  unfold face
  have hh : (relative i n).ι ≫ V.map j.op ≫ H.row _ (short t) = b ≫ W.map j.op := by
    have src : source i n ≫ (relative i n).ι ≫ V.map j.op ≫ H.row _ (short t) =
        source i n ≫ b ≫ W.map j.op := by
      rw [← Category.assoc,← Category.assoc _ b,hb]
      change i.app _ ≫ V.map j.op ≫ _ = _
      erw [← Category.assoc,← i.naturality,Category.assoc,H.src _ (short t),a.naturality]
    cases n with
    | zero => exact (Nat.not_lt_zero _ (short t)).elim
    | succ l =>
      ext m x : 4
      rcases covered i m x with ⟨w,rfl⟩ | ⟨k,y,rfl⟩
      · exact ConcreteCategory.congr_hom (NatTrans.congr_app src m) w
      · have hb' : repeatAt i k ≫ b = H.row l (by omega) ≫ σ W k := by
          ext m x : 4
          exact bd l rfl k m x
        have eq : repeatAt i k ≫ (relative i (l+1)).ι ≫ V.map j.op ≫ H.row _ (short t) =
            repeatAt i k ≫ b ≫ W.map j.op := by
          rw [← Category.assoc _ b,hb',Category.assoc,← Category.assoc]
          change V.map (SimplexCategory.σ k).op ≫ _ = _ ≫ W.map (SimplexCategory.σ k).op ≫ _
          rw [← Category.assoc,← V.map_comp,← W.map_comp,← op_comp,H.nat]
        exact ConcreteCategory.congr_hom (NatTrans.congr_app eq m) y
  change (relative i n).ι ≫ V.map j.op ≫ H.row _ (short t) ≫ W.map r.op = _
  rw [← Category.assoc,← Category.assoc,Category.assoc (relative i n).ι,hh,Category.assoc,
      ← W.map_comp,← op_comp]
  exact congrArg (fun q => b ≫ W.map q.op) (image.fac f)

lemma next [Mono i] (h : Local W (relative i n).ι) :
    ∃ b : V _⦋n⦌ ⟶ W _⦋n⦌,
      i.app (op ⦋n⦌) ≫ b = a.app (op ⦋n⦌) ∧
      (∀ l (j : ⦋l⦌ ⟶ ⦋n⦌) (hl : l < n) (_ : StrictMono j.toOrderHom),
        V.map j.op ≫ H.row l hl = b ≫ W.map j.op) ∧
      (∀ l (e : l+1 = n) (j : Fin (l+1)),
        let v : ⦋n⦌ ⟶ ⦋l⦌ := e ▸ SimplexCategory.σ j
        V.map v.op ≫ b = H.row l (by omega) ≫ W.map v.op) := by
  obtain ⟨b,hb,bd,sq⟩ := H.compatible
  have := h ∂Δ[n].ι (show Mono _ by infer_instance)
  let c : V _⦋n⦌ ⟶ W _⦋n⦌ := SSet.yonedaEquiv sq.lift
  have hc : (relative i n).ι ≫ c = b := by
    have e := congrArg SSet.yonedaEquiv sq.fac_right
    rw [Equiv.apply_symm_apply] at e
    exact e
  refine ⟨c,(congrArg (source i n ≫ ·) hc).trans hb,?_,?_⟩
  · intro l j hl hj
    let x : Δ[n].obj (op ⦋l⦌) := stdSimplex.objEquiv.symm j
    let t : ∂Δ[n].toSSet.obj (op ⦋l⦌) :=
      ⟨x,by rw [boundary_obj_eq_univ _ _ hl]; trivial⟩
    have e := H.face_eq t (𝟙 _) j (SimplexCategory.mono_iff_injective.mpr hj.injective)
      hl (by rw [Category.id_comp]; rfl)
    rw [op_id,W.map_id,Category.comp_id] at e
    have eq : sq.lift.app (op ⦋l⦌) x = H.face t :=
      ConcreteCategory.congr_hom (NatTrans.congr_app sq.fac_left _) t
    rw [← e,← eq]
    have ee : Δ[n].map j.op (stdSimplex.objEquiv.symm (𝟙 _)) = x := by
      change stdSimplex.objEquiv.symm (j ≫ 𝟙 _) = _
      rw [Category.comp_id]
    rw [← ee]
    exact NatTrans.naturality_apply sq.lift j.op _
  · intro l e j v
    ext m x : 4
    have he := bd l e j m x
    rw [← hc] at he
    exact he

lemma all_maps (F : ∀ l, l < n → (V _⦋l⦌ ⟶ W _⦋l⦌))
    (hf : ∀ l k (j : ⦋l⦌ ⟶ ⦋k⦌) (hl : l < n) (hk : k < n),
      l < k → StrictMono j.toOrderHom → V.map j.op ≫ F l hl = F k hk ≫ W.map j.op)
    (hg : ∀ l (hl : l+1 < n) (j : Fin (l+1)), σ V j ≫ F (l+1) hl = F l (by omega) ≫ σ W j)
    {l k} (j : ⦋l⦌ ⟶ ⦋k⦌) (hl : l < n) (hk : k < n) :
    V.map j.op ≫ F l hl = F k hk ≫ W.map j.op := by
  induction l using Nat.strong_induction_on with
  | h l ih =>
    by_cases h : Function.Injective j.toOrderHom
    · have : Mono j := SimplexCategory.mono_iff_injective.mpr h
      rcases (SimplexCategory.le_of_mono j).eq_or_lt with rfl|e
      · rw [SimplexCategory.eq_id_of_mono j,op_id,V.map_id,W.map_id,Category.id_comp,Category.comp_id]
      · exact hf _ _ j hl hk e (j.toOrderHom.monotone.strictMono_of_injective h)
    · cases l with
      | zero => exact False.elim (h (fun x y _ => @Subsingleton.elim (Fin 1) _ x y))
      | succ l =>
        obtain ⟨r,j,rfl⟩ := SimplexCategory.eq_σ_comp_of_not_injective j h
        rw [op_comp,V.map_comp,W.map_comp,Category.assoc]
        change V.map j.op ≫ σ V r ≫ _ = _
        rw [hg,← Category.assoc,ih l (Nat.lt_succ_self _) j (by omega),Category.assoc]
        rfl

variable (H : Stage i a n) (f : V _⦋n⦌ ⟶ W _⦋n⦌)

def append (l : ℕ) (hl : l < n+1) : V _⦋l⦌ ⟶ W _⦋l⦌ :=
  if h : l < n then H.row l h else by
    have e : l = n := by omega
    subst l
    exact f

theorem append_old (l : ℕ) (hl : l < n) :
    H.append f l (Nat.lt_succ_of_lt hl) = H.row l hl := dite_eq_left hl

theorem append_new : H.append f n (Nat.lt_succ_self _) = f := by simp [append]

theorem extend [Mono i]
    (hp : Local W (relative i n).ι) :
    ∃ K : Stage i a (n+1), ∀ l (hl : l < n), K.row l (Nat.lt_succ_of_lt hl) = H.row l hl := by
  obtain ⟨g,gs,gf,gd⟩ := H.next hp
  refine ⟨⟨H.append g, ?_, ?_⟩, H.append_old g⟩
  · intro l hl
    rcases (Nat.le_of_lt_succ hl).eq_or_lt with rfl|h
    · rw [append_new]; exact gs
    · rw [append_old H g l h]; exact H.src _ _
  · apply all_maps
    · intro l k j hl hk h hj
      have e : l < n := by omega
      rw [append_old H g l e]
      rcases (Nat.le_of_lt_succ hk).eq_or_lt with rfl|u
      · rw [append_new]; exact gf _ j e hj
      · rw [append_old H g k u]; exact H.nat j e u
    · intro l hl j
      have e : l < n := by omega
      rw [append_old H g l e]
      rcases (Nat.le_of_lt_succ hl).eq_or_lt with rfl|u
      · rw [append_new]; exact gd l rfl j
      · rw [append_old H g (l+1) u]; exact H.nat _ u e
end Stage

namespace Stage
variable [Mono i] (a : U ⟶ W)
  (hp : ∀ n, Local W (relative i n).ι)

def tower : ∀ n, Stage i a n
  | 0 => ⟨fun _ h => False.elim (Nat.not_lt_zero _ h),
      fun _ h => False.elim (Nat.not_lt_zero _ h),
      fun _ h => False.elim (Nat.not_lt_zero _ h)⟩
  | n+1 => ((tower n).extend (hp n)).choose

theorem stable {l n : ℕ} (h : l < n) :
    (tower a hp n).row l h = (tower a hp (l+1)).row l (Nat.lt_succ_self _) := by
  induction n with
  | zero => omega
  | succ n ih =>
    rcases (Nat.le_of_lt_succ h).eq_or_lt with rfl|e
    · rfl
    · exact (((tower a hp n).extend (hp n)).choose_spec l e).trans (ih e)

def lift : V ⟶ W where
  app m := (tower a hp (m.unop.len+1)).row _ (Nat.lt_succ_self _)
  naturality m k j := by
    have h := (tower a hp (m.unop.len+k.unop.len+1)).nat j.unop
      (Nat.lt_succ_of_le (Nat.le_add_left _ _)) (Nat.lt_succ_of_le (Nat.le_add_right _ _))
    rw [stable a hp (l := k.unop.len),stable a hp (l := m.unop.len)] at h
    exact h

end Stage
end Assembly

def start (n : ℕ) : (Δ[0] : SSet.{u}) ⟶ Δ[n] := stdSimplex.map (vertex (op ⦋n⦌)).unop

instance : Mono (start.{u} n) :=
  ⟨fun _ _ _ => stdSimplex.isTerminalObj₀.hom_ext _ _⟩

def squeeze (n : ℕ) : (Δ[n] : SSet.{u}) ⊗ Δ[1] ⟶ Δ[n] where
  app m := TypeCat.ofHom (fun t =>
    stdSimplex.objMk ⟨fun i => if stdSimplex.asOrderHom t.2 i = 0 then 0
      else stdSimplex.asOrderHom t.1 i,by
        intro i j h
        dsimp only
        split
        · exact Fin.zero_le _
        · rename_i hi
          have hj : stdSimplex.asOrderHom t.2 j ≠ 0 :=
            fun e => hi (le_antisymm (((stdSimplex.asOrderHom t.2).monotone h).trans_eq e) (Fin.zero_le _))
          rw [ite_eq_right hj]
          exact (stdSimplex.asOrderHom t.1).monotone h⟩)
  naturality _ _ _ := by ext x : 3; rfl

def finalTime (n : ℕ) : (Δ[n] : SSet.{u}) ⟶ Δ[n] ⊗ Δ[1] where
  app _ := TypeCat.ofHom (fun t => (t,stdSimplex.objMk (OrderHom.const _ 1)))
  naturality _ _ _ := rfl

lemma start_anodyne (n : ℕ) : anodyneExtensions (start.{u} n) := by
  intro X Y p hp
  let v := (horn.{u} 1 0).ι
  let c := Functor.PushoutObjObj.ofHasPushout (curriedTensor SSet) (start.{u} n) v
  have := anodyneExtensions_pushoutObjObjι c (anodyneExtensions.horn_ι _) p hp
  constructor
  intro a b w
  let r (L : SSet.{u}) := stdSimplex.isTerminalObj₀.from L
  let s := r (Δ[n] ⊗ (horn 1 0).toSSet) ≫ a
  let t := r (Δ[0] ⊗ Δ[1]) ≫ a
  have e : start n ▷ _ ≫ s = Δ[0] ◁ v ≫ t := by
    unfold s t
    rw [← Category.assoc,← Category.assoc]
    exact congrArg (· ≫ a) (stdSimplex.isTerminalObj₀.hom_ext _ _)
  let d := c.isPushout.desc s t e
  have sq : CommSq d c.ι p (squeeze n ≫ b) := by
    constructor
    apply c.isPushout.hom_ext
    · unfold d
      rw [← Category.assoc,← Category.assoc _ c.ι,c.inl_ι,c.isPushout.inl_desc]
      unfold s
      rw [Category.assoc,w.w,← Category.assoc,← Category.assoc]
      apply congrArg (· ≫ b)
      ext m x : 4
      apply stdSimplex.ext
      intro i
      have hz : stdSimplex.asOrderHom x.2.val i = 0 := by
        by_contra ht
        apply x.2.property
        rw [Set.eq_univ_iff_forall]
        intro j
        fin_cases j
        · exact Or.inr rfl
        · exact Or.inl ⟨i,by
            change stdSimplex.asOrderHom x.2.val i = (⟨1,by decide⟩ : Fin 2)
            simp only [Fin.ext_iff,Fin.val_zero] at ht ⊢; omega⟩
      change 0 = if stdSimplex.asOrderHom x.2.val i = 0 then 0 else _
      rw [ite_eq_left hz]
    · unfold d
      rw [← Category.assoc,← Category.assoc _ c.ι,c.inr_ι,c.isPushout.inr_desc]
      unfold t
      rw [Category.assoc,w.w,← Category.assoc,← Category.assoc]
      apply congrArg (· ≫ b)
      ext m x : 4
      apply stdSimplex.ext
      intro i
      change 0 = if stdSimplex.asOrderHom x.2 i = 0 then 0 else (0 : Fin (n+1))
      split <;> rfl
  have ht : start n ▷ Δ[1] ≫ sq.lift = t := by
    change ((curriedTensor SSet).map (start n)).app _ ≫ _ = _
    rw [← c.inr_ι,Category.assoc,sq.fac_left]
    exact c.isPushout.inr_desc _ _ _
  refine ⟨⟨finalTime n ≫ sq.lift,?_,?_⟩⟩
  · have hs : finalTime 0 ≫ r _ = 𝟙 Δ[0] := stdSimplex.isTerminalObj₀.hom_ext _ _
    have he := congrArg (finalTime 0 ≫ ·) ht
    unfold t at he
    rw [← Category.assoc _ _ a,hs,Category.id_comp] at he
    exact he
  · have he : finalTime n ≫ squeeze n = 𝟙 _ := by
      ext m x : 4
      apply stdSimplex.ext
      intro i
      rfl
    rw [Category.assoc,sq.fac_right,← Category.assoc,he,Category.id_comp]

lemma vertex_lift (h : ReedyFibrant W) (n : ℕ) :
    (monomorphisms SSet).rlp (W.map (vertex (op ⦋n⦌))) := by
  intro A B i mi
  have := start_anodyne n (pre W i) (h i mi)
  constructor
  intro u v w
  let a := SSet.yonedaEquiv.symm (show (maps W A).obj (op ⦋n⦌) from u)
  let b := SSet.yonedaEquiv.symm (show (maps W B).obj (op ⦋0⦌) from v)
  have sq : CommSq b (start n) (pre W i) a := by
    constructor
    apply SSet.yonedaEquiv.injective
    change i ≫ SSet.yonedaEquiv b =
      SSet.yonedaEquiv (stdSimplex.map (vertex (op ⦋n⦌)).unop ≫ a)
    unfold b a
    rw [← SSet.yonedaEquiv_naturality,Equiv.apply_symm_apply,Equiv.apply_symm_apply]
    exact w.w.symm
  refine ⟨⟨SSet.yonedaEquiv sq.lift,?_,?_⟩⟩
  · have e := congrArg SSet.yonedaEquiv sq.fac_right
    unfold a at e
    rw [Equiv.apply_symm_apply] at e
    exact e
  · have e := congrArg SSet.yonedaEquiv sq.fac_left
    unfold b start at e
    rw [← SSet.yonedaEquiv_naturality,Equiv.apply_symm_apply] at e
    exact e

lemma constant (h : ReedyFibrant W) (m : Index) : categorical (W.map (deg m)) := by
  have t : categorical (W.map (vertex m)) :=
    injective_test _ (vertex_lift h m.unop.len)
  apply (test_post _ _ t).mp
  rw [← W.map_comp,section_id,W.map_id]
  exact inner_test _ (innerAnodyneExtensions.of_isIso _)

lemma from_rows (s : AcyclicFactor categorical.{u}) :
    letI := simplicialModel s
    ReedyPairing.{u} → FrameFibrant W → ∀ {B : SSet.{u}} (S : B.Subcomplex),
      trivialMono S.ι → Local W S.ι := by
  let _ := simplicialModel s
  intro r h B S hi
  unfold Local
  rw [rlp_monomorphisms]
  rintro _ _ _ ⟨n⟩
  let j := incl S (SSet.boundary n)
  have he : Rowwise j := fun m => (weakEquivalence_iff _).mpr (row_test _ _ m hi)
  have t := r E facesE j inferInstance he
  exact lift_box _ _ (h j ⟨show Mono j by infer_instance,(weakEquivalence_iff _).mp t⟩)

theorem to_css (s : AcyclicFactor categorical.{u}) :
    letI := simplicialModel s
    ReedyPairing.{u} → FrameFibrant W → CompleteSegalSpace W := by
  let _ := simplicialModel s
  intro r h
  exact ⟨vertical h,
    fun _ _ h₀ hₙ => from_rows s r h _ (inner_le _ (innerAnodyneExtensions.horn_ι h₀ hₙ)),
    from_rows s r h _ (tip_test _)⟩

lemma horizontal (s : AcyclicFactor categorical.{u}) (h : CompleteSegalSpace W) :
    letI := simplicialModel s
    Horizontal (terminal.from W) := by
  let _ := simplicialModel s
  intro U V i mi hi
  have hp (n : ℕ) : Local W (relative i n).ι :=
    all_local _ h.segal h.complete ⟨show Mono _ by infer_instance,
      (weakEquivalence_iff _).mp (relative_weak (fun j => cofibration_iff j) i hi n)⟩
  constructor
  intro a b _
  refine ⟨⟨Assembly.Stage.lift a hp,?_,Subsingleton.elim _ _⟩⟩
  apply NatTrans.ext
  funext m
  exact (Assembly.Stage.tower a hp (m.unop.len+1)).src m.unop.len (Nat.lt_succ_self _)

lemma frame_of_quasi (X : SSet.{u}) (hx : Quasicategory X) : FrameFibrant (comparison X) := by
  intro U V i hi
  have : Mono i := hi.1
  constructor
  intro a b _
  have lt := (tested_quasi X).mpr hx (realization.map i) ⟨Support.mono i,hi.2⟩
  let sq : CommSq (descend a) (realization.map i) (terminal.from X) (terminal.from _) :=
    ⟨Subsingleton.elim _ _⟩
  have hsq : sq.HasLift := @HasLiftingProperty.sq_hasLift _ _ _ _ _ _ _ _ lt _ _ sq
  refine ⟨⟨transpose sq.lift,?_,Subsingleton.elim _ _⟩⟩
  erw [← right (i ≫ transpose sq.lift),descend_comp,left,sq.fac_left,right]

theorem of_css (s : AcyclicFactor categorical.{u}) :
    letI := simplicialModel s
    ReedyPairing.{u} → CompleteSegalSpace W → FrameFibrant W := by
  let _ := simplicialModel s
  intro r h
  have hc : ConstantRows W := fun m => (weakEquivalence_iff _).mpr (constant h.vertical m)
  have hz : JoyalTest (atZero W) := by
    rw [atZero_eq]
    exact test_comp (inner_test _ (innerAnodyneExtensions.of_isIso _))
      ((weakEquivalence_iff _).mp (r E facesE _ (mono_base W) hc))
  obtain ⟨Q,u,hu,hq⟩ := replacement (total W)
  let := spaceFactor.{u}
  let d := factorizationData (monomorphisms Space) (monomorphisms Space).rlp (transpose u)
  have q := frame_of_quasi _ hq
  have f : FrameFibrant d.Z := by
    have ep : frameFib d.p := antitone_rlp inf_le_left _ d.hp
    unfold FrameFibrant
    rw [Subsingleton.elim (terminal.from d.Z) (d.p ≫ terminal.from (comparison Q))]
    exact frameFib.comp_mem _ _ ep q
  have he : horizontalTests d.i := horizontalTests.of_postcomp _ _ (space_injective_test _ d.hp)
    (by rw [d.fac]; exact (frame_iff _).mp ((comparison_test _).mpr hu.2))
  have de : WeakEquivalence (d.i.app z) := by
    apply (weakEquivalence_iff _).mpr
    apply (test_post _ _ (fibrant_zero f)).mp
    exact (congrArg JoyalTest (natural_zero d.i)) ▸ (test_comp hz he)
  have cl : ConstantRows d.Z := fun m => (weakEquivalence_iff _).mpr (fibrant_deg f m)
  have hl := horizontal s h d.i d.hi ((detect hc cl d.i).mpr de)
  let sq : CommSq (𝟙 W) d.i (terminal.from W) (terminal.from _) :=
    ⟨Subsingleton.elim _ _⟩
  intro U V i hi
  have := f i hi
  constructor
  intro a b _
  let sk : CommSq (a ≫ d.i) i (terminal.from d.Z) (terminal.from _) :=
    ⟨Subsingleton.elim _ _⟩
  exact ⟨⟨sk.lift ≫ sq.lift,by rw [← Category.assoc,sk.fac_left,Category.assoc,
    sq.fac_left,Category.comp_id],Subsingleton.elim _ _⟩⟩

theorem frame_iff_css (s : AcyclicFactor categorical.{u}) :
    letI := simplicialModel s
    ReedyPairing.{u} → ∀ W : Space.{u}, FrameFibrant W ↔ CompleteSegalSpace W := by
  let _ := simplicialModel s
  intro r W
  exact ⟨to_css s r, of_css s r⟩

namespace Spine

/-- The subcomplex consisting of vertices and consecutive edges. -/
def chain (n : ℕ) : (Δ[n] : SSet.{u}).Subcomplex where
  obj _ := { x | ∀ i j, (stdSimplex.asOrderHom x i).val ≤ (stdSimplex.asOrderHom x j).val + 1 }
  map f _ hx i j := hx (f.unop.toOrderHom i) (f.unop.toOrderHom j)

variable {d : ℕ}
abbrev Seq (n d : ℕ) := (Δ[n] : SSet.{u}) _⦋d⦌

structure Cell (n : ℕ) where
  d : ℕ
  top : Seq.{u} n (d+2)
  strict : StrictMono top
  lead : (top 0).val + 1 = (top 1).val

abbrev lower (s : Cell.{u} n) : Seq.{u} n (s.d+1) := Δ[n].δ 1 s.top

lemma gap (s : Cell.{u} n) : ((lower s) 0).val + 1 < ((lower s) 1).val := by
  change (s.top 0).val + 1 < (s.top ⟨2,by omega⟩).val
  rw [s.lead]
  exact s.strict (show 1 < (⟨2,by omega⟩ : Fin (s.d+3)) from by
    change 1 < (2 : ℕ)
    decide)

lemma raise (x : Seq.{u} n (d+1)) (h : StrictMono x) (g : (x 0).val + 1 < (x 1).val) :
    ∃ s : Cell.{u} n, SSet.S.mk x = SSet.S.mk (lower s) := by
  let p : Fin (n+1) := ⟨(x 0).val+1,lt_trans g (x 1).isLt⟩
  let k := (1 : Fin (d+3))
  let y := Fin.insertNth (α := fun _ => Fin (n+1)) k p (fun i => x i)
  have hk : y k = p := Fin.insertNth_apply_same (α := fun _ => Fin (n+1)) _ _ _
  have hx (i) : y (k.succAbove i) = x i :=
    Fin.insertNth_apply_succAbove (α := fun _ => Fin (n+1)) _ _ _ _
  have h₀ : y 0 = x 0 := hx 0
  have one : k.val = 1 := rfl
  have hy : StrictMono y := by
    intro i j ij
    by_cases hj : j = k
    · subst j
      have ei : i = 0 := Fin.ext (by change i.val = 0; change i.val < k.val at ij; omega)
      rw [ei,h₀,hk]
      exact Nat.lt_succ_self _
    obtain ⟨j,rfl⟩ := Fin.exists_succAbove_eq hj
    rw [hx]
    by_cases hi : i = k
    · subst i
      rw [hk]
      have h₁ : (1 : Fin (d+2)) ≤ j := by
        by_contra ht
        have ej : j = 0 := Fin.ext (by change j.val = 0; change ¬1 ≤ j.val at ht; omega)
        subst j
        exact (show ¬k < k.succAbove 0 from by change ¬(1:ℕ) < 0; decide) ij
      exact lt_of_lt_of_le (show p < x 1 from g) (h.monotone h₁)
    obtain ⟨i,rfl⟩ := Fin.exists_succAbove_eq hi
    rw [hx]
    exact h (k.strictMono_succAbove.lt_iff_lt.mp ij)
  refine ⟨⟨d,stdSimplex.objMk ⟨y,hy.monotone⟩,hy,?_⟩,(SSet.S.ext_iff _ _).mpr ?_⟩
  · change (y 0).val + 1 = (y k).val
    rw [h₀,hk]
  · exact stdSimplex.ext _ _ (fun i => (hx i).symm)

lemma cover {x : Seq.{u} n d} (h : x ∈ Δ[n].nonDegenerate d)
    (b : x ∉ (chain n).obj _) :
    ∃ s : Cell.{u} n, SSet.S.mk x = SSet.S.mk s.top ∨ SSet.S.mk x = SSet.S.mk (lower s) := by
  have hx := (stdSimplex.mem_nonDegenerate_iff_strictMono _).mp h
  cases d with
  | zero =>
    apply False.elim
    apply b
    intro i j
    have e : i = j := @Subsingleton.elim (Fin 1) _ _ _
    rw [e]
    exact Nat.le_succ _
  | succ d =>
    have e : (x 0).val < (x 1).val := hx (show 0 < (1 : Fin (d+2)) from by
      change 0 < (1:ℕ)
      decide)
    rcases (show (x 0).val+1 ≤ (x 1).val from e).eq_or_lt with l|l
    · cases d with
      | zero =>
        apply False.elim
        apply b
        intro i j
        have a := hx.monotone (show i ≤ (1 : Fin 2) from by change i.val ≤ 1; exact Nat.le_of_lt_succ i.isLt)
        have c := hx.monotone (Fin.zero_le j)
        change (x i).val ≤ (x j).val + 1
        exact Nat.le_trans a (l.symm.trans_le (Nat.succ_le_succ c))
      | succ d => exact ⟨⟨d,x,hx,l⟩,Or.inl rfl⟩
    · obtain ⟨s,t⟩ := raise x hx l
      exact ⟨s,Or.inr t⟩

def matching (n : ℕ) : (chain.{u} n).PairingCore where
  ι := Cell.{u} n
  dim s := s.d + 1
  simplex := Cell.top
  index _ := 1
  nonDegenerate₁ s := (stdSimplex.mem_nonDegenerate_iff_strictMono _).mpr s.strict
  nonDegenerate₂ s := (stdSimplex.mem_nonDegenerate_iff_strictMono _).mpr
    (s.strict.comp (Fin.strictMono_succAbove 1))
  notMem₁ s b := (not_le_of_gt (gap s)) (b ⟨2,by change 2 < s.d+3; omega⟩ 0)
  notMem₂ s b := (not_le_of_gt (gap s)) (b 1 0)
  injective_type₁' := by
    rintro ⟨d,x,hx,lx⟩ ⟨e,y,hy,ly⟩ eq
    obtain rfl : d = e := by have : d+2 = e+2 := congrArg SSet.S.dim eq; omega
    obtain rfl : x = y := (SSet.S.ext_iff _ _).mp eq
    rfl
  injective_type₂' := by
    rintro ⟨d,x,hx,lx⟩ ⟨e,y,hy,ly⟩ eq
    obtain rfl : d = e := by have : d+1 = e+1 := congrArg SSet.S.dim eq; omega
    have h : Δ[n].δ 1 x = Δ[n].δ 1 y := (SSet.S.ext_iff _ _).mp eq
    have he (i : Fin (d+2)) : x ((1 : Fin (d+3)).succAbove i) =
        y ((1 : Fin (d+3)).succAbove i) := congrArg (fun z : Seq n (d+1) => z i) h
    obtain rfl : x = y := by
      apply stdSimplex.ext
      intro i
      by_cases hi : i = 1
      · subst i
        have h0 : x 0 = y 0 := he 0
        exact Fin.ext (by rw [← lx,← ly,h0])
      obtain ⟨j,rfl⟩ := Fin.exists_succAbove_eq hi
      exact he j
    rfl
  type₁_ne_type₂' := by
    rintro s ⟨d,y,hy,ly⟩ eq
    obtain rfl : d = s.d + 1 := Nat.succ.inj (congrArg SSet.S.dim eq.symm)
    have g := gap (⟨_,y,hy,ly⟩ : Cell n)
    have hl := s.lead
    rw [show s.top = lower ⟨_,y,hy,ly⟩ from (SSet.S.ext_iff _ _).mp eq] at hl
    exact g.ne hl
  surjective' t := cover t.nonDegenerate t.notMem

instance inner (n : ℕ) : (matching.{u} n).IsInner where
  ne_zero s := by
    change (1 : Fin ((Cell.d s)+3)) ≠ 0
    intro e
    exact Nat.one_ne_zero (congrArg Fin.val e)
  ne_last s := by
    change (1 : Fin ((Cell.d s)+3)) ≠ Fin.last _
    intro e
    have : 1 = Cell.d s + 2 := congrArg Fin.val e
    omega

def rank (n : ℕ) : (matching.{u} n).WeakRankFunction ℕ where
  rank s := n - ((Cell.top s) 0).val
  lt := by
    intro s t ⟨ne,le⟩ hd
    change Cell n at s t
    rcases s with ⟨d,x,hx,lx⟩
    rcases t with ⟨e,y,hy,ly⟩
    obtain rfl : d = e := Nat.succ.inj hd
    obtain ⟨f,hf,hδ⟩ := N.le_iff_exists_mono.mp le.le
    change ⦋d+1⦌ ⟶ ⦋d+2⦌ at f
    have : Mono f := hf
    obtain ⟨i,rfl⟩ := SimplexCategory.eq_δ_of_mono f
    change Δ[n].δ i y = Δ[n].δ 1 x at hδ
    have he (j : Fin (d+2)) : y (i.succAbove j) = x ((1 : Fin (d+3)).succAbove j) :=
      congrArg (fun z : Seq n (d+1) => z j) hδ
    by_cases hz : i = 0
    · subst i
      have hh : y 1 = x 0 := he 0
      change n - (x 0).val < n - (y 0).val
      rw [← hh]
      have := (y 1).isLt
      omega
    by_cases ho : i = 1
    · subst i
      exact (ne ((matching n).injective_type₂' ((SSet.S.ext_iff _ _).mpr hδ.symm))).elim
    have hl : 1 < i.val := by
      have a : i.val ≠ 0 := fun h => hz (Fin.ext h)
      have b : i.val ≠ 1 := fun h => ho (Fin.ext h)
      omega
    have eq₀ : y 0 = x 0 := by
      have e := he 0
      rw [Fin.succAbove_of_castSucc_lt i 0 (show 0 < i.val from by omega)] at e
      exact e
    have eq₁ : y 1 = x ⟨2,by omega⟩ := by
      have e := he 1
      rw [Fin.succAbove_of_castSucc_lt i 1 hl] at e
      exact e
    have g : (x 0).val + 1 < (x ⟨2,by omega⟩).val := gap ⟨_,x,hx,lx⟩
    rw [← eq₀,← eq₁] at g
    exact (g.ne ly).elim

lemma inclusion (n : ℕ) : innerAnodyneExtensions (chain.{u} n).ι := by
  have := (rank.{u} n).isRegular
  exact (matching n).pairing.innerAnodyneExtensions

/-- Restricting to a composable chain is a trivial Kan fibration.
The statement quantifies over chains of every finite length. -/
theorem local_chain (h : Segal W) (n : ℕ) : Local W (chain n).ι := by
  intro X Y j mj
  have he := inclusion.{u} n (pre (flip W) j) (innerFibration_iff _ |>.mp (Rezk.inner h mj))
  exact flip_lift he

end Spine

/-- The categorical test, the horizontal Reedy test and the explicit
vertical conditions describe the same fibrant objects. -/
theorem complete_segal (W : Space.{u}) : FrameFibrant W ↔ CompleteSegalSpace W :=
  frame_iff_css Smith.Closure.factor (tested_reedy Smith.Closure.factor) W

theorem fibrant_spine (h : FrameFibrant W) (n : ℕ) : Local W (Spine.chain n).ι :=
  Spine.local_chain ((complete_segal W).mp h).segal n

end Flang.Frames.Recognition.Rezk
end
end

#print axioms Flang.Frames.Recognition.Rezk.Cone.horn_test
#print axioms Flang.Frames.Recognition.Rezk.vertical
#print axioms Flang.Frames.Recognition.Rezk.all_local
#print axioms Flang.Frames.Recognition.Rezk.vertex_lift
#print axioms Flang.Frames.Recognition.Rezk.frame_iff_css
#print axioms Flang.Frames.Recognition.Rezk.Spine.inclusion
#print axioms Flang.Frames.Recognition.Rezk.Spine.local_chain
#print axioms Flang.Frames.Recognition.Rezk.complete_segal
#print axioms Flang.Frames.Recognition.Rezk.fibrant_spine
