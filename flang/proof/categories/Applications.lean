module

public import Mathlib.CategoryTheory.Profunctor.Bicategory
public import Mathlib.CategoryTheory.Bicategory.Coherence
public import Mathlib.CategoryTheory.Topos.Sheaf
public import Mathlib.CategoryTheory.Sites.CartesianClosed
public import Mathlib.CategoryTheory.Sites.LeftExact
public import Mathlib.CategoryTheory.Monoidal.Closed.FunctorToTypes
public import Mathlib.Algebra.Homology.DerivedCategory.ShortExact
public import Mathlib.Algebra.Homology.DerivedCategory.HomologySequence
public import Mathlib.AlgebraicTopology.Quasicategory.StrictSegal
public import Mathlib.AlgebraicTopology.SimplicialSet.NerveAdjunction
public import Mathlib.AlgebraicTopology.Quasicategory.Nerve
public import Mathlib.AlgebraicTopology.SimplicialSet.KanComplex

/-!
# Category constructions for the flang exercises

This independent check uses Mathlib's categories, not the flang kernel.
All sites, profunctors and complexes below are variables. For the bisimplicial
construction see Joyal and Tierney, Quasi-categories vs Segal spaces, §§3–4,
https://arxiv.org/abs/math/0607820. This file proves strict recovery.
Comparison.lean constructs the adjunction and proves the Quillen criterion
under explicit hypotheses on the model structures and Reedy coends.
-/
@[expose] public section

open CategoryTheory CategoryTheory.Limits CategoryTheory.Pretriangulated
noncomputable section
universe u v w

namespace Flang

namespace Relations
open CategoryTheory.Bicategory

-- In flang a distributor from A to B has arguments in Aᵒᵖ × B.
-- Mathlib curries the positive argument first, so it is a 1-cell B → A.
abbrev Distributor (A B : ProfCat.{u,u}) := Profunctor.{u} B A

variable {A B C D E : ProfCat.{u,u}}

def join (P : Distributor A B) (Q : Distributor B C) : Distributor A C :=
  Q.comp P

def regroup (P : Distributor A B) (Q : Distributor B C) (R : Distributor C D) :
    join (join P Q) R ≅ join P (join Q R) :=
  (R.associator Q P).symm

-- The two generating diagrams for unital composition by coends.
theorem pentagon (P : Distributor A B) (Q : Distributor B C)
    (R : Distributor C D) (S : Distributor D E) :
    Profunctor.whiskerRight P (S.associator R Q).hom ≫
      (S.associator (R.comp Q) P).hom ≫ S.whiskerLeft (R.associator Q P).hom =
      ((S.comp R).associator Q P).hom ≫ (S.associator R (Q.comp P)).hom :=
  Profunctor.pentagon S R Q P

theorem triangle (P : Distributor A B) (Q : Distributor B C) :
    (Q.associator (Profunctor.id (C := B)) P).hom ≫ Q.whiskerLeft P.leftUnitor.hom =
      Profunctor.whiskerRight P Q.rightUnitor.hom :=
  Profunctor.triangle Q P

variable {V : Type v} [Quiver.{w} V] (F : V ⥤q ProfCat.{u,u})
    {a b : FreeBicategory V} {s t : a ⟶ b}

/-- Structural pastings of any length and with any inserted units. The free
bicategory restricts the claim to structural arrows. Two arbitrary natural
transformations between the same profunctors need not be equal. -/
theorem coherence (p q : s ⟶ t) :
    (FreeBicategory.lift F).map₂ p = (FreeBicategory.lift F).map₂ q :=
  congrArg (fun z : s ⟶ t => (FreeBicategory.lift F).map₂ z) (Subsingleton.elim p q)

/-- Rewrite any bracketing to the canonical left-associated expression.
The common path can have arbitrary length, including zero. -/
def normal (f : a ⟶ b) : a ⟶ b :=
  let getTarget {X Y : a ⟶ b} (_ : X ⟶ Y) := Y
  getTarget ((FreeBicategory.normalizeUnitIso a b).hom.app f)

