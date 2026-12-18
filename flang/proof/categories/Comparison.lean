module

public import Applications
public import Mathlib.CategoryTheory.LiftingProperties.Adjunction
public import Mathlib.AlgebraicTopology.ModelCategory.IsCofibrant
public import Mathlib.AlgebraicTopology.ModelCategory.Basic

/-!
# Comparing quasi-categories and complete Segal spaces

`adj` constructs the total-space adjunction of Joyal–Tierney, §2.
`Support.mono` and `projection_lift` do not require model structures.
`comparison_equivalence` proves the Quillen criterion under the explicit
model and Reedy hypotheses `Models` and `ReedyPairing`. Neither is an instance
supplied by this project. See https://arxiv.org/abs/math/0607820, §§2, 4.
-/
@[expose] public section

open CategoryTheory CategoryTheory.Limits MonoidalCategory SSet Opposite
open scoped Simplicial MonoidalCategory
noncomputable section
universe u

namespace Flang.Frames
abbrev Space := SimplexCategoryᵒᵖ ⥤ SSet.{u}
abbrev Index := SimplexCategoryᵒᵖ
abbrev Word (n m : Index) := (E.{u}.obj n.unop).obj m

abbrev Weight := SimplexCategory ⥤ SSet.{u}

/-- Two face presentations of one simplex have a common face presentation.
In particular the map from the latching object to D[n] is a monomorphism. -/
def Faces (D : Weight.{u}) : Prop :=
  ∀ {a b n : SimplexCategory} (f : a ⟶ n) (g : b ⟶ n),
    StrictMono f.toOrderHom → StrictMono g.toOrderHom →
    ∀ (m : Index) (x : (D.obj a).obj m) (y : (D.obj b).obj m),
    (D.map f).app m x = (D.map g).app m y →
    ∃ (k : SimplexCategory) (i : k ⟶ a) (j : k ⟶ b) (w : (D.obj k).obj m),
      StrictMono i.toOrderHom ∧ StrictMono j.toOrderHom ∧ i ≫ f = j ≫ g ∧
      (D.map i).app m w = x ∧ (D.map j).app m w = y

private theorem factorFace {a n k : SimplexCategory} (f : a ⟶ n)
    (hf : StrictMono f.toOrderHom) (e : Fin (k.len+1) ↪o Fin (n.len+1))
    (h : ∀ t, e t ∈ Set.range f.toOrderHom) :
    ∃ i : k ⟶ a, StrictMono i.toOrderHom ∧ ∀ t, f.toOrderHom (i.toOrderHom t) = e t := by
  choose i hi using h
  have si : StrictMono i := fun _ _ ht => hf.lt_iff_lt.mp (by rw [hi, hi]; exact e.strictMono ht)
  exact ⟨SimplexCategory.Hom.mk ⟨i, si.monotone⟩, si, hi⟩

/-- Enumerate exactly the labels occurring in the shared word, in increasing
order. Repetitions and arbitrary changes of direction are allowed in the word. -/
theorem facesE : Faces E.{u} := by
  intro a b n f g hf hg m x y h
  let v := fun t => f.toOrderHom (x.down t)
  have he (t) : v t = g.toOrderHom (y.down t) :=
    congrFun (congrArg ULift.down h) t
  let s := Finset.univ.image v
  have hs (t) : v t ∈ s := Finset.mem_image_of_mem v (Finset.mem_univ _)
  obtain ⟨r, hr⟩ := Nat.exists_eq_succ_of_ne_zero
    (Finset.card_pos.mpr (show s.Nonempty from ⟨_,hs 0⟩)).ne'
  let e := s.orderEmbOfFin hr
  have cover (t) : ∃ l, v l = e t := by
    have mem : e t ∈ s := (s.orderIsoOfFin hr t).property
    obtain ⟨l,_,hl⟩ := Finset.mem_image.mp mem
    exact ⟨l,hl⟩
  obtain ⟨i,hi,fi⟩ := factorFace (k := ⦋r⦌) f hf e (by
    intro t; obtain ⟨l,hl⟩ := cover t; exact ⟨x.down l,hl⟩)
  obtain ⟨j,hj,gj⟩ := factorFace (k := ⦋r⦌) g hg e (by
    intro t; obtain ⟨l,hl⟩ := cover t; exact ⟨y.down l,(he l).symm.trans hl⟩)
  let w := fun t => (s.orderIsoOfFin hr).symm ⟨v t,hs t⟩
  have hw (t) : e (w t) = v t :=
    congrArg Subtype.val ((s.orderIsoOfFin hr).apply_symm_apply ⟨v t,hs t⟩)
  refine ⟨⦋r⦌, i, j, ⟨w⟩, hi, hj, ?_, ?_, ?_⟩
  · ext t : 3
    exact (fi t).trans (gj t).symm
  · apply ULift.ext
    funext t
    exact hf.injective ((fi (w t)).trans (hw t))
  · apply ULift.ext
    funext t
    exact hg.injective ((gj (w t)).trans ((hw t).trans (he t)))

variable {W V : Space.{u}} {m k : Index}

theorem across (p : W ⟶ V) {a b : Index} (j : a ⟶ b) (m : Index) (x : (W.obj a).obj m) :
    (p.app b).app m ((W.map j).app m x) = (V.map j).app m ((p.app a).app m x) :=
  ConcreteCategory.congr_hom (NatTrans.congr_app (p.naturality j) m) x

