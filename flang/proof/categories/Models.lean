module

public import Filling
public import Mathlib.AlgebraicTopology.SimplicialSet.PushoutProduct
public import Mathlib.CategoryTheory.LiftingProperties.ParametrizedAdjunction

/-!
# Detecting weak equivalences of fibrant simplicial spaces

The lifting property against monomorphisms passing the frame tests implies
homotopical constancy. This is obtained by splitting the mono part of the
unit and contracting the complementary map, without a model category instance.
-/

@[expose] public section

open CategoryTheory CategoryTheory.Limits MonoidalCategory SSet Opposite
open CategoryTheory.MorphismProperty HomotopicalAlgebra
open scoped Simplicial MonoidalCategory
noncomputable section
universe u

namespace Flang.Frames.Recognition

variable {W V : Space.{u}}

abbrev frameFib := (monomorphisms Space.{u} ⊓ horizontalTests).rlp
abbrev FrameFibrant (W : Space.{u}) := frameFib (terminal.from W)

/-- A lift over the two ends of the interval contracts a section in every row. -/
theorem injective_rows (p : W ⟶ V) (hp : (monomorphisms Space.{u}).rlp p) (n : Index) :
    JoyalTest (p.app n) := by
  obtain ⟨s,e⟩ := sectionOfRlp p hp
  have := hp (rim W) ((NatTrans.mono_iff_mono_app (rim W)).2 (fun n => boundary_mono (W.obj n)))
  have sq : CommSq (both (p ≫ s)) (rim W) p (dropTime W ≫ p) := by
    constructor
    apply NatTrans.ext
    funext k
    exact sideSquare ((p ≫ s).app k) (p.app k)
      (NatTrans.congr_app (show (p ≫ s) ≫ p = p by rw [Category.assoc,e,Category.comp_id]) k)
  have a : endpoint W 0 ≫ sq.lift = p ≫ s := congrArg (chooseEnd W 0 ≫ ·) sq.fac_left
  have b : endpoint W 1 ≫ sq.lift = 𝟙 _ := congrArg (chooseEnd W 1 ≫ ·) sq.fac_left
  exact retract_test (s.app n) _ (NatTrans.congr_app e n) (sq.lift.app n)
    (NatTrans.congr_app a n) (NatTrans.congr_app b n)

theorem frame_deg (X : SSet.{u}) (n : Index) : JoyalTest ((comparison X).map (deg n)) := by
  have e : (comparison X).map (deg n) ≫ (comparison X).map (vertex n) = 𝟙 _ := by
    rw [← Functor.map_comp,section_id,(comparison X).map_id]
  have t := retract_test _ _ e (contraction X n) (contract_zero X n) (contract_one X n)
  apply (test_post _ _ t).mp
  rw [e]
  exact inner_test _ (innerAnodyneExtensions.of_isIso _)

theorem frame_zero (X : SSet.{u}) : JoyalTest (atZero (comparison X)) := by
  apply (test_post _ _ (counit_test X)).mp
  rw [counitMap,evaluate]
  exact inner_test _ (innerAnodyneExtensions.of_isIso _)

theorem natural_zero (p : W ⟶ V) :
    atZero W ≫ realization.map p = p.app z ≫ atZero V := by
  ext n x : 4
  rfl

/-- A fibrant space is a retract of a space admitting a trivial fibration to
its frame. Here the right map lifts against *all* monomorphisms. -/
theorem split_unit (h : FrameFibrant W) :
    ∃ (R : Space.{u}) (j : W ⟶ R) (r : R ⟶ W) (p : R ⟶ comparison (total W)),
      j ≫ r = 𝟙 W ∧ (monomorphisms Space.{u}).rlp p ∧ j ≫ p = transpose (𝟙 _) := by
  let := spaceFactor.{u}
  let d := factorizationData (monomorphisms Space) (monomorphisms Space).rlp
    (transpose (𝟙 (total W)))
  have ep : horizontalTests d.p := space_injective_test _ d.hp
  have ej : horizontalTests d.i := horizontalTests.of_postcomp _ _ ep
    (by rw [d.fac]; exact (frame_iff _).mp (unit_test W))
  have := h d.i ⟨d.hi,ej⟩
  let sq : CommSq (𝟙 W) d.i (terminal.from W) (terminal.from _) := ⟨Subsingleton.elim _ _⟩
  exact ⟨d.Z,d.i,sq.lift,d.p,sq.fac_left,d.hp,d.fac⟩