def comparePaths (h : normal s = normal t) : s ≅ t :=
  (FreeBicategory.normalizeUnitIso a b).app s ≪≫ eqToIso h ≪≫
    ((FreeBicategory.normalizeUnitIso a b).app t).symm

theorem canonical (h : normal s = normal t) (p : s ⟶ t) :
    (FreeBicategory.lift F).map₂ p =
    (FreeBicategory.lift F).map₂ (comparePaths h).hom :=
  coherence F p _

end Relations

namespace Sites
set_option synthInstance.maxHeartbeats 48000
set_option maxHeartbeats 480000

variable {C : Type u} [Category.{v} C] (J : GrothendieckTopology C)
abbrev Sections := Sheaf J (Type (max u v))

/-- The left exact reflection presents a Grothendieck topos.
No existence of a sheafification or a classifier is assumed. -/
structure Presentation where
  reflection : presheafToSheaf J (Type (max u v)) ⊣ sheafToPresheaf J (Type (max u v))
  leftExact : PreservesFiniteLimits (presheafToSheaf J (Type (max u v)))
  inclusion : (sheafToPresheaf J (Type (max u v))).FullyFaithful
  limits : HasLimitsOfSize.{max u v,max u v} (Sections J)
  colimits : HasColimitsOfSize.{max u v,max u v} (Sections J)
  closed : MonoidalClosed (Sections J)
  classifier : Subobject.Classifier (Sections J)

def present : Presentation J where
  reflection := sheafificationAdjunction _ _
  leftExact := inferInstance
  inclusion := Functor.FullyFaithful.ofFullyFaithful _
  limits := inferInstance
  colimits := by
    constructor
    intro I i
    constructor
    intro D
    let c := D ⋙ sheafToPresheaf J (Type (max u v))
    exact HasColimit.mk ⟨Sheaf.sheafifyCocone (colimit.cocone c),
      Sheaf.isColimitSheafifyCocone _ (colimit.isColimit c)⟩
  closed := inferInstance
  classifier := Sheaf.classifier J

variable {J} {F G : Sections J}

/-- The truth value of a subobject is a closed sieve, with its pullback
property and uniqueness for each monomorphism. -/
theorem classify (m : F ⟶ G) [Mono m] :
    ∃! χ : G ⟶ Sheaf.Ω J, IsPullback m
      ((Sheaf.isTerminalTerminal J Types.isTerminalPUnit).from F) χ (Sheaf.truth J) :=
  ⟨Sheaf.χ m, Sheaf.isPullback_χ_truth m, fun _ h => Sheaf.χ_unique m _ h⟩

theorem extend (P : Cᵒᵖ ⥤ Type (max u v)) (f : P ⟶ G.obj) :
    ∃! g : (presheafToSheaf J _).obj P ⟶ G,
      (sheafificationAdjunction J _).unit.app P ≫ g.hom = f := by
  let e := (sheafificationAdjunction J _).homEquiv P G
  exact ⟨e.symm f, e.apply_symm_apply f, fun g h => e.injective (h.trans (e.apply_symm_apply f).symm)⟩

end Sites

namespace Cones
open DerivedCategory
variable {C : Type u} [Category.{v} C] [Abelian C] [HasDerivedCategory.{w} C]

def triangle {K L : CochainComplex C ℤ} (f : K ⟶ L) : Triangle (DerivedCategory C) :=
  Q.mapTriangle.obj (CochainComplex.mappingCone.triangle f)

theorem distinguished_iff (T : Triangle (DerivedCategory C)) :
    T ∈ distTriang _ ↔ ∃ (K L : CochainComplex C ℤ) (f : K ⟶ L), Nonempty (T ≅ triangle f) :=
  mem_distTriang_iff T

theorem detects {K L : CochainComplex C ℤ} (f : K ⟶ L) :
    IsZero (triangle f).obj₃ ↔ QuasiIso f :=
  (Triangle.isZero₃_iff_isIso₁ _ (mappingCone_triangle_distinguished f)).trans
    (isIso_Q_map_iff_quasiIso C f)