namespace Weight
variable (D : Weight.{u})

/-- Representatives at horizontal degree m. Vertical degree n is integrated out. -/
structure Rep (W : Space.{u}) (m : Index) where
  n : Index
  x : (W.obj n).obj m
  v : (D.obj n.unop).obj m

inductive Slide (W : Space.{u}) (m : Index) : Rep D W m → Rep D W m → Prop where
  | along {a b : Index} (j : a ⟶ b) (x : (W.obj a).obj m) (v : (D.obj b.unop).obj m) :
      Slide W m ⟨b, (W.map j).app m x, v⟩ ⟨a, x, (D.map j.unop).app m v⟩

abbrev Cells (W : Space.{u}) (m : Index) := Quot (Slide D W m)

def act (W : Space.{u}) (f : m ⟶ k) : Cells D W m → Cells D W k :=
  Quot.lift (fun r => Quot.mk _ ⟨r.n, (W.obj r.n).map f r.x, (D.obj r.n.unop).map f r.v⟩) (by
    rintro _ _ ⟨j,x,v⟩
    dsimp
    rw [← NatTrans.naturality_apply (W.map j), ← NatTrans.naturality_apply (D.map j.unop)]
    exact Quot.sound (.along j _ _))

/-- The weighted coend of W(−, n) × D[n]. -/
def total (W : Space.{u}) : SSet.{u} where
  obj := Cells D W
  map f := TypeCat.ofHom (act D W f)
  map_id m := by
    ext x : 3
    induction x using Quot.inductionOn with
    | _ r =>
      change Quot.mk (Slide D W m) ⟨r.n, (W.obj r.n).map (𝟙 m) r.x, (D.obj r.n.unop).map (𝟙 m) r.v⟩ = Quot.mk _ r
      rw [(W.obj r.n).map_id, (D.obj r.n.unop).map_id]
      rfl
  map_comp {m k l} f g := by
    ext x : 3
    induction x using Quot.inductionOn with
    | _ r =>
      change Quot.mk (Slide D W _) ⟨r.n, (W.obj r.n).map (f ≫ g) r.x, (D.obj r.n.unop).map (f ≫ g) r.v⟩ = _
      rw [(W.obj r.n).map_comp, (D.obj r.n.unop).map_comp]
      rfl

def push (p : W ⟶ V) (m : Index) : Cells D W m → Cells D V m :=
  Quot.lift (fun r => Quot.mk _ ⟨r.n, (p.app r.n).app m r.x, r.v⟩) (by
    rintro _ _ ⟨j,x,v⟩
    dsimp
    rw [across p j m x]
    exact Quot.sound (.along j _ _))

def totalMap (p : W ⟶ V) : total D W ⟶ total D V where
  app m := TypeCat.ofHom (push D p m)
  naturality m k f := by
    ext x : 3
    induction x using Quot.inductionOn with
    | _ r =>
      change Quot.mk (Slide D V k) ⟨r.n, (p.app r.n).app k ((W.obj r.n).map f r.x), (D.obj r.n.unop).map f r.v⟩ = _
      rw [NatTrans.naturality_apply]
      rfl

def realization : Space.{u} ⥤ SSet.{u} where
  obj := total D
  map := totalMap D
  map_id _ := by
    ext m x : 4
    induction x using Quot.inductionOn
    rfl
  map_comp _ _ := by
    ext m x : 4
    induction x using Quot.inductionOn
    rfl

end Weight

/-- Joyal and Tierney's t! is the coend with the groupoid weight. -/
abbrev realization := Weight.realization E.{u}
abbrev total := Weight.total E.{u}
abbrev Slide := Weight.Slide E.{u}

variable {X Y : SSet.{u}}

namespace Support
variable {a b d : Index} (p : W ⟶ V) [Mono p]

def cut (W : Space.{u}) (j : a ⟶ b) (x : (W.obj a).obj m) : (W.obj b).obj m :=
  (W.map j).app m x

theorem twice (W : Space.{u}) (i : a ⟶ b) (j : b ⟶ d) (x : (W.obj a).obj m) :
    cut W j (cut W i x) = cut W (i ≫ j) x := by unfold cut; rw [W.map_comp]; rfl

theorem same (W : Space.{u}) (x : (W.obj a).obj m) : cut W (𝟙 a) x = x := by
  unfold cut
  rw [W.map_id]
  rfl

/-- A representative lifts on some face containing all its labels. -/
def Lifts (c : Weight.Cells E W m) (r : Weight.Rep E V m) : Prop :=
  ∃ (l : Index) (f : r.n ⟶ l) (_ : Mono f.unop) (w : Word.{u} l m) (x : (W.obj l).obj m),
    (E.map f.unop).app m w = r.v ∧ (p.app l).app m x = cut V f r.x ∧
    Quot.mk (Slide W m) ⟨l,x,w⟩ = c

