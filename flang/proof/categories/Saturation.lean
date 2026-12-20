module

public import Factor

/-!
# Saturation through the interval extension property

For a tested monomorphism A ↪ B the restriction Q^B → Q^A admits a
section. We transport a homotopy to that section over a constant base.
This gives lifts against every monomorphism, including the two endpoints
of J. Thus the original homotopy-class test survives cell attachment.
-/

@[expose] public section
open CategoryTheory CategoryTheory.Limits MonoidalCategory MonoidalClosed SSet Opposite
open CategoryTheory.MorphismProperty HomotopicalAlgebra
open scoped Simplicial MonoidalCategory
noncomputable section
universe u

namespace Flang.Frames.Recognition

abbrev AllEndpoints := ∀ Q : SSet.{u}, Quasicategory Q → EndpointExtension Q

namespace Saturation
variable {X Y A B K L E D Q : SSet.{u}}

def HEP (p : E ⟶ D) : Prop :=
  ∀ {K L : SSet.{u}} (j : K ⟶ L) [Mono j] (a : Fin 2)
    (x : K ⊗ J ⟶ E) (y : L ⊗ J ⟶ D) (f : L ⟶ E),
    x ≫ p = j ▷ J ≫ y → j ≫ f = endAt K a ≫ x → f ≫ p = endAt L a ≫ y →
    ∃ z : L ⊗ J ⟶ E, j ▷ J ≫ z = x ∧ z ≫ p = y ∧ endAt L a ≫ z = f

theorem endpointLift (e : EndpointExtension Q) (A : X.Subcomplex)
    (a : Fin 2) (k : A.toSSet ⊗ J ⟶ Q) (g : X ⟶ Q)
    (hg : A.ι ≫ g = endAt _ a ≫ k) :
    ∃ w : X ⊗ J ⟶ Q, A.ι ▷ J ≫ w = k ∧ endAt X a ≫ w = g := by
  let l := (X ◁ (tip a).ι) ≫ project X ≫ g
  have hh : A.ι ▷ (tip a).toSSet ≫ l = A.toSSet ◁ (tip a).ι ≫ k := by
    ext m x : 4
    obtain ⟨x,⟨t,ht⟩⟩ := x
    have e : t = ⟨fun _ => a⟩ := ULift.ext (funext ht)
    subst t
    exact ConcreteCategory.congr_hom (NatTrans.congr_app hg m) x
  let d := Subcomplex.unionProd.isPushout A (tip a)
  obtain ⟨w,hw⟩ := e X A a (d.desc l k hh)
  open Subcomplex.unionProd in
    refine ⟨w, by rw [← ι₂_ι A (tip a), Category.assoc, hw, IsPushout.inr_desc], ?_⟩
  have f : X ◁ (tip a).ι ≫ w = l := by
    rw [← Subcomplex.unionProd.ι₁_ι A (tip a), Category.assoc, hw, IsPushout.inl_desc]
  exact congrArg (faceEnd X a ≫ ·) f

def unc (h : K ⊗ J ⟶ (ihom B).obj Q) := (α_ B K J).hom ≫ uncurry h

theorem unc_left (h : L ⊗ J ⟶ (ihom B).obj Q) (j : K ⟶ L) :
    unc (j ▷ J ≫ h) = (B ◁ j) ▷ J ≫ unc h := by
  unfold unc
  rw [uncurry_natural_left, ← Category.assoc, ← Category.assoc]
  rfl

theorem unc_pre (h : K ⊗ J ⟶ (ihom B).obj Q) (i : A ⟶ B) :
    unc (h ≫ (MonoidalClosed.pre i).app Q) = (i ▷ K) ▷ J ≫ unc h := by
  unfold unc
  rw [uncurry_pre_app, ← Category.assoc, ← Category.assoc]
  rfl

theorem unc_end (h : K ⊗ J ⟶ (ihom B).obj Q) (a : Fin 2) :
    uncurry (endAt _ a ≫ h) = endAt _ a ≫ unc h := by
  rw [uncurry_natural_left]
  rfl

theorem unc_inj : Function.Injective (unc (K := K) (B := B) (Q := Q)) := by
  intro x y h
  exact uncurry_injective ((cancel_epi (α_ B K J).hom).mp h)