/-- A morphism in the localization need not be given by a single chain
map on its chosen representatives. Complete it first, then find a cone. -/
theorem complete {X Y : DerivedCategory C} (u : X ⟶ Y) :
    ∃ (Z : DerivedCategory C) (g : Y ⟶ Z) (h : Z ⟶ X⟦(1 : ℤ)⟧),
      Triangle.mk u g h ∈ distTriang _ ∧
      (∃ (K L : CochainComplex C ℤ) (f : K ⟶ L), Nonempty (Triangle.mk u g h ≅ triangle f)) ∧
      (IsZero Z ↔ IsIso u) := by
  obtain ⟨Z,g,h,t⟩ := distinguished_cocone_triangle u
  exact ⟨Z,g,h,t,(distinguished_iff _).mp t,Triangle.isZero₃_iff_isIso₁ _ t⟩

theorem rotated {K L : CochainComplex C ℤ} (f : K ⟶ L) :
    (triangle f).rotate ∈ distTriang _ :=
  (rotate_distinguished_triangle _).mp (mappingCone_triangle_distinguished f)

theorem shortExact {S : ShortComplex (CochainComplex C ℤ)} (h : S.ShortExact) :
    triangleOfSES h ∈ distTriang _ ∧ Nonempty (triangleOfSES h ≅ triangle S.f) :=
  ⟨triangleOfSES_distinguished h, ⟨triangleOfSESIso h⟩⟩

end Cones

namespace Diagrams

-- A simplicial diagram of categories is a simplicial object in Cat.
-- Its degreewise nerve is bisimplicial. We can make the comparison over
-- any index category, without a dimension bound or choices of lifts.
variable {I : Type w} [Category.{v} I]

def rows : (I ⥤ Cat.{u,u}) ⥤ (I ⥤ SSet.{u}) :=
  (Functor.whiskeringRight I _ _).obj nerveFunctor

def maps (A B : I ⥤ Cat.{u,u}) :
    (A ⟶ B) ≃ (rows.obj A ⟶ rows.obj B) :=
  (nerveFunctor.fullyfaithful.whiskeringRight I).homEquiv

def reconstruct (X : I ⥤ SSet.{u}) := X ⋙ SSet.hoFunctor

/-- Membership can be checked one row at a time. The unit assembles the
comparisons into an isomorphism respecting every change of index. -/
theorem recognized (X : I ⥤ SSet.{u}) :
    rows.essImage X ↔ ∀ i, IsIso (nerveAdjunction.unit.app (X.obj i)) := by
  constructor
  · rintro ⟨A, ⟨e⟩⟩ i
    exact nerveAdjunction.isIso_unit_app_of_iso (X := A.obj i) (e.app i).symm
  · intro h
    let η : X ⟶ rows.obj (reconstruct X) := Functor.whiskerLeft X nerveAdjunction.unit
    have : ∀ i, IsIso (η.app i) := h
    have : IsIso η := NatIso.isIso_of_isIso_app η
    exact ⟨reconstruct X, ⟨(asIso η).symm⟩⟩

def recover (A : I ⥤ Cat.{u,u}) : reconstruct (rows.obj A) ≅ A :=
  Functor.isoWhiskerLeft A nerveFunctorCompHoFunctorIso

abbrev SimplicialDiagram := SimplexCategoryᵒᵖ ⥤ Cat.{u,u}

/-- Horizontally, every spine determines a unique simplex. -/
theorem strictRows (A : SimplicialDiagram.{u}) (i : SimplexCategoryᵒᵖ) :
    SSet.IsStrictSegal ((rows.obj A).obj i) := by
  change SSet.IsStrictSegal (nerve (A.obj i))
  infer_instance

theorem quasiRows (A : SimplicialDiagram.{u}) (i : SimplexCategoryᵒᵖ) :
    SSet.Quasicategory ((rows.obj A).obj i) := by
  have := strictRows A i
  infer_instance

/-- In a simplicial category the objects are constant in the enrichment
direction. This formulation allows a different numbering in each degree. -/
def Fixed (A : SimplicialDiagram.{u}) : Prop :=
  ∀ ⦃i j⦄ (f : i ⟶ j), Function.Bijective (A.map f).toFunctor.obj