theorem fibrant_zero (h : FrameFibrant W) : JoyalTest (atZero W) := by
  obtain ⟨R,j,r,p,e,hp,_⟩ := split_unit h
  have t : JoyalTest (atZero R) := by
    apply (test_post _ _ (space_injective_test _ hp)).mp
    erw [natural_zero p]
    exact test_comp (injective_rows _ hp _) (frame_zero _)
  let d : RetractArrow (atZero W) (atZero R) :=
    { i := Arrow.homMk (j.app z) (realization.map j) (natural_zero j).symm
      r := Arrow.homMk (r.app z) (realization.map r) (natural_zero r).symm
      retract := by
        ext : 1
        · exact NatTrans.congr_app e z
        · change realization.map j ≫ realization.map r = _
          rw [← realization.map_comp,e,realization.map_id]
          rfl }
  exact of_retract (P := categorical) d t

theorem fibrant_deg (h : FrameFibrant W) (n : Index) : JoyalTest (W.map (deg n)) := by
  obtain ⟨R,j,r,p,e,hp,_⟩ := split_unit h
  have t : JoyalTest (R.map (deg n)) := by
    apply (test_post _ _ (injective_rows _ hp n)).mp
    rw [p.naturality]
    exact test_comp (injective_rows _ hp _) (frame_deg _ _)
  let d : RetractArrow (W.map (deg n)) (R.map (deg n)) :=
    { i := Arrow.homMk (j.app z) (j.app n) (j.naturality _).symm
      r := Arrow.homMk (r.app z) (r.app n) (r.naturality _).symm
      retract := by ext : 1; exact NatTrans.congr_app e z; exact NatTrans.congr_app e n }
  exact of_retract (P := categorical) d t

theorem fibrant_transition (h : FrameFibrant W) {a b : Index} (j : a ⟶ b) :
    JoyalTest (W.map j) := by
  apply (test_pre _ _ (fibrant_deg h a)).mp
  rw [← W.map_comp,deg_unique (deg a ≫ j)]
  exact fibrant_deg h b

theorem fibrant_detect (h : FrameFibrant W) (k : FrameFibrant V) (q : W ⟶ V) :
    FrameTest q ↔ JoyalTest (q.app z) := by
  exact (frame_iff q).trans ((test_pre _ (realization.map q) (fibrant_zero h)).symm.trans
    ((iff_of_eq (congrArg JoyalTest (natural_zero q))).trans (test_post _ _ (fibrant_zero k))))

theorem fibrant_between (h : FrameFibrant W) (k : FrameFibrant V) (q : W ⟶ V) :
    FrameTest q ↔ ∀ n : Index, JoyalTest (q.app n) := by
  rw [fibrant_detect h k]
  refine ⟨fun a n => ?_, fun a => a z⟩
  apply (test_pre _ _ (fibrant_deg h n)).mp
  rw [q.naturality]
  exact test_comp a (fibrant_deg k n)


namespace FreeRows

variable {X Y : SSet.{u}}

def rowCopies (n m : Index) (X : SSet.{u}) : SSet.{u} where
  obj k := ULift.{u} (n ⟶ m) × X.obj k
  map f := TypeCat.ofHom (fun t => (t.1,X.map f t.2))
  map_id m := by ext x : 3; simp
  map_comp f g := by ext x : 3; simp

def free (n : Index) (X : SSet.{u}) : Space.{u} where
  obj m := rowCopies n m X
  map j := {
    app _ := TypeCat.ofHom (fun t => (⟨t.1.down ≫ j⟩,t.2))
    naturality _ _ _ := rfl }
  map_id m := by
    ext k x : 4
    exact Prod.ext (ULift.ext (Category.comp_id _)) rfl
  map_comp f g := by
    ext k x : 4
    exact Prod.ext (ULift.ext (Category.assoc _ _ _).symm) rfl

