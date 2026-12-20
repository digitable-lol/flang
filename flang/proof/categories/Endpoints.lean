module

public import Models
public import Mathlib.AlgebraicTopology.SimplicialSet.AnodyneExtensions.Rank
public import Mathlib.AlgebraicTopology.SimplicialSet.AnodyneExtensions.RelativeCellComplex

/-!
# Endpoint extension for quasicategories

A simplex in Δ[n] × J is a sequence of pairs (column, label). Outside
the endpoint wall it visits all columns and some label differs from a.
For n > 0 we match the nondegenerate simplices by inserting or removing
one vertex labelled a at a cut next to the first such column. The cut is
always internal. This gives a regular pairing by inner horns, so no
lifting assumption on outer horns is needed. The wall in dimension zero
instead has an explicit retraction.
-/

@[expose] public section
open CategoryTheory CategoryTheory.Limits MonoidalCategory SSet Opposite
open CategoryTheory.MorphismProperty HomotopicalAlgebra
open scoped Simplicial MonoidalCategory
noncomputable section
universe u

namespace Flang.Frames.Recognition
namespace Wall

abbrev strip (n : ℕ) : SSet.{u} := Δ[n] ⊗ J
abbrev wall (n : ℕ) (a : Fin 2) := (SSet.boundary.{u} n).unionProd (tip a)
abbrev Row (n d : ℕ) := strip.{u} n _⦋d⦌
variable {n d : ℕ} {a : Fin 2}
def col (x : Row.{u} n d) (i : Fin (d+1)) : Fin (n+1) := x.1 i
def lab (x : Row.{u} n d) (i : Fin (d+1)) : Fin 2 := x.2.down i
def pos (x : Row.{u} n d) (i : Fin (d+1)) := (col x i,lab x i)
lemma mono (x : Row.{u} n d) : Monotone (col x) := (stdSimplex.asOrderHom x.1).monotone
lemma row_ext {x y : Row.{u} n d} (e : ∀ i, pos x i = pos y i) : x = y := by
  refine Prod.ext ?_ (ULift.ext (funext fun i => congrArg Prod.snd (e i)))
  exact stdSimplex.ext _ _ (fun i => congrArg Prod.fst (e i))


def Reduced (x : Row.{u} n d) : Prop :=
  ∀ i j : Fin (d+1), i.val + 1 = j.val → pos x i ≠ pos x j

lemma reduced (x : Row.{u} n d) : Reduced x ↔ x ∈ (strip n).nonDegenerate d := by
  cases d with
  | zero =>
    simp only [nondegenerate_zero,Set.mem_univ,iff_true]
    intro i j h
    omega
  | succ d =>
    rw [mem_nonDegenerate_iff_notMem_degenerate,degenerate_eq_iUnion_range_σ]
    constructor
    · intro hr h
      obtain ⟨i,y,rfl⟩ := Set.mem_iUnion.mp h
      apply hr i.castSucc i.succ rfl
      change pos y (i.predAbove i.castSucc) = pos y (i.predAbove i.succ)
      rw [Fin.predAbove_succ_self,Fin.predAbove_castSucc_self]
    · intro h i j hij e
      let k : Fin (d+1) := ⟨i.val,by omega⟩
      have ei : i = k.castSucc := rfl
      have ej : j = k.succ := Fin.ext hij.symm
      apply h
      refine Set.mem_iUnion.mpr ⟨k,(strip n).δ k.castSucc x,?_⟩
      apply row_ext
      intro t
      change pos x (k.castSucc.succAbove (k.predAbove t)) = pos x t
      by_cases ht : t = k.castSucc
      · rw [ht,Fin.predAbove_castSucc_self,Fin.succAbove_castSucc_self]
        rw [ei,ej] at e
        exact e.symm
      · rw [Fin.succAbove_predAbove ht]

variable {p : Fin (n+1)} {x : Row.{u} n d}

structure Active (a : Fin 2) (p : Fin (n+1)) (x : Row.{u} n d) : Prop where
  full : Function.Surjective (col x)
  hit : ∃ i, col x i = p ∧ lab x i ≠ a
  least : ∀ i, lab x i ≠ a → p ≤ col x i