/-- Shrink an arbitrary presentation to a face using the split epi–mono
factorization in the simplex category. -/
theorem shrink (j : a ⟶ b) (y : (V.obj a).obj m) (x : (W.obj b).obj m)
    (w : Word.{u} b m) (hx : (p.app b).app m x = cut V j y) :
    Lifts p (Quot.mk _ ⟨b,x,w⟩) ⟨a,y,(E.map j.unop).app m w⟩ := by
  let l := op (image j.unop)
  let f : a ⟶ l := (image.ι j.unop).op
  let g : l ⟶ b := (factorThruImage j.unop).op
  have := isSplitEpi_of_epi (factorThruImage j.unop)
  let s : b ⟶ l := (section_ (factorThruImage j.unop)).op
  have sg : g ≫ s = 𝟙 l := congrArg Quiver.Hom.op (IsSplitEpi.id (factorThruImage j.unop))
  have fg : f ≫ g = j := congrArg Quiver.Hom.op (image.fac j.unop)
  have h : (p.app l).app m (cut W s x) = cut V f y := by
    refine (across p s m x).trans ?_
    change cut V s ((p.app b).app m x) = _
    rw [hx, ← fg, twice, Category.assoc, sg, Category.comp_id]
  have e : cut W g (cut W s x) = x := by
    apply injective_of_mono ((p.app b).app m)
    refine (across p g m _).trans ?_
    change cut V g ((p.app l).app m (cut W s x)) = _
    rw [h, twice, fg, hx]
  refine ⟨l, f, (show Mono (image.ι j.unop) by infer_instance), (E.map g.unop).app m w,
    cut W s x, ?_, h, ?_⟩
  · rw [← fg]
    rfl
  · exact (Quot.sound (Weight.Slide.along (D := E) (W := W) g (cut W s x) w)).symm.trans
      (congrArg (fun t => Quot.mk (Slide W m) ⟨b,t,w⟩) e)

theorem spanWord (j : a ⟶ b) (f : a ⟶ d) (hf : Mono f.unop)
    (v : Word.{u} b m) (w : Word.{u} d m)
    (h : (E.map f.unop).app m w = (E.map j.unop).app m v) :
    ∃ (l : Index) (i : b ⟶ l) (t : d ⟶ l) (u : Word.{u} l m),
      j ≫ i = f ≫ t ∧ (E.map i.unop).app m u = v ∧ (E.map t.unop).app m u = w := by
  let s := Finset.univ.image v.down
  have hs (r) : v.down r ∈ s := Finset.mem_image_of_mem v.down (Finset.mem_univ _)
  obtain ⟨k, hk⟩ := Nat.exists_eq_succ_of_ne_zero
    (Finset.card_pos.mpr (show s.Nonempty from ⟨_,hs 0⟩)).ne'
  let e := s.orderEmbOfFin hk
  let i : ⦋k⦌ ⟶ b.unop := SimplexCategory.Hom.mk ⟨e, e.monotone⟩
  let u : Word.{u} (op ⦋k⦌) m := ⟨fun r => (s.orderIsoOfFin hk).symm ⟨v.down r,hs r⟩⟩
  have hu (r) : e (u.down r) = v.down r :=
    congrArg Subtype.val ((s.orderIsoOfFin hk).apply_symm_apply ⟨v.down r,hs r⟩)
  have he (r) : f.unop.toOrderHom (w.down r) = j.unop.toOrderHom (v.down r) :=
    congrFun (congrArg ULift.down h) r
  have factor (r) : ∃ t, f.unop.toOrderHom t = j.unop.toOrderHom (e r) := by
    have mem : e r ∈ s := (s.orderIsoOfFin hk r).property
    obtain ⟨q,_,hq⟩ := Finset.mem_image.mp mem
    exact ⟨w.down q, by rw [he, hq]⟩
  choose t ht using factor
  have inj := SimplexCategory.mono_iff_injective.mp hf
  have sm := f.unop.toOrderHom.monotone.strictMono_of_injective inj
  have mt : Monotone t := by
    intro x y le
    apply sm.le_iff_le.mp
    rw [ht,ht]
    exact j.unop.toOrderHom.monotone (e.monotone le)
  let t' : ⦋k⦌ ⟶ d.unop := SimplexCategory.Hom.mk ⟨t,mt⟩
  refine ⟨op ⦋k⦌, i.op, t'.op, u, ?_, ?_, ?_⟩
  · apply Quiver.Hom.unop_inj
    ext r : 3
    exact (ht r).symm
  · exact ULift.ext (funext hu)
  · apply ULift.ext
    funext r
    apply inj
    exact (ht (u.down r)).trans ((congrArg j.unop.toOrderHom (hu r)).trans (he r).symm)

theorem lift_slide (j : a ⟶ b) (y : (V.obj a).obj m) (v : Word.{u} b m)
    (c : Weight.Cells E W m) :
    Lifts p c ⟨b,cut V j y,v⟩ ↔ Lifts p c ⟨a,y,(E.map j.unop).app m v⟩ := by
  dsimp only [Lifts]
  constructor
  · rintro ⟨l,f,_,w,x,hv,hx,rfl⟩
    change (E.map f.unop).app m w = v at hv
    subst v
    exact shrink p (j ≫ f) y x w (hx.trans (twice V j f y))
  · rintro ⟨d,f,hf,w,x,hv,hx,rfl⟩
    obtain ⟨l,i,t,u,e,eu,ew⟩ := spanWord j f hf v w hv
    have h : (p.app l).app m (cut W t x) = cut V i (cut V j y) := by
      refine (across p t m x).trans ?_
      change cut V t ((p.app d).app m x) = _
      change (p.app d).app m x = cut V f y at hx
      rw [hx, twice, twice, e]
    have lifted := shrink p i (cut V j y) (cut W t x) u h
    have eq : Quot.mk (Slide W m) ⟨l,cut W t x,u⟩ = Quot.mk _ ⟨d,x,w⟩ :=
      (Quot.sound (Weight.Slide.along (D := E) (W := W) t x u)).trans
        (congrArg (fun r => Quot.mk (Slide W m) ⟨d,x,r⟩) ew)
    rw [eq,eu] at lifted
    exact lifted