def pure (n : Index) (X : SSet.{u}) : X ⟶ (free n X).obj n where
  app _ := TypeCat.ofHom (fun x => (⟨𝟙 n⟩,x))
  naturality _ _ _ := rfl

def act (n : Index) (i : X ⟶ Y) : free n X ⟶ free n Y where
  app _ := {
    app k := TypeCat.ofHom (fun a => (a.1,i.app k a.2))
    naturality _ _ f := by
      ext t : 3
      apply Prod.ext
      · rfl
      · exact NatTrans.naturality_apply i f t.2 }
  naturality _ _ _ := by ext k x : 4; rfl

theorem mono (n : Index) (i : X ⟶ Y) [Mono i] : Mono (act n i) := by
  rw [NatTrans.mono_iff_mono_app]
  intro m
  rw [NatTrans.mono_iff_mono_app]
  intro k
  rw [mono_iff_injective]
  intro a b h
  change (a.1,i.app k a.2) = (b.1,i.app k b.2) at h
  exact Prod.ext (Prod.mk.inj h).1 (injective_of_mono (i.app k) (Prod.mk.inj h).2)

def extend (n : Index) (g : X ⟶ W.obj n) : free n X ⟶ W where
  app _ := {
    app k := TypeCat.ofHom (fun a => (g ≫ W.map a.1.down).app k a.2)
    naturality _ _ f := by
      ext t : 3
      exact NatTrans.naturality_apply (g ≫ W.map t.1.down) f t.2 }
  naturality _ _ f := by
    ext k t : 4
    change (g ≫ W.map (t.1.down ≫ f)).app k t.2 = ((g ≫ W.map t.1.down) ≫ W.map f).app k t.2
    rw [W.map_comp,Category.assoc]

theorem extend_at (n : Index) (g : X ⟶ W.obj n) : pure n X ≫ (extend n g).app n = g := by
  ext k x : 4
  change (g ≫ W.map (𝟙 n)).app k x = _
  rw [W.map_id,Category.comp_id]; rfl

def proj (n : Index) (X : SSet.{u}) : total (free n X) ⟶ X where
  app _ := TypeCat.ofHom (Quot.lift (fun r => r.x.2) (by rintro _ _ ⟨_,_,_⟩; rfl))
  naturality _ _ _ := by ext x : 3; induction x using Quot.inductionOn; rfl

def zero (n : Index) (X : SSet.{u}) : X ⟶ total (free n X) where
  app _ := TypeCat.ofHom (fun x => Quot.mk _ ⟨n,(⟨𝟙 n⟩,x),⟨fun _ => 0⟩⟩)
  naturality _ _ _ := rfl


def slide (n : Index) (X : SSet.{u}) : total (free n X) ⊗ J ⟶ total (free n X) where
  app k := TypeCat.ofHom (fun t => Quot.lift (fun r : Weight.Rep E (free n X) k =>
    Quot.mk (Slide (free n X) k)
      ⟨n,(⟨𝟙 n⟩,r.x.2),⟨fun i => if t.2.down i = 0 then 0 else
        r.x.1.down.unop.toOrderHom (r.v.down i)⟩⟩)
    (by rintro _ _ ⟨_,_,_⟩; rfl) t.1)
  naturality _ _ _ := by
    ext x : 3
    obtain ⟨c,t⟩ := x
    induction c using Quot.inductionOn
    rfl