lemma active_iff (x : Row.{u} n d) (a : Fin 2) :
    x ∉ (wall n a).obj _ ↔ ∃ p, Active a p x := by
  rw [show x ∉ (wall n a).obj _ ↔ _ from not_congr (Subcomplex.mem_unionProd_iff (SSet.boundary n) (tip a) x)]
  change ¬((∀ i, lab x i = a) ∨ ¬ Function.Surjective (col x)) ↔ _
  constructor
  · intro h
    have hh := not_or.mp h
    obtain ⟨i,hi⟩ := not_forall.mp hh.1
    let s := (Finset.univ.filter (fun j => lab x j ≠ a)).image (col x)
    have mem (j) (hj : lab x j ≠ a) : col x j ∈ s :=
      Finset.mem_image.mpr ⟨j,Finset.mem_filter.mpr ⟨Finset.mem_univ _,hj⟩,rfl⟩
    have hn : s.Nonempty := ⟨_,mem i hi⟩
    obtain ⟨j,hj,hjp⟩ := Finset.mem_image.mp (s.min'_mem hn)
    exact ⟨_,not_not.mp hh.2,⟨j,hjp,(Finset.mem_filter.mp hj).2⟩,
      fun k hk => s.min'_le _ (mem k hk)⟩
  · rintro ⟨_,hp⟩ (hc|hf)
    · obtain ⟨i,_,h⟩ := hp.hit
      exact h (hc i)
    · exact hf hp.full

lemma Active.uniq {q} (h : Active a p x) (g : Active a q x) : p = q := by
  obtain ⟨i,rfl,hi⟩ := h.hit
  obtain ⟨j,rfl,hj⟩ := g.hit
  exact le_antisymm (h.least j hj) (g.least i hi)


local macro "wall_order" : tactic =>
  `(tactic| ((try simp only [ne_eq,Fin.ext_iff,Fin.lt_def,Fin.le_def,Fin.val_last,Fin.val_zero,
    Fin.val_succ, Fin.val_castSucc] at *); omega))
/-- Place a marker at the right edge of the first column with a label
different from a. In the last column use its left edge instead. -/
def Before (p q : Fin (n+1)) := q < p ∨ (q = p ∧ p ≠ Fin.last _)

structure Mark (a : Fin 2) (p : Fin (n+1)) (x : Row.{u} n d) (i : Fin (d+1)) : Prop where
  atCol : col x i = p
  atLab : lab x i = a
  left : ∀ j, j < i → Before p (col x j)
  right : ∀ j, i < j → ¬ Before p (col x j)

lemma Mark.uniq {i j} (h : Mark a p x i) (g : Mark a p x j) : i = j := by
  rcases lt_trichotomy i j with l|l|l
  · have h₁ := h.right _ l
    have h₂ := g.left _ l
    rw [g.atCol] at h₁
    rw [h.atCol] at h₂
    exact (h₁ h₂).elim
  · exact l
  · have h₁ := g.right _ l
    have h₂ := h.left _ l
    rw [h.atCol] at h₁
    rw [g.atCol] at h₂
    exact (h₁ h₂).elim

lemma Mark.interior (hn : 0 < n) (h : Active a p x) {i} (m : Mark a p x i) :
    i ≠ 0 ∧ i ≠ Fin.last _ := by
  obtain ⟨j,hj,b⟩ := h.hit
  obtain ⟨l,hl⟩ := h.full 0
  obtain ⟨r,hr⟩ := h.full (Fin.last n)
  have ne : j ≠ i := fun e => b (e ▸ m.atLab)
  have := m.atCol
  constructor
  · intro e
    have le := mono x (show i ≤ l by wall_order)
    have h' := m.right j (by wall_order)
    rw [hj] at h'
    have pe : p = Fin.last n := by
      by_contra he
      exact h' (.inr ⟨rfl,he⟩)
    rw [m.atCol,pe,hl] at le
    wall_order
  · intro e
    have le := mono x (show r ≤ i by wall_order)
    have h' := m.left j (by wall_order)
    rw [hj] at h'
    unfold Before at h'
    wall_order

variable {y : Row.{u} n (d+1)} {k : Fin (d+2)}
abbrev drop (y : Row.{u} n (d+1)) (k : Fin (d+2)) : Row.{u} n d := (strip n).δ k y

lemma Mark.drop_active (h : Active a p y) (m : Mark a p y k) :
    Active a p (drop y k) := by
  obtain ⟨j,hj,b⟩ := h.hit
  have ne : j ≠ k := fun e => b (e ▸ m.atLab)
  obtain ⟨j,rfl⟩ := Fin.exists_succAbove_eq ne
  refine ⟨?_,⟨j,hj,b⟩,fun i => h.least (k.succAbove i)⟩
  intro q
  obtain ⟨i,rfl⟩ := h.full q
  by_cases e : i = k
  · exact ⟨j,hj.trans (e ▸ m.atCol.symm)⟩
  obtain ⟨l,rfl⟩ := Fin.exists_succAbove_eq e
  exact ⟨l,rfl⟩

lemma Mark.drop_reduced (h : Reduced y) (m : Mark a p y k) :
    Reduced (drop y k) := by
  intro i j e
  change pos y (k.succAbove i) ≠ pos y (k.succAbove j)
  by_cases hi : i.castSucc < k
  · rw [Fin.succAbove_of_castSucc_lt _ _ hi]
    by_cases hj : j.castSucc < k
    · rw [Fin.succAbove_of_castSucc_lt _ _ hj]
      exact h _ _ e
    rw [Fin.succAbove_of_le_castSucc _ _ (le_of_not_gt hj)]
    intro he
    exact m.right j.succ (by wall_order)
      (by rw [← show col y i.castSucc = col y j.succ from congrArg Prod.fst he]; exact m.left _ hi)
  · rw [Fin.succAbove_of_le_castSucc _ _ (le_of_not_gt hi),
        Fin.succAbove_of_le_castSucc _ _ (by wall_order)]
    exact h _ _ (by wall_order)

lemma Mark.drop_other {i} (m : Mark a p y k) (ne : k ≠ i) :
    ∃ j, Mark a p (drop y i) j := by
  obtain ⟨j,rfl⟩ := Fin.exists_succAbove_eq ne
  exact ⟨j,m.atCol,m.atLab,fun l hl => m.left _ (i.strictMono_succAbove hl),
    fun l hl => m.right _ (i.strictMono_succAbove hl)⟩

lemma Mark.drop_unmarked (h : Reduced y) (m : Mark a p y k) :
    ¬ ∃ i, Mark a p (drop y k) i := by
  rintro ⟨i,g⟩
  have eq : pos y (k.succAbove i) = pos y k :=
    Prod.ext (g.atCol.trans m.atCol.symm) (g.atLab.trans m.atLab.symm)
  by_cases hi : i.castSucc < k
  · rw [Fin.succAbove_of_castSucc_lt _ _ hi] at eq
    by_cases hj : i.val + 1 = k.val
    · exact h _ _ hj eq
    let j : Fin (d+1) := ⟨i.val+1,by wall_order⟩
    have hjk : j.castSucc < k := by
      change i.val + 1 < k.val
      change i.val < k.val at hi
      omega
    apply g.right j (by dsimp [j]; wall_order)
    change Before p (col y (k.succAbove j))
    rw [Fin.succAbove_of_castSucc_lt _ _ hjk]
    exact m.left _ hjk
  · rw [Fin.succAbove_of_le_castSucc _ _ (le_of_not_gt hi)] at eq
    by_cases hj : k.val = i.val
    · exact h _ _ (by wall_order) eq.symm
    let j : Fin (d+1) := ⟨i.val-1,by wall_order⟩
    have hjk : k ≤ j.castSucc := by dsimp [j]; wall_order
    have hl := g.left j (by dsimp [j]; wall_order)
    change Before p (col y (k.succAbove j)) at hl
    rw [Fin.succAbove_of_le_castSucc _ _ hjk] at hl
    exact m.right _ (by wall_order) hl

def Cut (p : Fin (n+1)) (x : Row.{u} n d) (k : Fin (d+2)) : Prop :=
  ∀ i, i.castSucc < k ↔ Before p (col x i)

lemma Active.cut (h : Active a p x) : ∃ k, Cut p x k := by
  classical
  let s := Finset.univ.filter (fun i => ¬ Before p (col x i))
  have mem (i) : i ∈ s ↔ ¬ Before p (col x i) := by simp [s]
  obtain ⟨i,hi⟩ := h.full (Fin.last n)
  have he : s.Nonempty := ⟨i,(mem i).mpr (by rw [hi]; unfold Before; wall_order)⟩
  let k := s.min' he
  refine ⟨k.castSucc,fun j => ?_⟩
  constructor
  · intro l
    by_contra hb
    have le : k ≤ j := s.min'_le j ((mem j).mpr hb)
    wall_order
  · intro hb
    have nb := (mem k).mp (s.min'_mem he)
    by_contra l
    have le := mono x (show k ≤ j by wall_order)
    unfold Before at nb hb
    wall_order

lemma Mark.cut (m : Mark a p y k) : Cut p (drop y k) k := by
  intro i
  change _ ↔ Before p (col y (k.succAbove i))
  by_cases h : i.castSucc < k
  · rw [Fin.succAbove_of_castSucc_lt _ _ h]
    exact iff_of_true h (m.left _ h)
  · rw [Fin.succAbove_of_le_castSucc _ _ (le_of_not_gt h)]
    exact iff_of_false h (m.right _ (by wall_order))

lemma Cut.le {l} (c : Cut p x k) (c' : Cut p x l) : k ≤ l := by
  by_contra h
  let i : Fin (d+1) := ⟨l.val,by wall_order⟩
  have he : i.castSucc = l := rfl
  have hh := (c' i).mpr ((c i).mp (by wall_order))
  wall_order

lemma Cut.insert (c : Cut p x k) (a : Fin 2) :
    ∃ y : Row.{u} n (d+1), Mark a p y k ∧ drop y k = x := by
  let f := Fin.insertNth (α := fun _ => Fin (n+1)) k p (col x)
  let g := Fin.insertNth (α := fun _ => Fin 2) k a (lab x)
  have f₀ : f k = p := Fin.insertNth_apply_same _ _ _
  have f₁ (i) : f (k.succAbove i) = col x i := Fin.insertNth_apply_succAbove _ _ _ _
  have hl (j) (hj : j < k) : Before p (f j) := by
    obtain ⟨i,rfl⟩ := Fin.exists_succAbove_eq (ne_of_lt hj)
    rw [f₁,← c i]
    by_contra he
    rw [Fin.succAbove_of_le_castSucc _ _ (le_of_not_gt he)] at hj
    wall_order
  have hr (j) (hj : k < j) : ¬ Before p (f j) := by
    obtain ⟨i,rfl⟩ := Fin.exists_succAbove_eq (ne_of_gt hj)
    rw [f₁,← c i]
    intro he
    rw [Fin.succAbove_of_castSucc_lt _ _ he] at hj
    wall_order
  have hm : Monotone f := by
    intro i j hij
    by_cases hi : i = k
    · subst i
      rcases hij.eq_or_lt with rfl|l
      · exact le_rfl
      have := hr j l
      rw [f₀]
      unfold Before at this
      wall_order
    by_cases hj : j = k
    · subst j
      have := hl i (lt_of_le_of_ne hij hi)
      rw [f₀]
      unfold Before at this
      wall_order
    obtain ⟨i,rfl⟩ := Fin.exists_succAbove_eq hi
    obtain ⟨j,rfl⟩ := Fin.exists_succAbove_eq hj
    rw [f₁,f₁]
    exact mono x ((k.strictMono_succAbove).le_iff_le.mp hij)
  refine ⟨(stdSimplex.objMk ⟨f,hm⟩,⟨g⟩),⟨f₀,?_,hl,hr⟩,?_⟩
  · exact Fin.insertNth_apply_same (α := fun _ => Fin 2) k a (lab x)
  · apply row_ext
    intro i
    exact Prod.ext (f₁ i) (Fin.insertNth_apply_succAbove (α := fun _ => Fin 2) k a (lab x) i)

lemma Mark.up_active (h : Active a p (drop y k)) (m : Mark a p y k) :
    Active a p y := by
  obtain ⟨i,hi,hb⟩ := h.hit
  refine ⟨?_,⟨k.succAbove i,hi,hb⟩,?_⟩
  · intro j
    obtain ⟨l,hl⟩ := h.full j
    exact ⟨k.succAbove l,hl⟩
  · intro l hl
    obtain ⟨l,rfl⟩ := Fin.exists_succAbove_eq (show l ≠ k from fun e => hl (e ▸ m.atLab))
    exact h.least l hl

lemma Mark.up_reduced (h : Reduced (drop y k)) (b : ¬ ∃ i, Mark a p (drop y k) i)
    (m : Mark a p y k) : Reduced y := by
  have hn (i : Fin (d+1)) (hij : i.val + 1 = k.val ∨ k.val = i.val)
      (e : pos y (k.succAbove i) = pos y k) : False := by
    refine b ⟨i,(show col y (k.succAbove i) = col y k from congrArg Prod.fst e).trans m.atCol,
      (show lab y (k.succAbove i) = lab y k from congrArg Prod.snd e).trans m.atLab,?_,?_⟩
    · intro j hj
      exact (m.cut j).mp (by wall_order)
    · intro j hj
      exact fun he => (show ¬ j.castSucc < k by wall_order) ((m.cut j).mpr he)
  intro i j hij e
  by_cases hi : i = k
  · subst i
    let l : Fin (d+1) := ⟨k.val,by wall_order⟩
    have hl : k.succAbove l = j := by
      rw [Fin.succAbove_of_le_castSucc k l le_rfl]
      apply Fin.ext
      exact hij
    exact hn l (Or.inr rfl) (hl.symm ▸ e.symm)
  by_cases hj : j = k
  · subst j
    let l : Fin (d+1) := ⟨i.val,by wall_order⟩
    have hl : k.succAbove l = i := by
      rw [Fin.succAbove_of_castSucc_lt _ _ (by dsimp [l]; wall_order)]
      rfl
    exact hn l (Or.inl hij) (hl.symm ▸ e)
  obtain ⟨i,rfl⟩ := Fin.exists_succAbove_eq hi
  obtain ⟨j,rfl⟩ := Fin.exists_succAbove_eq hj
  apply h i j _ e
  by_cases h₁ : i.castSucc < k <;> by_cases h₂ : j.castSucc < k <;>
    first | rw [Fin.succAbove_of_castSucc_lt _ _ h₁] at hij
          | rw [Fin.succAbove_of_le_castSucc _ _ (le_of_not_gt h₁)] at hij
  all_goals
    first | rw [Fin.succAbove_of_castSucc_lt _ _ h₂] at hij
          | rw [Fin.succAbove_of_le_castSucc _ _ (le_of_not_gt h₂)] at hij
    wall_order

structure Cell (n : ℕ) (a : Fin 2) where
  dim : ℕ
  top : Row.{u} n (dim+1)
  pivot : Fin (n+1)
  slot : Fin (dim+2)
  act : Active a pivot top
  red : Reduced top
  mark : Mark a pivot top slot

namespace Cell
variable (s t : Cell.{u} n a)
abbrev base : Row.{u} n s.dim := drop s.top s.slot
lemma base_act : Active a s.pivot s.base := s.mark.drop_active s.act
lemma base_red : Reduced s.base := s.mark.drop_reduced s.red
lemma base_none : ¬ ∃ i, Mark a s.pivot s.base i := s.mark.drop_unmarked s.red

lemma top_inj (h : S.mk s.top = S.mk t.top) : s = t := by
  rcases s with ⟨d,y,p,k,hp,_,m⟩
  rcases t with ⟨e,z,q,l,hq,_,r⟩
  change S.mk y = S.mk z at h
  have hd : d+1 = e+1 := congrArg S.dim h
  obtain rfl : d = e := Nat.succ.inj hd
  obtain rfl := (S.ext_iff _ _).mp h
  obtain rfl := hp.uniq hq
  obtain rfl := m.uniq r
  rfl

lemma base_inj (h : S.mk s.base = S.mk t.base) : s = t := by
  apply top_inj
  rcases s with ⟨d,y,p,k,hp,_,m⟩
  rcases t with ⟨e,z,q,l,hq,_,r⟩
  change S.mk (drop y k) = S.mk (drop z l) at h
  have hd : d = e := congrArg S.dim h
  subst e
  have eq := (S.ext_iff _ _).mp h
  have ha := r.drop_active hq
  rw [← eq] at ha
  obtain rfl := (m.drop_active hp).uniq ha
  have hc := r.cut
  rw [← eq] at hc
  obtain rfl := le_antisymm (m.cut.le hc) (hc.le m.cut)
  apply (S.ext_iff _ _).mpr
  apply row_ext
  intro i
  by_cases hi : i = k
  · subst i
    exact Prod.ext (m.atCol.trans r.atCol.symm) (m.atLab.trans r.atLab.symm)
  obtain ⟨i,rfl⟩ := Fin.exists_succAbove_eq hi
  exact congrArg (fun x => pos x i) eq

lemma top_ne : S.mk s.top ≠ S.mk t.base := by
  have ha := t.base_act
  have hn := t.base_none
  rcases t with ⟨e,z,q,l,hq,_,r⟩
  intro eq
  have hd : s.dim + 1 = e := congrArg S.dim eq
  subst e
  change Active a q (drop z l) at ha
  change ¬ ∃ i, Mark a q (drop z l) i at hn
  change S.mk s.top = S.mk (drop z l) at eq
  rw [← (S.ext_iff _ _).mp eq] at ha hn
  obtain rfl := ha.uniq s.act
  exact hn ⟨s.slot,s.mark⟩

end Cell

def matching (hn : 0 < n) (a : Fin 2) : (wall.{u} n a).PairingCore where
  ι := Cell.{u} n a
  dim := Cell.dim
  simplex := Cell.top
  index := Cell.slot
  nonDegenerate₁ s := (reduced _).mp s.red
  nonDegenerate₂ s := (reduced _).mp s.base_red
  notMem₁ s := (active_iff _ _).mpr ⟨_,s.act⟩
  notMem₂ s := (active_iff _ _).mpr ⟨_,s.base_act⟩
  injective_type₁' := Cell.top_inj _ _
  injective_type₂' := Cell.base_inj _ _
  type₁_ne_type₂' := Cell.top_ne
  surjective' z := by
    obtain ⟨d,x,hx,bx,rfl⟩ := Subcomplex.N.mk_surjective z
    obtain ⟨p,h⟩ := (active_iff x a).mp bx
    have r := (reduced _).mpr hx
    by_cases b : ∃ k, Mark a p x k
    · obtain ⟨k,m⟩ := b
      cases d with
      | zero => exact ((m.interior hn h).1 (by wall_order)).elim
      | succ d => exact ⟨⟨d,x,p,k,h,r,m⟩,Or.inl rfl⟩
    · obtain ⟨k,c⟩ := h.cut
      obtain ⟨y,m,e⟩ := c.insert a
      subst x
      exact ⟨⟨d,y,p,k,m.up_active h,m.up_reduced r b,m⟩,Or.inr rfl⟩

instance proper (hn : 0 < n) : (matching.{u} hn a).IsProper where
  isUniquelyCodimOneFace s := by
    change Cell n a at s
    apply (S.IsUniquelyCodimOneFace.iff s.base s.top).mpr
    refine ⟨s.slot,rfl,?_⟩
    intro i e
    by_contra ne
    apply s.base_none
    change drop s.top i = s.base at e
    rw [← e]
    exact s.mark.drop_other (Ne.symm ne)

instance inner (hn : 0 < n) : (matching.{u} hn a).IsInner where
  ne_zero s := (Cell.mark s |>.interior hn (Cell.act s)).1
  ne_last s := (Cell.mark s |>.interior hn (Cell.act s)).2

/-- Removing another vertex either lowers the dimension or moves the
first exceptional column strictly to the right. -/
lemma earlier {q : Fin (n+1)} {l : Fin (d+2)}
    (act : Active a p y) (m : Mark a p y k)
    (b : Active a q (drop y l)) (u : ¬ ∃ i, Mark a q (drop y l) i)
    (ne : k ≠ l) : n - q.val < n - p.val := by
  obtain ⟨i,hi,hb⟩ := b.hit
  have le : p ≤ q := (act.least (l.succAbove i) hb).trans_eq hi
  have diff : p ≠ q := by
    rintro rfl
    exact u (m.drop_other ne)
  have := p.isLt
  have := q.isLt
  wall_order

def weakRank (hn : 0 < n) (a : Fin 2) : (matching.{u} hn a).WeakRankFunction ℕ where
  rank s := n - (Cell.pivot s).val
  lt := by
    intro s t ⟨ne,le⟩ hd
    change Cell n a at s t
    rcases s with ⟨d,y,p,k,hp,hy,m⟩
    rcases t with ⟨e,z,q,l,hq,hz,r⟩
    change d = e at hd
    subst e
    obtain ⟨f,hf,hδ⟩ := N.le_iff_exists_mono.mp le.le
    change ⦋d⦌ ⟶ ⦋d+1⦌ at f
    have : Mono f := hf
    obtain ⟨i,rfl⟩ := SimplexCategory.eq_δ_of_mono f
    change drop z i = drop y k at hδ
    have hu := m.drop_unmarked hy
    have ha := m.drop_active hp
    rw [← hδ] at hu ha
    apply earlier hq r ha hu
    rintro rfl
    apply ne
    apply Cell.base_inj
    exact (S.ext_iff _ _).mpr hδ.symm

theorem inner_wall (hn : 0 < n) (a : Fin 2) :
    innerAnodyneExtensions (wall.{u} n a).ι := by
  have := (weakRank.{u} hn a).isRegular
  exact (matching hn a).pairing.innerAnodyneExtensions

def collapse (a : Fin 2) : strip.{u} 0 ⟶ (wall 0 a).toSSet :=
  project _ ≫ faceEnd _ a ≫ Subcomplex.unionProd.ι₁ _ _

lemma collapse_id (a : Fin 2) : (wall.{u} 0 a).ι ≫ collapse a = 𝟙 _ := by
  ext m x : 4
  rcases x with ⟨⟨s,t⟩,h⟩
  apply Subtype.ext
  refine Prod.ext ?_ ?_
  · rfl
  rcases (Subcomplex.mem_unionProd_iff (SSet.boundary 0) (tip a) (s,t)).mp h with ht|hs
  · exact ULift.ext (funext fun i => (ht i).symm)
  · rw [SSet.boundary_zero] at hs
    exact False.elim hs

end Wall

theorem quasi_boundary {Q : SSet.{u}} (hq : Quasicategory Q) (n : ℕ) (a : Fin 2) :
    HasLiftingProperty (Wall.wall n a).ι (terminal.from Q) := by
  cases n with
  | zero =>
    constructor
    intro f g _
    exact ⟨⟨Wall.collapse a ≫ f,by rw [← Category.assoc,Wall.collapse_id,Category.id_comp],
      Subsingleton.elim _ _⟩⟩
  | succ n => exact Wall.inner_wall (Nat.succ_pos n) a _ (mem_innerFibrations _)

theorem quasi_endpoints {Q : SSet.{u}} (hq : Quasicategory Q) : EndpointExtension Q :=
  (endpoint_boundaries Q).mpr (quasi_boundary hq)

theorem tested_quasi (Q : SSet.{u}) :
    testedFib (terminal.from Q) ↔ Quasicategory Q :=
  (tested_iff Q).trans ⟨And.left,fun h => ⟨h,quasi_endpoints h⟩⟩

theorem recognize (s : AcyclicFactor categorical.{u}) (b : AcyclicFactor horizontalTests.{u}) :
    letI := simplicialModel s
    letI := frameModel b
    ReedyPairing.{u} → Models.{u} :=
  identify_models s b (fun _ => quasi_boundary)

end Flang.Frames.Recognition
end
end

#print axioms Flang.Frames.Recognition.Wall.inner_wall
#print axioms Flang.Frames.Recognition.quasi_boundary
#print axioms Flang.Frames.Recognition.quasi_endpoints
#print axioms Flang.Frames.Recognition.tested_quasi
#print axioms Flang.Frames.Recognition.recognize