def fiber (c : Weight.Cells E W m) : Weight.Cells E V m → Prop :=
  Quot.lift (Lifts p c) (by
    rintro _ _ ⟨j,y,v⟩
    exact propext (lift_slide p j y v c))

theorem fiber_iff (c d : Weight.Cells E W m) : fiber p c (Weight.push E p m d) ↔ d = c := by
  induction d using Quot.inductionOn with
  | _ r =>
    change Lifts p c ⟨r.n,(p.app r.n).app m r.x,r.v⟩ ↔ _
    constructor
    · rintro ⟨l,f,_,w,x,hv,hx,rfl⟩
      have ex : x = cut W f r.x :=
        injective_of_mono ((p.app l).app m) (hx.trans (across p f m r.x).symm)
      subst x
      exact ((Quot.sound (Weight.Slide.along (D := E) (W := W) f r.x w)).trans
        (congrArg (fun t => Quot.mk (Slide W m) ⟨r.n,r.x,t⟩) hv)).symm
    · rintro rfl
      exact ⟨r.n,𝟙 _,inferInstance,r.v,r.x,rfl,(same V _).symm,rfl⟩

/-- Injectivity survives the quotient. This does not require either model structure. -/
theorem mono (p : W ⟶ V) [Mono p] : Mono (realization.map p) := by
  rw [NatTrans.mono_iff_mono_app]
  intro m
  rw [mono_iff_injective]
  intro c d h
  change Weight.push E p m c = Weight.push E p m d at h
  exact (fiber_iff p d c).mp (by rw [h]; exact (fiber_iff p d d).mpr rfl)

end Support

def leg (W : Space.{u}) (n : Index) : W.obj n ⊗ E.obj n.unop ⟶ total W where
  app _ := TypeCat.ofHom (fun z => Quot.mk _ ⟨n,z.1,z.2⟩)
  naturality _ _ _ := rfl

def transpose (g : total W ⟶ X) : W ⟶ comparison X where
  app n := {
    app m := TypeCat.ofHom fun x =>
      (SSet.yonedaEquiv.symm x ⊗ₘ 𝟙 _) ≫ leg W n ≫ g
    naturality m k f := by
      ext x : 3
      change (SSet.yonedaEquiv.symm ((W.obj n).map f x) ⊗ₘ 𝟙 _) ≫ leg W n ≫ g =
        (_ ⊗ₘ 𝟙 _) ≫ (SSet.yonedaEquiv.symm x ⊗ₘ 𝟙 _) ≫ leg W n ≫ g
      have h : SSet.yonedaEquiv.symm ((W.obj n).map f x) =
          stdSimplex.map f.unop ≫ SSet.yonedaEquiv.symm x := by
        apply SSet.yonedaEquiv.injective
        rw [← SSet.yonedaEquiv_naturality, Equiv.apply_symm_apply, Equiv.apply_symm_apply]
        rfl
      rw [h]
      rfl }
  naturality a b j := by
    ext m x : 4
    change (_ : stdSimplex.obj m.unop ⊗ E.obj b.unop ⟶ X) = _
    ext k z : 4
    change g.app k (Quot.mk _ ⟨b, (SSet.yonedaEquiv.symm ((W.map j).app m x)).app k z.1, z.2⟩) =
      g.app k (Quot.mk _ ⟨a, (SSet.yonedaEquiv.symm x).app k z.1, (E.map j.unop).app k z.2⟩)
    have h : SSet.yonedaEquiv.symm ((W.map j).app m x) =
        SSet.yonedaEquiv.symm x ≫ W.map j := by
      apply SSet.yonedaEquiv.injective
      rw [SSet.yonedaEquiv_comp, Equiv.apply_symm_apply, Equiv.apply_symm_apply]
    rw [h]
    exact congrArg (g.app k) (Quot.sound (.along j _ _))

def sample {n : Index} (a : ((comparison X).obj n).obj m) (v : Word.{u} n m) : X.obj m :=
  a.app m (stdSimplex.objEquiv.symm (𝟙 _),v)

def descend (h : W ⟶ comparison X) : total W ⟶ X where
  app m := TypeCat.ofHom <| Quot.lift (fun r : Weight.Rep E W m => sample ((h.app r.n).app m r.x) r.v) (by
    rintro _ _ ⟨j,x,v⟩
    rw [across h j m x]
    rfl)
  naturality m k f := by
    ext x : 3
    induction x using Quot.inductionOn with
    | _ r =>
      change sample ((h.app r.n).app k ((W.obj r.n).map f r.x)) ((E.obj r.n.unop).map f r.v) =
        X.map f (sample ((h.app r.n).app m r.x) r.v)
      rw [NatTrans.naturality_apply (h.app r.n) f r.x]
      let a : stdSimplex.obj m.unop ⊗ E.obj r.n.unop ⟶ X := (h.app r.n).app m r.x
      let z : (stdSimplex.obj m.unop ⊗ E.obj r.n.unop).obj m :=
        (stdSimplex.objEquiv.symm (𝟙 _),r.v)
      refine Eq.trans ?_ (NatTrans.naturality_apply a f z)
      change a.app k (stdSimplex.objEquiv.symm (𝟙 _ ≫ f.unop), _) =
        a.app k (stdSimplex.objEquiv.symm (f.unop ≫ 𝟙 _), _)
      rw [Category.id_comp, Category.comp_id]
      rfl