theorem proj_test (n : Index) (X : SSet.{u}) : JoyalTest (proj n X) := by
  refine retract_test (zero n X) _ ?_ (slide n X) ?_ ?_
  · ext k x : 4
    rfl
  · ext k x : 4
    induction x using Quot.inductionOn
    rfl
  · ext k x : 4
    induction x using Quot.inductionOn with
    | _ r =>
      have e : Quot.mk (Slide (free n X) k) ⟨n,(⟨𝟙 n⟩,r.x.2),(E.map r.x.1.down.unop).app k r.v⟩ =
          Quot.mk _ ⟨r.n,((free n X).map r.x.1.down).app k (⟨𝟙 n⟩,r.x.2),r.v⟩ :=
        (Quot.sound (.along r.x.1.down _ r.v)).symm
      refine e.trans ?_
      change Quot.mk (Slide (free n X) k) ⟨r.n,(⟨𝟙 n ≫ r.x.1.down⟩,r.x.2),r.v⟩ = Quot.mk _ r
      rw [Category.id_comp]; rfl

theorem act_test (n : Index) (i : X ⟶ Y) : horizontalTests (act n i) ↔ JoyalTest i := by
  have e : realization.map (act n i) ≫ proj n Y = proj n X ≫ i := by
    ext k x : 4
    induction x using Quot.inductionOn
    rfl
  exact (test_post _ _ (proj_test n Y)).symm.trans
    ((iff_of_eq (congrArg JoyalTest e)).trans (test_pre _ _ (proj_test n X)))

end FreeRows


/-- Frame fibrations are fibrations for the categorical test in every row. -/
theorem row_fibration (p : W ⟶ V) (hp : frameFib p) (n : Index) :
    testedFib (p.app n) := by
  intro X Y i h
  have : Mono i := h.1
  have := hp (FreeRows.act n i) ⟨FreeRows.mono _ _, (FreeRows.act_test _ _).mpr h.2⟩
  constructor
  intro a b sq
  have s : CommSq (FreeRows.extend n a) (FreeRows.act n i) p (FreeRows.extend n b) := by
    constructor
    ext m k t : 6
    change ((a ≫ W.map t.1.down) ≫ p.app m).app k t.2 = (i ≫ b ≫ V.map t.1.down).app k t.2
    rw [Category.assoc,p.naturality,← Category.assoc,sq.w,Category.assoc]
  refine ⟨⟨{ l := FreeRows.pure n Y ≫ s.lift.app n, fac_left := ?_, fac_right := ?_ }⟩⟩
  · have eq : i ≫ FreeRows.pure n Y = FreeRows.pure n X ≫ (FreeRows.act n i).app n := by
      ext k x : 4
      rfl
    rw [← Category.assoc,eq,Category.assoc]
    exact (congrArg (FreeRows.pure n X ≫ ·) (NatTrans.congr_app s.fac_left n)).trans
      (FreeRows.extend_at n a)
  · rw [Category.assoc]
    exact (congrArg (FreeRows.pure n Y ≫ ·) (NatTrans.congr_app s.fac_right n)).trans
      (FreeRows.extend_at n b)

theorem row_fibrant (h : FrameFibrant W) (n : Index) : testedFib (terminal.from (W.obj n)) := by
  have hr := row_fibration _ h n
  let T := (evaluation Index SSet.{u}).obj n
  have t : IsTerminal (T.obj (⊤_ Space.{u})) := IsTerminal.isTerminalObj T _ terminalIsTerminal
  intro X Y i hi
  have := hr i hi
  constructor
  intro a b _
  let s : CommSq a i ((terminal.from W).app n) (t.from Y) := ⟨t.hom_ext _ _⟩
  exact ⟨⟨s.lift,s.fac_left,Subsingleton.elim _ _⟩⟩

theorem row_quasicategory (h : FrameFibrant W) (n : Index) : Quasicategory (W.obj n) :=
  fibrant_quasi (row_fibrant h n)

open MonoidalClosed