theorem fixed_iff (A : SimplicialDiagram.{u}) :
    Fixed A ↔ ∀ ⦃i j⦄ (f : i ⟶ j),
      Function.Bijective (ConcreteCategory.hom (((rows.obj A).map f).app
        (Opposite.op (SimplexCategory.mk 0)))) := by
  constructor
  · intro h i j f
    let a := nerveEquiv (C := A.obj i)
    let b := nerveEquiv (C := A.obj j)
    have ee : ⇑(ConcreteCategory.hom (((rows.obj A).map f).app
        (Opposite.op (SimplexCategory.mk 0)))) = b.symm ∘ (A.map f).toFunctor.obj ∘ a := by
      funext x
      exact (b.symm_apply_eq.mpr rfl).symm
    rw [ee]
    exact b.symm.bijective.comp ((h f).comp a.bijective)
  · intro h i j f
    let a := nerveEquiv (C := A.obj i)
    let b := nerveEquiv (C := A.obj j)
    exact b.bijective.comp ((h f).comp a.symm.bijective)

end Diagrams

namespace Markings

open SSet SSet.HomotopyCategory
open scoped Simplicial

/-- A naturally marked quasi-category. We keep the predicate explicit so
a map of marked objects has a separate preservation obligation. -/
structure Marked (X : SSet.{u}) where
  quasi : Quasicategory X
  mark : ∀ {x y : X _⦋0⦌}, Edge x y → Prop
  sound : ∀ {x y : X _⦋0⦌} (e : Edge x y), mark e → IsIso (homMk e)
  saturated : ∀ {x y : X _⦋0⦌} (e : Edge x y), IsIso (homMk e) → mark e

variable {X Y : SSet.{u}}

def natural (q : Quasicategory X) : Marked X :=
  ⟨q,fun e => IsIso (homMk e),fun _ h => h,fun _ h => h⟩

theorem unique (M N : Marked X) : M = N := by
  have eq : @M.mark = @N.mark := by
    funext x y e
    exact propext ⟨fun h => N.saturated e (M.sound e h), fun h => M.saturated e (N.sound e h)⟩
  cases M
  cases N
  congr

def presentations (X : SSet.{u}) : Marked X ≃ Quasicategory X where
  toFun := Marked.quasi
  invFun := natural
  left_inv _ := unique _ _
  right_inv _ := rfl

theorem degenerate (M : Marked X) (x : X _⦋0⦌) : M.mark (Edge.id x) := by
  apply M.saturated
  rw [homMk_id]
  infer_instance

def Preserves (M : Marked X) (N : Marked Y) (f : X ⟶ Y) : Prop :=
  ∀ {x y : X _⦋0⦌} (e : Edge x y), M.mark e → N.mark (e.map f)

theorem preserves (M : Marked X) (N : Marked Y) (f : X ⟶ Y) : Preserves M N f := by
  intro x y e h
  have := M.sound e h
  apply N.saturated
  rw [← mapHomotopyCategory_map_homMk]
  exact (mapHomotopyCategory f).map_isIso _