theorem left (g : total W ⟶ X) : descend (transpose g) = g := by
  ext m x : 4
  induction x using Quot.inductionOn with
  | _ r =>
    change g.app m (Quot.mk (Slide W m) ⟨r.n,
      SSet.yonedaEquiv (SSet.yonedaEquiv.symm r.x), r.v⟩) = g.app m (Quot.mk _ r)
    rw [Equiv.apply_symm_apply]

theorem right (h : W ⟶ comparison X) : transpose (descend h) = h := by
  ext n m x : 5
  change (_ : stdSimplex.obj m.unop ⊗ E.obj n.unop ⟶ X) = _
  ext k z : 4
  change sample ((h.app n).app k ((W.obj n).map (stdSimplex.objEquiv z.1).op x)) z.2 =
    ((h.app n).app m x).app k z
  rw [NatTrans.naturality_apply (h.app n)]
  change ((h.app n).app m x).app k
    (stdSimplex.objEquiv.symm (𝟙 _ ≫ stdSimplex.objEquiv z.1), z.2) = _
  rw [Category.id_comp, Equiv.symm_apply_apply]
  rfl

def correspondence (W : Space.{u}) (X : SSet.{u}) :
    (total W ⟶ X) ≃ (W ⟶ comparison X) :=
  ⟨transpose, descend, left, right⟩

def adj : realization.{u} ⊣ frame := Adjunction.mkOfHomEquiv {
  homEquiv := correspondence
  homEquiv_naturality_left_symm := by
    intro W V X p h
    ext m x : 4
    induction x using Quot.inductionOn
    rfl
  homEquiv_naturality_right := by intros; rfl }

abbrev z : Index := op ⦋0⦌

def deg (n : Index) : z ⟶ n := (SimplexCategory.const _ _ 0).op

def vertex (n : Index) : n ⟶ z := (SimplexCategory.const _ _ 0).op

theorem deg_unique {n : Index} (j : z ⟶ n) : j = deg n := by
  apply Quiver.Hom.unop_inj
  ext i : 3
  exact Subsingleton.elim (α := Fin 1) _ _

theorem section_id (n : Index) : deg n ≫ vertex n = 𝟙 z :=
  (deg_unique _).trans (deg_unique _).symm

abbrev flat (A : SSet.{u}) : Space.{u} := (Functor.const Index).obj A

def base (W : Space.{u}) : flat (W.obj z) ⟶ W where
  app n := W.map (deg n)
  naturality a b j := by
    change 𝟙 _ ≫ _ = W.map (deg a) ≫ W.map j
    rw [Category.id_comp, ← W.map_comp, deg_unique (deg a ≫ j)]

def atZero (W : Space.{u}) : W.obj z ⟶ total W where
  app _ := TypeCat.ofHom (fun x => Quot.mk _ ⟨z,x,⟨fun _ => 0⟩⟩)
  naturality _ _ _ := rfl

def collapse (A : SSet.{u}) : total (flat A) ≅ A where
  hom := {
    app _ := TypeCat.ofHom (Quot.lift (fun r => r.x) (by rintro _ _ ⟨_,_,_⟩; rfl))
    naturality _ _ _ := by
      ext x : 3
      induction x using Quot.inductionOn
      rfl }
  inv := atZero (flat A)
  hom_inv_id := by
    ext m x : 4
    induction x using Quot.inductionOn with
    | _ r => exact (Quot.sound (Weight.Slide.along (D := E) (W := flat A) (deg r.n) r.x r.v)).symm
  inv_hom_id := by ext m x : 4; rfl

theorem atZero_eq (W : Space.{u}) :
    atZero W = (collapse (W.obj z)).inv ≫ realization.map (base W) := by
  have e : deg z = 𝟙 z := (deg_unique _).symm
  ext m x : 4
  change _ = Quot.mk (Slide W m) ⟨z, (W.map (deg z)).app m x, ⟨fun _ => 0⟩⟩
  rw [e, W.map_id]
  rfl

theorem evaluate (h : W ⟶ comparison X) :
    atZero W ≫ descend h = h.app z ≫ (recover X).hom := by ext m x : 4; rfl

open HomotopicalAlgebra MorphismProperty

section
variable {C : Type*} [Category* C] [ModelCategory C] {A B D : C}

theorem pre (i : A ⟶ B) (p : B ⟶ D) [WeakEquivalence i] :
    WeakEquivalence (i ≫ p) ↔ WeakEquivalence p :=
  ⟨fun _ => weakEquivalence_of_precomp i p, fun _ => by infer_instance⟩

theorem post (i : A ⟶ B) (p : B ⟶ D) [WeakEquivalence p] :
    WeakEquivalence (i ≫ p) ↔ WeakEquivalence i :=
  ⟨fun _ => weakEquivalence_of_postcomp i p, fun _ => by infer_instance⟩