theorem hep_of_subcomplex {p : E ⟶ D}
    (lift : ∀ {L : SSet.{u}} (R : L.Subcomplex) (a : Fin 2)
      (x : R.toSSet ⊗ J ⟶ E) (y : L ⊗ J ⟶ D) (f : L ⟶ E),
      x ≫ p = R.ι ▷ J ≫ y → R.ι ≫ f = endAt _ a ≫ x → f ≫ p = endAt L a ≫ y →
      ∃ z : L ⊗ J ⟶ E, R.ι ▷ J ≫ z = x ∧ z ≫ p = y ∧ endAt L a ≫ z = f) :
    HEP p := by
  intro K L j mj a x y f hx hf hy
  let R := Subcomplex.range j
  let t := Subcomplex.toRange j
  have t1 : t ≫ R.ι = j := rfl
  have t2 : inv t ≫ j = R.ι := IsIso.inv_hom_id_assoc t R.ι
  have hw : inv t ▷ J ≫ x ≫ p = R.ι ▷ J ≫ y := by
    rw [hx, ← Category.assoc, ← comp_whiskerRight, t2]
  have ht : R.ι ≫ f = endAt _ a ≫ inv t ▷ J ≫ x := by
    rw [← t2, Category.assoc, hf]
    rfl
  obtain ⟨z,hz,g,e⟩ := lift R a (inv t ▷ J ≫ x) y f (by rw [Category.assoc]; exact hw) ht hy
  refine ⟨z, ?_,g,e⟩
  rw [← t1, comp_whiskerRight, Category.assoc, hz, ← Category.assoc,
      ← comp_whiskerRight, IsIso.hom_inv_id, id_whiskerRight, Category.id_comp]

theorem end_natural (i : A ⟶ B) (a : Fin 2) :
    i ≫ endAt B a = endAt A a ≫ i ▷ J := rfl