/-- It suffices to check endpoint extension on the boundaries of standard
simplices. The pullback of internal homs converts attaching a cell into a
single lifting problem for its boundary inclusion. -/
theorem endpoint_boundaries (Q : SSet.{u}) :
    EndpointExtension Q ↔ ∀ (n : ℕ) (a : Fin 2),
      HasLiftingProperty ((SSet.boundary n).unionProd (tip a)).ι (terminal.from Q) := by
  constructor
  · intro h n a
    constructor
    intro f g _
    obtain ⟨k,e⟩ := h _ _ a f
    exact ⟨⟨k,e,Subsingleton.elim _ _⟩⟩
  · intro h X A a g
    let r := Functor.PullbackObjObj.ofHasPullback MonoidalClosed.internalHom
      (tip.{u} a).ι (terminal.from Q)
    have hr : (monomorphisms SSet).rlp r.π := by
      rw [rlp_monomorphisms]
      rintro _ _ _ ⟨n⟩
      let s := Subcomplex.unionProd.pushoutObjObj (SSet.boundary n) (tip a)
      rw [← internalHomAdjunction₂.hasLiftingProperty_iff s.flipTensor]
      have e : Arrow.mk s.ι ≅ Arrow.mk s.flipTensor.ι :=
        Arrow.isoMk (Iso.refl _) (β_ _ _)
      rw [HasLiftingProperty.iff_of_arrow_iso_left e.symm]
      exact h n a
    let s := Subcomplex.unionProd.pushoutObjObj A (tip a)
    have hl : HasLiftingProperty s.ι (terminal.from Q) := by
      rw [HasLiftingProperty.iff_of_arrow_iso_left
        (show Arrow.mk s.ι ≅ Arrow.mk s.flipTensor.ι from
          Arrow.isoMk (Iso.refl _) (β_ _ _))]
      rw [internalHomAdjunction₂.hasLiftingProperty_iff _ r]
      exact hr _ (show Mono A.ι by infer_instance)
    have : HasLiftingProperty (A.unionProd (tip a)).ι (terminal.from Q) := hl
    let sq : CommSq g (A.unionProd (tip a)).ι (terminal.from Q) (terminal.from _) := ⟨Subsingleton.elim _ _⟩
    exact ⟨sq.lift,sq.fac_left⟩

/-- The categorical fibrancy criterion in model-category notation. -/
theorem simplicial_fibrancy (s : AcyclicFactor categorical.{u}) (X : SSet.{u}) :
    letI := simplicialModel s
    IsFibrant X ↔ Quasicategory X ∧ EndpointExtension X := by
  let _ := simplicialModel s
  rw [isFibrant_iff, fibration_iff]
  exact tested_iff X

theorem space_fibrancy (b : AcyclicFactor horizontalTests.{u}) (W : Space.{u}) :
    letI := frameModel b
    IsFibrant W ↔ FrameFibrant W := by
  let _ := frameModel b
  rw [isFibrant_iff, fibration_iff]
  rfl

theorem constant_rows (s : AcyclicFactor categorical.{u}) (b : AcyclicFactor horizontalTests.{u})
    (W : Space.{u}) :
    letI := simplicialModel s
    letI := frameModel b
    IsFibrant W → ConstantRows W := by
  let _ := simplicialModel s
  let _ := frameModel b
  intro h n
  exact (weakEquivalence_iff _).2 (fibrant_deg ((space_fibrancy b W).mp h) n)