/-- A split map is a weak equivalence if its associated idempotent is. -/
theorem split (s : A ⟶ B) (p : B ⟶ A) (e : s ≫ p = 𝟙 A) [WeakEquivalence (p ≫ s)] :
    WeakEquivalence s := by
  let r : RetractArrow s (p ≫ s) :=
    { i := Arrow.homMk s (𝟙 B) (by simp [← Category.assoc, e])
      r := Arrow.homMk p (𝟙 B)
      retract := by ext <;> simp [e] }
  exact (weakEquivalence_iff s).2
    (of_retract r ((weakEquivalence_iff _).1 inferInstance))

/-- Testing against fibrations with fibrant codomain suffices.
Factor through two fibrant replacements and split the resulting fibration. -/
theorem test (j : A ⟶ B)
    (lift : ∀ {P Q : C} (p : P ⟶ Q), Fibration p → IsFibrant Q → HasLiftingProperty j p) :
    WeakEquivalence j := by
  let y := factorizationData (trivialCofibrations C) (fibrations C) (terminal.from B)
  have : Cofibration y.i := (cofibration_iff _).2 y.hi.1
  have : WeakEquivalence y.i := (weakEquivalence_iff _).2 y.hi.2
  have fy := (isFibrant_iff_of_isTerminal y.p terminalIsTerminal).2
    ((fibration_iff _).2 y.hp)
  let x := factorizationData (trivialCofibrations C) (fibrations C) (j ≫ y.i)
  have : Fibration x.p := (fibration_iff _).2 x.hp
  have : WeakEquivalence x.i := (weakEquivalence_iff _).2 x.hi.2
  have := lift x.p inferInstance fy
  let sq : CommSq x.i j x.p y.i := ⟨x.fac⟩
  let t : CommSq sq.lift y.i x.p (𝟙 _) := ⟨by simp⟩
  have e : x.i ≫ x.p ≫ t.lift = x.i := by rw [← Category.assoc, x.fac]; simp
  have := weakEquivalence_of_precomp_of_fac e
  have := split t.lift x.p (by simp)
  have : WeakEquivalence sq.lift := by
    rw [← show y.i ≫ t.lift = sq.lift by simp]
    infer_instance
  exact weakEquivalence_of_postcomp_of_fac (show j ≫ sq.lift = x.i by simp)

end

/-- The categorical interval J is the nerve of the walking isomorphism. -/
abbrev J : SSet.{u} := E.obj ⦋1⦌

def project (A : SSet.{u}) : A ⊗ J ⟶ A where
  app _ := TypeCat.ofHom Prod.fst
  naturality _ _ _ := rfl

/-- A map into J amounts to choosing a colour for every vertex. -/
def paint {A : SSet.{u}} (g : Y ⟶ A) (c : Y.obj z → Fin 2) : Y ⟶ A ⊗ J where
  app m := TypeCat.ofHom (fun y =>
    (g.app m y, ⟨fun i => c (Y.map (SimplexCategory.const _ _ i).op y)⟩))
  naturality m k j := by
    apply ConcreteCategory.hom_ext
    intro y
    apply Prod.ext
    · exact NatTrans.naturality_apply g j y
    apply ULift.ext
    funext i
    change c (Y.map (SimplexCategory.const _ _ i).op (Y.map j y)) = _
    rw [← ConcreteCategory.comp_apply, ← Y.map_comp]
    rfl

theorem projection_lift (A : SSet.{u}) (i : X ⟶ Y) [Mono i] :
    HasLiftingProperty i (project A) := by
  constructor
  intro f g sq
  let d : X.obj z → Fin 2 := fun x => (f.app z x).2.down 0
  let c := Function.extend (i.app z) d (fun _ => 0)
  have hc (x : X.obj z) : c (i.app z x) = d x :=
    (injective_of_mono (i.app z)).extend_apply _ _ _
  refine ⟨⟨⟨paint g c, ?_, ?_⟩⟩⟩
  · apply NatTrans.ext
    funext m
    apply ConcreteCategory.hom_ext
    intro x
    apply Prod.ext
    · exact ConcreteCategory.congr_hom (NatTrans.congr_app sq.w.symm m) x
    apply ULift.ext
    funext r
    let j : m ⟶ z := (SimplexCategory.const _ _ r).op
    change c (Y.map j (i.app m x)) = (f.app m x).2.down r
    rw [← NatTrans.naturality_apply i, hc]
    unfold d
    rw [NatTrans.naturality_apply f]
    rfl
  · ext m y : 4
    rfl

theorem interval [ModelCategory SSet.{u}]
    (cof : ∀ {A B : SSet.{u}} (i : A ⟶ B), Cofibration i ↔ Mono i) (A : SSet.{u}) :
    WeakEquivalence (project A) := by
  suffices h : trivialFibrations SSet.{u} (project A) from
    ((mem_trivialFibrations_iff _).1 h).2
  rw [← cofibrations_rlp]
  intro X Y i hi
  have := (cof i).mp ((cofibration_iff _).mpr hi)
  exact projection_lift _ _

def endAt (A : SSet.{u}) (i : Fin 2) : A ⟶ A ⊗ J where
  app _ := TypeCat.ofHom (fun x => (x,⟨fun _ => i⟩))
  naturality _ _ _ := rfl