open Subcomplex.unionProd in
theorem hep_pre (e : EndpointExtension Q) (S : B.Subcomplex) :
    HEP ((MonoidalClosed.pre S.ι).app Q) := by
  apply hep_of_subcomplex
  intro L R a x y f hx hf hy
  let d := Subcomplex.unionProd.isPushout S R
  let q := d.map (tensorRight J)
  have w := congrArg unc hx
  rw [unc_pre, unc_left] at w
  let k := q.desc (unc x) (unc y) w
  have h₁ : ι₁ S R ▷ J ≫ k = unc x := q.inl_desc _ _ _
  have h₂ : ι₂ S R ▷ J ≫ k = unc y := q.inr_desc _ _ _
  have e₁ := congrArg uncurry hf
  have e₂ := congrArg uncurry hy
  rw [uncurry_natural_left, unc_end] at e₁
  rw [uncurry_pre_app, unc_end] at e₂
  have h : (S.unionProd R).ι ≫ uncurry f = endAt _ a ≫ k := by
    apply d.hom_ext
    · rw [← Category.assoc, ι₁_ι, e₁, ← Category.assoc, end_natural, Category.assoc, h₁]
    · rw [← Category.assoc, ι₂_ι, e₂, ← Category.assoc, end_natural, Category.assoc, h₂]
  obtain ⟨z,hz,hf'⟩ := endpointLift e _ _ k _ h
  let u := curry ((α_ B L J).inv ≫ z)
  have hu : unc u = z := by
    unfold unc u
    rw [uncurry_curry, Iso.hom_inv_id_assoc]
  refine ⟨u,unc_inj ?_,unc_inj ?_,uncurry_injective ?_⟩
  · rw [unc_left, hu, ← ι₁_ι S R, comp_whiskerRight, Category.assoc, hz, h₁]
  · rw [unc_pre, hu, ← ι₂_ι S R, comp_whiskerRight, Category.assoc, hz, h₂]
  · rw [unc_end,hu,hf']

def Vertical (p : E ⟶ D) (s : D ⟶ E) (x : K ⟶ E) : Prop :=
  ∃ h : K ⊗ J ⟶ E, endAt K 0 ≫ h = x ∧ endAt K 1 ≫ h = x ≫ p ≫ s ∧
    h ≫ p = project K ≫ x ≫ p

theorem pick_ext {f g : K ⊗ two ⟶ E}
    (a : pick K 0 ≫ f = pick K 0 ≫ g) (b : pick K 1 ≫ f = pick K 1 ≫ g) :
    f = g := by
  ext n x : 4
  obtain ⟨x,⟨t⟩⟩ := x
  fin_cases t
  · exact ConcreteCategory.congr_hom (NatTrans.congr_app a n) x
  · exact ConcreteCategory.congr_hom (NatTrans.congr_app b n) x

def swapTime (K : SSet.{u}) : (K ⊗ two) ⊗ J ⟶ (K ⊗ J) ⊗ two where
  app _ := TypeCat.ofHom (fun t => ((t.1.1,t.2),t.1.2))
  naturality _ _ _ := rfl

theorem vertical_step {p : E ⟶ D} (hp : HEP p) {s : D ⟶ E} (hs : s ≫ p = 𝟙 D)
    (k : K ⊗ J ⟶ E) (a b : Fin 2) (ha : Vertical p s (endAt K a ≫ k)) :
    Vertical p s (endAt K b ≫ k) := by
  obtain ⟨f,h₀,h₁,hf⟩ := ha
  let x := swapTime K ≫ ends k (k ≫ p ≫ s)
  let y := project K ▷ J ≫ k ≫ p
  have hx : x ≫ p = boundary K ▷ J ≫ y := by
    ext n z : 4
    obtain ⟨⟨z,⟨t⟩⟩,v⟩ := z
    fin_cases t
    · rfl
    · exact ConcreteCategory.congr_hom (NatTrans.congr_app hs n) ((k ≫ p).app n (z,v))
  have hg : boundary K ≫ f = endAt _ a ≫ x := pick_ext h₀ h₁
  have hy : f ≫ p = endAt _ a ≫ y := hf
  let := boundary_mono K
  obtain ⟨z,hz,hp',_⟩ := hp (boundary K) a x y f hx hg hy
  refine ⟨endAt _ b ≫ z, ?_, ?_, by rw [Category.assoc,hp']; rfl⟩
  · exact congrArg (endAt _ b ≫ pick K 0 ▷ J ≫ ·) hz
  · exact congrArg (endAt _ b ≫ pick K 1 ▷ J ≫ ·) hz

theorem vertical_of_classes {p : E ⟶ D} (hp : HEP p) {s : D ⟶ E} (hs : s ≫ p = 𝟙 D)
    (x : K ⟶ E) (h : Quot.mk (Step K E) x = Quot.mk _ (x ≫ p ≫ s)) :
    Vertical p s x := by
  let V : Classes K E → Prop := Quot.lift (Vertical p s) (by
    rintro _ _ ⟨k⟩
    exact propext ⟨vertical_step hp hs k 0 1,vertical_step hp hs k 1 0⟩)
  change V (Quot.mk _ x)
  rw [h]
  refine ⟨project _ ≫ x ≫ p ≫ s,rfl,?_,rfl⟩
  rw [Category.assoc,Category.assoc,← Category.assoc s,hs,Category.id_comp]
  rfl

theorem rlp_of_vertical {p : E ⟶ D} (hp : HEP p) {s : D ⟶ E} (hs : s ≫ p = 𝟙 D)
    (v : ∀ {K : SSet.{u}} (x : K ⟶ E), Vertical p s x) :
    (monomorphisms SSet).rlp p := by
  intro K L j mj
  have : Mono j := mj
  constructor
  intro x y w
  obtain ⟨k,h₀,h₁,hf⟩ := v x
  have hx : k ≫ p = j ▷ J ≫ project L ≫ y := by rw [hf,w.w]; rfl
  have hy : j ≫ y ≫ s = endAt K 1 ≫ k := by rw [h₁, ← Category.assoc x,w.w,Category.assoc]
  have hw : (y ≫ s) ≫ p = endAt L 1 ≫ project L ≫ y := by rw [Category.assoc,hs,Category.comp_id]; rfl
  obtain ⟨z,hz,hp',_⟩ := hp j 1 k (project L ≫ y) (y ≫ s) hx hy hw
  refine ⟨⟨endAt L 0 ≫ z, ?_, ?_⟩⟩
  · rw [← Category.assoc,end_natural,Category.assoc,hz,h₀]
  · rw [Category.assoc,hp']; rfl

abbrev res (i : A ⟶ B) (Q : SSet.{u}) := (MonoidalClosed.pre i).app Q

def transposeMap (x : K ⟶ (ihom B).obj Q) : B ⟶ (ihom K).obj Q :=
  curry ((β_ K B).hom ≫ uncurry x)

theorem twice (x : K ⟶ (ihom B).obj Q) : transposeMap (transposeMap x) = x := by
  unfold transposeMap
  rw [uncurry_curry,← Category.assoc,SymmetricCategory.symmetry,Category.id_comp,curry_uncurry]

theorem transpose_res (x : K ⟶ (ihom B).obj Q) (i : A ⟶ B) :
    transposeMap (x ≫ res i Q) = i ≫ transposeMap x := by
  unfold transposeMap res
  rw [uncurry_pre_app, ← curry_natural_left, ← Category.assoc, ← Category.assoc]
  rfl

theorem transpose_comp (x : K ⟶ (ihom B).obj Q) (j : L ⟶ K) :
    transposeMap (j ≫ x) = transposeMap x ≫ res j Q := by
  rw [← twice x, ← transpose_res, twice, twice]

def twist (K B : SSet.{u}) : B ⊗ (K ⊗ J) ⟶ K ⊗ (B ⊗ J) where
  app _ := TypeCat.ofHom (fun t => (t.2.1,(t.1,t.2.2)))
  naturality _ _ _ := rfl

def transposeClasses : Classes B ((ihom K).obj Q) → Classes K ((ihom B).obj Q) :=
  Quot.lift (fun x => Quot.mk _ (transposeMap x)) (by
    rintro _ _ ⟨k⟩
    let l := curry (twist K B ≫ uncurry k)
    have h (a : Fin 2) : transposeMap (endAt _ a ≫ k) = endAt _ a ≫ l := by
      unfold transposeMap l
      rw [uncurry_natural_left, ← curry_natural_left, ← Category.assoc, ← Category.assoc]
      rfl
    rw [h,h]
    exact Quot.sound (.join l))

theorem section_res (e : AllEndpoints.{u}) [Quasicategory Q] {i : A ⟶ B}
    (hi : trivialMono i) : ∃ s, s ≫ res i Q = 𝟙 _ := by
  let R := (ihom A).obj Q
  let T := (ihom R).obj Q
  have t := (tested_iff T).2 ⟨inferInstance,e T inferInstance⟩
  have := t i hi
  let sq : CommSq (transposeMap (𝟙 R)) i (terminal.from T) (terminal.from B) :=
    ⟨Subsingleton.elim _ _⟩
  exact ⟨transposeMap sq.lift, by rw [← transpose_comp, sq.fac_left, twice]⟩

theorem rlp_pre (e : AllEndpoints.{u}) [hq : Quasicategory Q] (S : B.Subcomplex)
    (hi : trivialMono S.ι) : (monomorphisms SSet).rlp (res S.ι Q) := by
  obtain ⟨s,hs⟩ := section_res (Q := Q) e hi
  have hp : HEP (res S.ι Q) := hep_pre (e Q hq) S
  apply rlp_of_vertical hp hs
  intro K x
  apply vertical_of_classes hp hs
  let y := x ≫ res S.ι Q ≫ s
  have hy : y ≫ res S.ι Q = x ≫ res S.ι Q := by
    unfold y
    rw [Category.assoc,Category.assoc,hs,Category.comp_id]
  have z : Quot.mk (Step B ((ihom K).obj Q)) (transposeMap x) = Quot.mk _ (transposeMap y) := by
    apply (hi.2 ((ihom K).obj Q) inferInstance).injective
    change Quot.mk _ (S.ι ≫ transposeMap x) = Quot.mk _ (S.ι ≫ transposeMap y)
    rw [← transpose_res,← transpose_res,hy]
  have a := congrArg transposeClasses z
  change Quot.mk _ (transposeMap (transposeMap x)) = Quot.mk _ (transposeMap (transposeMap y)) at a
  rw [twice,twice] at a
  exact a

theorem swap_lift {i : A ⟶ B} {j : K ⟶ L} (h : HasLiftingProperty j (res i Q)) :
    HasLiftingProperty i (res j Q) := by
  constructor
  intro f g w
  have sq : CommSq (transposeMap g) j (res i Q) (transposeMap f) := by
    constructor
    rw [← transpose_comp,← transpose_res, w.w]
  refine ⟨⟨transposeMap sq.lift, ?_, ?_⟩⟩
  · rw [← transpose_res, sq.fac_right, twice]
  · rw [← transpose_comp, sq.fac_left, twice]

theorem tested_res (e : AllEndpoints.{u}) [Quasicategory Q] (j : K ⟶ L) [Mono j] :
    testedFib (res j Q) := by
  intro A B i hi
  have : Mono i := hi.1
  let S := Subcomplex.range i
  let r := Subcomplex.toRange i
  have t : categorical r := inner_test _ (innerAnodyneExtensions.of_isIso _)
  have hs : trivialMono S.ι :=
    ⟨show Mono S.ι by infer_instance, categorical.of_precomp r _ t hi.2⟩
  have := swap_lift (rlp_pre (Q := Q) e S hs j (show Mono j by infer_instance))
  constructor
  intro f g w
  have sq : CommSq (inv r ≫ f) S.ι (res j Q) g := by
    constructor
    rw [Category.assoc,w.w,← Category.assoc]
    exact congrArg (· ≫ g) (show inv r ≫ i = S.ι from IsIso.inv_hom_id_assoc r S.ι)
  exact ⟨⟨sq.lift,by
    change (r ≫ S.ι) ≫ sq.lift = f
    rw [Category.assoc,sq.fac_left,IsIso.hom_inv_id_assoc],sq.fac_right⟩⟩

theorem join_lift {i : X ⟶ Y} (hi : HasLiftingProperty i (res tips Q))
    (a b : Y ⟶ Q) (k : X ⊗ J ⟶ Q) (u : i ≫ a = endAt X 0 ≫ k)
    (v : i ≫ b = endAt X 1 ≫ k) : Quot.mk (Step Y Q) a = Quot.mk _ b := by
  let f := curry ((β_ J X).hom ≫ k)
  let g := curry ((β_ two Y).hom ≫ ends a b)
  have sq : CommSq f i (res tips Q) g := by
    constructor
    apply uncurry_injective
    unfold f g res
    rw [uncurry_pre_app,uncurry_natural_left,uncurry_curry,uncurry_curry]
    ext n x : 4
    obtain ⟨⟨t⟩,x⟩ := x
    fin_cases t
    · exact ConcreteCategory.congr_hom (NatTrans.congr_app u.symm n) x
    · exact ConcreteCategory.congr_hom (NatTrans.congr_app v.symm n) x
  let l := (β_ Y J).hom ≫ uncurry sq.lift
  have h := congrArg uncurry sq.fac_right
  unfold g res at h
  rw [uncurry_pre_app,uncurry_curry] at h
  have r : boundary Y ≫ l = ends a b := congrArg ((β_ Y two).hom ≫ ·) h
  have aa : endAt Y 0 ≫ l = a := congrArg (pick Y 0 ≫ ·) r
  have bb : endAt Y 1 ≫ l = b := congrArg (pick Y 1 ≫ ·) r
  rw [← aa, ← bb]
  exact Quot.sound (.join l)

end Saturation

open Saturation in
theorem closed_of_endpoints (e : AllEndpoints.{u}) : Smith.Closed categorical.{u} := by
  intro X Y i h Q hQ
  have t := h (terminal.from Q) ((tested_iff Q).2 ⟨hQ,e Q hQ⟩)
  have w := h _ (tested_res (Q := Q) e tips)
  have ext (a : X ⟶ Q) : ∃ b : Y ⟶ Q, i ≫ b = a := by
    let sq : CommSq a i (terminal.from Q) (terminal.from Y) := ⟨Subsingleton.elim _ _⟩
    exact ⟨sq.lift,sq.fac_left⟩
  choose v hv using ext
  let inv : Classes X Q → Classes Y Q := Quot.lift (fun a => Quot.mk _ (v a)) (by
    rintro _ _ ⟨k⟩
    exact join_lift w _ _ k (hv _) (hv _))
  refine ⟨Function.LeftInverse.injective (g := inv) ?_,
    Function.RightInverse.surjective (g := inv) ?_⟩
  · intro c
    induction c using Quot.inductionOn with
    | _ g =>
      apply join_lift w _ g (project X ≫ i ≫ g)
      · exact hv _
      · rfl
  · intro c
    induction c using Quot.inductionOn with
    | _ a => exact congrArg (Quot.mk (Step X Q)) (hv a)

theorem cellular_of_endpoints (e : AllEndpoints.{u}) : Smith.Cellular categorical.{u} :=
  Smith.cellular_of_closed (closed_of_endpoints e)

theorem horizontal_cellular_of_endpoints (e : AllEndpoints.{u}) :
    Smith.Cellular horizontalTests.{u} :=
  Smith.cellular_of_closed (horizontal_closed (closed_of_endpoints e))

theorem endpoint_comparison (s : Smith.Solutions categorical.{u})
    (b : Smith.Solutions horizontalTests.{u}) (e : AllEndpoints.{u}) :
    letI := simplicialModel (categorical_factor s (cellular_of_endpoints e))
    letI := frameModel (horizontal_factor b (categorical_factor s (cellular_of_endpoints e)))
    QuillenEquivalence.{u} :=
  smith_comparison s b (cellular_of_endpoints e)

end Flang.Frames.Recognition
end
end

#print axioms Flang.Frames.Recognition.Saturation.hep_pre
#print axioms Flang.Frames.Recognition.Saturation.vertical_step
#print axioms Flang.Frames.Recognition.Saturation.rlp_pre
#print axioms Flang.Frames.Recognition.Saturation.tested_res
#print axioms Flang.Frames.Recognition.closed_of_endpoints
#print axioms Flang.Frames.Recognition.horizontal_cellular_of_endpoints
#print axioms Flang.Frames.Recognition.endpoint_comparison