theorem tested_between (s : AcyclicFactor categorical.{u}) (b : AcyclicFactor horizontalTests.{u})
    (q : W ⟶ V) :
    letI := simplicialModel s
    letI := frameModel b
    IsFibrant W → IsFibrant V → (WeakEquivalence q ↔ Rowwise q) := by
  let _ := simplicialModel s
  let _ := frameModel b
  intro hw hv
  have d := fibrant_between ((space_fibrancy b W).mp hw) ((space_fibrancy b V).mp hv) q
  exact (weakEquivalence_iff q).trans ((frame_iff q).symm.trans
    (d.trans (forall_congr' fun n => (weakEquivalence_iff (q.app n)).symm)))

/-- For the reverse inclusion of fibrations into a fibrant object, only the
comparison from the constant diagram at row zero requires a coend lemma. -/
theorem horizontal_localize (s : AcyclicFactor categorical.{u})
    (b : AcyclicFactor horizontalTests.{u}) (q : W ⟶ V) :
    letI := simplicialModel s
    letI := frameModel b
    Horizontal q → ConstantRows W → IsFibrant V → JoyalTest (atZero W) → Fibration q := by
  let _ := simplicialModel s
  let _ := frameModel b
  intro h hw hv hz
  let d := factorizationData (trivialCofibrations Space.{u}) (fibrations Space.{u}) q
  have fp : Fibration d.p := (fibration_iff _).2 d.hp
  have hf := isFibrant_of_fibration d.p
  have sz := fibrant_zero ((space_fibrancy b d.Z).mp hf)
  have dz : WeakEquivalence (d.i.app z) := by
    apply (weakEquivalence_iff _).2
    apply (test_post _ _ sz).mp
    exact (congrArg JoyalTest (natural_zero d.i)) ▸ (test_comp hz d.hi.2)
  have := h d.i d.hi.1 ((detect hw (constant_rows s b d.Z hf) d.i).mpr dz)
  exact (fibration_iff _).2 (of_retract (P := fibrations _)
    (RetractArrow.ofRightLiftingProperty d.fac) d.hp)

theorem localization (s : AcyclicFactor categorical.{u}) (b : AcyclicFactor horizontalTests.{u}) :
    letI := simplicialModel s
    letI := frameModel b
    ReedyPairing.{u} → ∀ {W V : Space.{u}} (p : W ⟶ V), IsFibrant V →
      (Fibration p ↔ Horizontal p ∧ ConstantRows W) := by
  let _ := simplicialModel s
  let _ := frameModel b
  intro reedy W V p hv
  constructor
  · intro hp
    refine ⟨?_,constant_rows s b W (isFibrant_of_fibration p)⟩
    intro A B i mi ri
    have := (fibration_iff _).mp hp
    exact (show frameFib p from this) i ⟨mi,(weakEquivalence_iff _).mp (reedy E facesE i mi ri)⟩
  · rintro ⟨hh,hc⟩
    apply horizontal_localize s b p hh hc hv
    rw [atZero_eq]
    exact test_comp (inner_test _ (innerAnodyneExtensions.of_isIso _))
      ((weakEquivalence_iff _).mp (reedy E facesE _ (mono_base W) hc))

/-- The remaining inputs for identifying the test-defined structures are
factorizations, Reedy pairing, and lifting the endpoints over simplex boundaries. -/
theorem identify_models (s : AcyclicFactor categorical.{u}) (b : AcyclicFactor horizontalTests.{u})
    (e : ∀ X : SSet.{u}, Quasicategory X → ∀ (n : ℕ) (a : Fin 2),
      HasLiftingProperty ((SSet.boundary n).unionProd (tip a)).ι (terminal.from X)) :
    letI := simplicialModel s
    letI := frameModel b
    ReedyPairing.{u} → Models.{u} := by
  let _ := simplicialModel s
  let _ := frameModel b
  intro reedy
  exact {
    joyal := fun X => (simplicial_fibrancy s X).trans
      ⟨And.left,fun h => ⟨h,(endpoint_boundaries X).mpr (e X h)⟩⟩
    sCof := fun i => cofibration_iff i
    bCof := fun i => cofibration_iff i
    constant := constant_rows s b
    localize := fun p hh hc hv => (localization s b reedy p hv).mpr ⟨hh,hc⟩
    between := fun p => tested_between s b p }

end Flang.Frames.Recognition
end
end

#print axioms Flang.Frames.Recognition.split_unit
#print axioms Flang.Frames.Recognition.fibrant_zero
#print axioms Flang.Frames.Recognition.fibrant_transition
#print axioms Flang.Frames.Recognition.fibrant_between
#print axioms Flang.Frames.Recognition.FreeRows.act_test
#print axioms Flang.Frames.Recognition.row_fibration
#print axioms Flang.Frames.Recognition.row_quasicategory
#print axioms Flang.Frames.Recognition.horizontal_localize
#print axioms Flang.Frames.Recognition.localization
#print axioms Flang.Frames.Recognition.endpoint_boundaries
#print axioms Flang.Frames.Recognition.identify_models