/-- At time zero all vertices go to the base point. At time one each
vertex retains its label. A mixed word interpolates on higher simplices. -/
def deform (n : Index) (t : J.{u}.obj m) :
    stdSimplex.obj m.unop ⊗ E.obj n.unop ⟶ stdSimplex.obj m.unop ⊗ E.obj n.unop where
  app _ := TypeCat.ofHom (fun a =>
    (a.1, ⟨fun i => if t.down ((stdSimplex.objEquiv a.1).toOrderHom i) = 0
      then 0 else a.2.down i⟩))
  naturality _ _ _ := by ext a : 3; rfl

def contraction (X : SSet.{u}) (n : Index) : row X n ⊗ J ⟶ row X n where
  app _ := TypeCat.ofHom (fun a => deform n a.2 ≫ a.1)
  naturality _ _ _ := by ext a : 3; rfl

theorem contract_one (X : SSet.{u}) (n : Index) :
    endAt (row X n) 1 ≫ contraction X n = 𝟙 _ := by
  ext m x : 4
  change (_ : stdSimplex.obj m.unop ⊗ E.obj n.unop ⟶ X) = _
  ext k a : 4
  rfl

theorem contract_zero (X : SSet.{u}) (n : Index) :
    endAt (row X n) 0 ≫ contraction X n =
      (comparison X).map (vertex n) ≫ (comparison X).map (deg n) := by
  ext m x : 4
  change (_ : stdSimplex.obj m.unop ⊗ E.obj n.unop ⟶ X) = _
  ext k a : 4
  rfl

variable [ModelCategory SSet.{u}]

def ConstantRows (W : Space.{u}) : Prop :=
  ∀ n : Index, WeakEquivalence (W.map (deg n))

theorem constant_frame (interval : ∀ A : SSet.{u}, WeakEquivalence (project A))
    (X : SSet.{u}) : ConstantRows (comparison X) := by
  intro n
  have ends (i : Fin 2) : WeakEquivalence (endAt (row X n) i) := by
    have := interval (row X n)
    exact weakEquivalence_of_postcomp_of_fac
      (show endAt (row X n) i ≫ project _ = 𝟙 _ by ext m x : 4; rfl)
  have w₁ := ends 1
  have hc : WeakEquivalence (contraction X n) := weakEquivalence_of_precomp_of_fac (contract_one X n)
  have w₀ := ends 0
  have : WeakEquivalence ((comparison X).map (vertex n) ≫ (comparison X).map (deg n)) := by
    rw [← contract_zero]
    exact (@pre _ _ _ _ _ _ (endAt (row X n) 0) (contraction X n) w₀).2 hc
  exact split ((comparison X).map (deg n)) ((comparison X).map (vertex n))
    (by rw [← (comparison X).map_comp, section_id, (comparison X).map_id])

omit [ModelCategory SSet.{u}] in
theorem mono_base (W : Space.{u}) : Mono (base W) := by
  have (n : Index) : Mono ((base W).app n) := by
    change Mono (W.map (deg n))
    have h : W.map (deg n) ≫ W.map (vertex n) = 𝟙 _ := by
      rw [← W.map_comp, section_id, W.map_id]
    exact mono_of_mono_fac h
  exact NatTrans.mono_of_mono_app _

def Rowwise (i : W ⟶ V) : Prop := ∀ n : Index, WeakEquivalence (i.app n)

theorem detect (a : ConstantRows W) (b : ConstantRows V) (q : W ⟶ V) :
    Rowwise q ↔ WeakEquivalence (q.app z) := by
  refine ⟨fun h => h z, fun e n => ?_⟩
  have := a n
  have := b n
  rw [← pre (W.map (deg n)), q.naturality]
  exact (post _ _).2 e

/-- A horizontal Reedy fibration has the RLP against rowwise trivial monos. -/
def Horizontal (q : W ⟶ V) : Prop :=
  ∀ {A B : Space.{u}} (i : A ⟶ B), Mono i → Rowwise i → HasLiftingProperty i q

/-- The Reedy coend principle, for arbitrary weights with compatible faces.
The horizontal model has monos as cofibrations and rowwise weak equivalences.
This is kept explicit because Mathlib has no such instance here. -/
def ReedyPairing : Prop :=
  ∀ (D : Weight.{u}), Faces D → ∀ {W V : Space.{u}} (i : W ⟶ V), Mono i →
    Rowwise i → WeakEquivalence ((Weight.realization D).map i)

variable [ModelCategory Space.{u}]

/-- The properties of the two model structures used below. `localize` and
`between` express the horizontal localization description of the Rezk model. -/
structure Models : Prop where
  joyal : ∀ X : SSet.{u}, IsFibrant X ↔ Quasicategory X
  sCof : ∀ {A B : SSet.{u}} (i : A ⟶ B), Cofibration i ↔ Mono i
  bCof : ∀ {A B : Space.{u}} (i : A ⟶ B), Cofibration i ↔ Mono i
  constant : ∀ W : Space.{u}, IsFibrant W → ConstantRows W
  localize : ∀ {W V : Space.{u}} (q : W ⟶ V), Horizontal q →
    ConstantRows W → IsFibrant V → Fibration q
  between : ∀ {W V : Space.{u}} (q : W ⟶ V), IsFibrant W → IsFibrant V →
    (WeakEquivalence q ↔ Rowwise q)

variable (M : Models.{u}) (R : ReedyPairing.{u})

include M R