def maps (M : Marked X) (N : Marked Y) : { f : X ⟶ Y // Preserves M N f } ≃ (X ⟶ Y) :=
  ⟨Subtype.val, fun f => ⟨f, preserves M N f⟩, fun _ => rfl, fun _ => rfl⟩

theorem compose (M : Marked X) {a b c : X _⦋0⦌}
    {f : Edge a b} {g : Edge b c} {h : Edge a c}
    (t : Edge.CompStruct f g h) (hf : M.mark f) (hg : M.mark g) : M.mark h := by
  apply M.saturated
  rw [← homMk_comp_homMk t]
  have := M.sound f hf
  have := M.sound g hg
  infer_instance

/-- Marking every edge is legitimate exactly when every morphism in
the homotopy category is invertible. This includes composites of
arbitrary length in the presentation of the homotopy category. -/
theorem allEdges (M : Marked X) :
    (∀ {x y : X _⦋0⦌} (e : Edge x y), M.mark e) ↔
      (∀ {a b : X.HomotopyCategory} (f : a ⟶ b), IsIso f) := by
  constructor
  · intro hm a b f
    induction f using HomotopyCategory.hom_rec with
    | homMk e => exact M.sound _ (hm e)
    | comp f g hf hg => infer_instance
  · intro hi x y e
    exact M.saturated e (hi _)

/-- Test whether a functor reflects equivalences, including functors
which are not full. -/
theorem reflects (M : Marked X) (N : Marked Y) (f : X ⟶ Y)
    [(mapHomotopyCategory f).ReflectsIsomorphisms]
    {x y : X _⦋0⦌} (e : Edge x y) : N.mark (e.map f) ↔ M.mark e := by
  refine ⟨fun h => ?_,preserves M N f e⟩
  have he := N.sound _ h
  rw [← mapHomotopyCategory_map_homMk] at he
  apply M.saturated
  exact @isIso_of_reflects_iso _ _ _ _ _ _ (homMk e) (mapHomotopyCategory f) he _

end Markings

namespace Frames
open MonoidalCategory SSet Opposite
open scoped Simplicial MonoidalCategory

/-- Nerve of the groupoid on the vertices of [n] with one arrow between
any two vertices. A simplex is an arbitrary list, not necessarily monotone. -/
def walking (n : SimplexCategory) : SSet.{u} where
  obj k := ULift.{u} (Fin (k.unop.len + 1) → Fin (n.len + 1))
  map f := TypeCat.ofHom (fun v => ⟨fun i => v.down (f.unop.toOrderHom i)⟩)
  map_id _ := rfl
  map_comp _ _ := rfl

def E : SimplexCategory ⥤ SSet.{u} where
  obj := walking
  map f := {
    app _ := TypeCat.ofHom (fun v => ⟨fun i => f.toOrderHom (v.down i)⟩)
    naturality _ _ _ := rfl }
  map_id _ := by ext; rfl
  map_comp _ _ := by ext; rfl

/-- Evaluate the Joyal–Tierney right adjoint t^! in the second direction.
The product in SSet is the cartesian monoidal tensor. -/
def row (X : SSet.{u}) (n : SimplexCategoryᵒᵖ) : SSet.{u} where
  obj m := (stdSimplex.obj m.unop ⊗ E.obj n.unop ⟶ X)
  map f := TypeCat.ofHom (fun x => (stdSimplex.map f.unop ⊗ₘ 𝟙 _) ≫ x)
  map_id _ := by ext x : 3; simp
  map_comp _ _ := by
    ext x : 3
    simp

def comparison (X : SSet.{u}) : SimplexCategoryᵒᵖ ⥤ SSet.{u} where
  obj := row X
  map g := {
    app m := TypeCat.ofHom (fun x => (𝟙 _ ⊗ₘ E.map g.unop) ≫ x)
    naturality _ _ _ := by
      ext x : 3
      rfl }
  map_id _ := by ext n x : 4; simp [row]; rfl
  map_comp _ _ := by
    ext n x : 4
    simp [row]; rfl

def insert (A : SSet.{u}) : A ⟶ A ⊗ E.obj ⦋0⦌ where
  app _ := TypeCat.ofHom (fun x => (x, ⟨fun _ => 0⟩))
  naturality _ _ _ := rfl

def forget (A : SSet.{u}) : A ⊗ E.obj ⦋0⦌ ⟶ A where
  app _ := TypeCat.ofHom (fun x => x.1)
  naturality _ _ _ := rfl

def point (A : SSet.{u}) : A ≅ A ⊗ E.obj ⦋0⦌ where
  hom := insert A
  inv := forget A
  hom_inv_id := by ext k x : 4; rfl
  inv_hom_id := by
    apply NatTrans.ext
    funext k
    apply ConcreteCategory.hom_ext
    intro x
    change (x.1, (⟨fun _ => 0⟩ : ULift.{u} (Fin (k.unop.len + 1) → Fin 1))) = x
    exact Prod.ext rfl (Subsingleton.elim _ _)

def zero (X : SSet.{u}) (m : SimplexCategoryᵒᵖ) :
    ((comparison X).obj (op ⦋0⦌)).obj m ≃ X.obj m :=
  ((point _).symm.homCongr (Iso.refl X)).trans SSet.yonedaEquiv

/-- Recover X as a simplicial set, including all face and degeneracy maps. -/
def recover (X : SSet.{u}) : (comparison X).obj (op ⦋0⦌) ≅ X :=
  NatIso.ofComponents (fun m => (zero X m).toIso) (by
    intro m k f
    ext x : 3
    change (stdSimplex.obj m.unop ⊗ E.obj ⦋0⦌ ⟶ X) at x
    change SSet.yonedaEquiv (insert _ ≫ (stdSimplex.map f.unop ⊗ₘ 𝟙 _) ≫ x) =
      X.map f (SSet.yonedaEquiv (insert _ ≫ x))
    exact (SSet.yonedaEquiv_naturality f.unop (insert _ ≫ x)).symm)

def transform {X Y : SSet.{u}} (f : X ⟶ Y) : comparison X ⟶ comparison Y where
  app _ := {
    app _ := TypeCat.ofHom (fun x => x ≫ f)
    naturality _ _ _ := rfl }
  naturality _ _ _ := by ext n x : 4; rfl

def frame : SSet.{u} ⥤ SimplexCategoryᵒᵖ ⥤ SSet.{u} where
  obj := comparison
  map := transform
  map_id _ := by
    ext n m x : 5
    exact Category.comp_id _
  map_comp _ _ := by ext n m x : 5; rfl

theorem natural {X Y : SSet.{u}} (f : X ⟶ Y) :
    (transform f).app (op ⦋0⦌) ≫ (recover Y).hom = (recover X).hom ≫ f := by
  ext m x : 4
  change (stdSimplex.obj m.unop ⊗ E.obj ⦋0⦌ ⟶ X) at x
  change SSet.yonedaEquiv (insert _ ≫ x ≫ f) = f.app m (SSet.yonedaEquiv (insert _ ≫ x))
  rw [← Category.assoc]
  exact SSet.yonedaEquiv_comp _ _

def retract :
    frame.{u} ⋙ (evaluation _ _).obj (op ⦋0⦌) ≅ 𝟭 SSet.{u} :=
  NatIso.ofComponents recover (by intro X Y f; exact natural f)

theorem faithful : frame.{u}.Faithful := by
  have := Functor.Faithful.of_iso (retract.{u}).symm
  exact Functor.Faithful.of_comp frame ((evaluation _ _).obj (op ⦋0⦌))

theorem detects {X Y : SSet.{u}} (f : X ⟶ Y) : IsIso (frame.map f) ↔ IsIso f := by
  constructor
  · intro h
    have hh : IsIso ((transform f).app (op ⦋0⦌)) := by
      change IsIso ((frame.map f).app _)
      infer_instance
    have eq : f = (recover X).inv ≫ (transform f).app (op ⦋0⦌) ≫ (recover Y).hom := by
      rw [natural, Iso.inv_hom_id_assoc]
    rw [eq]
    infer_instance
  · intro h
    infer_instance

end Frames
end Flang
end
end

#print axioms Flang.Frames.recover
#print axioms Flang.Frames.retract
#print axioms Flang.Frames.faithful
#print axioms Flang.Frames.detects
#print axioms Flang.Relations.pentagon
#print axioms Flang.Relations.triangle
#print axioms Flang.Relations.coherence
#print axioms Flang.Relations.canonical
#print axioms Flang.Sites.present
#print axioms Flang.Sites.classify
#print axioms Flang.Sites.extend
#print axioms Flang.Cones.detects
#print axioms Flang.Cones.complete
#print axioms Flang.Cones.rotated
#print axioms Flang.Cones.shortExact
#print axioms Flang.Diagrams.maps
#print axioms Flang.Diagrams.fixed_iff
#print axioms Flang.Diagrams.recognized
#print axioms Flang.Diagrams.recover
#print axioms Flang.Diagrams.strictRows
#print axioms Flang.Diagrams.quasiRows
#print axioms Flang.Markings.presentations
#print axioms Flang.Markings.degenerate
#print axioms Flang.Markings.maps
#print axioms Flang.Markings.compose
#print axioms Flang.Markings.allEdges
#print axioms Flang.Markings.reflects