theorem sendsFib (p : X ⟶ Y) [Fibration p] [IsFibrant Y] :
    Fibration (frame.map p) := by
  have hor {P Q : SSet.{u}} (f : P ⟶ Q) [Fibration f] : Horizontal (frame.map f) := by
    intro A B i mi ri
    have : Cofibration (realization.map i) := (M.sCof _).2 (Support.mono i)
    have : WeakEquivalence (realization.map i) := R E facesE i mi ri
    rw [← adj.hasLiftingProperty_iff]
    infer_instance
  have tr : IsTerminal (frame.obj (⊤_ SSet.{u})) := by
    letI := adj.isRightAdjoint
    exact IsTerminal.isTerminalObj frame _ terminalIsTerminal
  have ht : IsFibrant (frame.obj (⊤_ SSet.{u})) :=
    (isFibrant_iff_of_isTerminal (𝟙 _) tr).2 inferInstance
  have ty := (isFibrant_iff Y).1 inferInstance
  have fy := (isFibrant_iff_of_isTerminal (frame.map (terminal.from Y)) tr).2
    (M.localize _ (hor _) (constant_frame (interval M.sCof) Y) ht)
  exact M.localize _ (hor p) (constant_frame (interval M.sCof) X) fy

theorem leftAcyclic (i : W ⟶ V) [Cofibration i] [WeakEquivalence i] :
    WeakEquivalence (realization.map i) := by
  apply test
  intro P Q p hp hQ
  rw [adj.hasLiftingProperty_iff]
  have := sendsFib M R p
  infer_instance

theorem unitWeak (W : Space.{u}) [IsFibrant W] : WeakEquivalence (atZero W) := by
  rw [atZero_eq]
  exact (pre _ _).2 (R E facesE _ (mono_base W) (M.constant W inferInstance))

theorem frameFibrant (X : SSet.{u}) [IsFibrant X] : IsFibrant (comparison X) := by
  have := (isFibrant_iff X).1 inferInstance
  let _ := adj.isRightAdjoint
  have : IsFibrant (⊤_ SSet.{u}) := (isFibrant_iff_of_isTerminal (𝟙 _) terminalIsTerminal).2 inferInstance
  exact (isFibrant_iff_of_isTerminal (frame.map (terminal.from X))
    (IsTerminal.isTerminalObj frame _ terminalIsTerminal)).2 (sendsFib M R _)

theorem descendFibrant [IsFibrant W] [IsFibrant X] (q : W ⟶ comparison X) :
    WeakEquivalence (descend q) ↔ WeakEquivalence q := by
  have f := frameFibrant M R X
  have := unitWeak M R W
  rw [← pre (atZero W), evaluate, post, M.between q inferInstance f,
    detect (M.constant W inferInstance) (constant_frame (interval M.sCof) X)]

omit M R [ModelCategory SSet.{u}] [ModelCategory Space.{u}] in
theorem descend_comp (i : W ⟶ V) (q : V ⟶ comparison X) :
    descend (i ≫ q) = realization.map i ≫ descend q := by
  ext m x : 4
  induction x using Quot.inductionOn
  rfl

theorem criterion [IsFibrant X] (q : W ⟶ comparison X) :
    WeakEquivalence (descend q) ↔ WeakEquivalence q := by
  have f := frameFibrant M R X
  let d := factorizationData (trivialCofibrations Space.{u}) (fibrations Space.{u}) q
  have : Fibration d.p := (fibration_iff _).2 d.hp
  have := isFibrant_of_fibration d.p
  have : WeakEquivalence d.i := (weakEquivalence_iff _).2 d.hi.2
  have : Cofibration d.i := (cofibration_iff _).2 d.hi.1
  have := leftAcyclic M R d.i
  rw [← d.fac, descend_comp, pre d.i]
  exact (pre (realization.map d.i) (descend d.p)).trans (descendFibrant M R d.p)

/-- Every space is cofibrant. We give the adjunction criterion for every
domain W, with no cofibrancy premise. -/
structure QuillenEquivalence : Prop where
  cof : ∀ {W V : Space.{u}} (i : W ⟶ V), Cofibration i → Cofibration (realization.map i)
  trivial : ∀ {W V : Space.{u}} (i : W ⟶ V), Cofibration i → WeakEquivalence i →
    WeakEquivalence (realization.map i)
  iff_transpose : ∀ {W : Space.{u}} {X : SSet.{u}} (g : realization.obj W ⟶ X),
    Quasicategory X → (WeakEquivalence g ↔ WeakEquivalence (adj.homEquiv W X g))

/-- Joyal–Tierney 4.12 relative to the model-theoretic inputs above. -/
theorem comparison_equivalence : QuillenEquivalence.{u} where
  cof i ci := by
    have := (M.bCof i).1 ci
    exact (M.sCof _).2 (Support.mono i)
  trivial i _ _ := leftAcyclic M R i
  iff_transpose {W X} g hx := by
    have := (M.joyal X).2 hx
    change total W ⟶ X at g
    have e := criterion M R (transpose g)
    rw [left] at e
    exact e

end Flang.Frames
end
end

#print axioms Flang.Frames.Support.mono
#print axioms Flang.Frames.projection_lift
#print axioms Flang.Frames.adj
#print axioms Flang.Frames.facesE
#print axioms Flang.Frames.constant_frame
#print axioms Flang.Frames.comparison_equivalence
