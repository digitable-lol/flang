import Std

/- The ordinary nerve and the Segal maps in every degree.
   We use one set of arrows with source and target. The two comparison maps
   on each simplex are inverse and commute with every monotone reindexing. -/
namespace Flang.Segal

universe u

local notation "Ix " n:max => Fin (n+1)

structure OrderMap (m n : Nat) where
  val : Ix m → Ix n
  mono : ∀ {i j}, i ≤ j → val i ≤ val j

variable {m n k : Nat}

def ident (n : Nat) : OrderMap n n := ⟨id, fun h => h⟩

def after (g : OrderMap m n) (f : OrderMap k m) : OrderMap k n :=
  ⟨fun i => g.val (f.val i), fun h => g.mono (f.mono h)⟩

theorem ord_ext {f g : OrderMap m n} (h : ∀ i, f.val i = g.val i) : f = g := by
  cases f; cases g; congr; exact funext h

def constMap (m : Nat) (i : Ix n) : OrderMap m n := ⟨fun _ => i, fun _ => Nat.le_refl _⟩

def seg (i j : Ix n) (h : i ≤ j) : OrderMap 1 n where
  val k := if k.val = 0 then i else j
  mono := by
    intro a b hab
    split <;> split <;> omega

def face (i j k : Ix n) (h : i ≤ j) (g : j ≤ k) : OrderMap 2 n where
  val r := if r.val = 0 then i else if r.val = 1 then j else k
  mono := by
    intro a b hab
    split <;> split <;> (try split) <;> (try split) <;> omega

structure Simplicial where
  obj : Nat → Type u
  pull : ∀ {m n}, OrderMap m n → obj n → obj m
  unit : ∀ {n} (x : obj n), pull (ident n) x = x
  comp : ∀ {k m n} (g : OrderMap m n) (f : OrderMap k m) (x : obj n),
    pull f (pull g x) = pull (after g f) x

structure Graph where
  V : Type u
  E : Type u
  s : E → V
  t : E → V

structure Spine (G : Graph) (n : Nat) where
  v : Ix n → G.V
  e : ∀ (i j : Ix n), i.val + 1 = j.val → G.E
  src : ∀ i j h, G.s (e i j h) = v i
  tgt : ∀ i j h, G.t (e i j h) = v j

structure Category (G : Graph) where
  one : G.V → G.E
  src_one : ∀ x, G.s (one x) = x
  tgt_one : ∀ x, G.t (one x) = x
  mul : ∀ f g, G.t f = G.s g → G.E
  src : ∀ f g h, G.s (mul f g h) = G.s f
  tgt : ∀ f g h, G.t (mul f g h) = G.t g
  left : ∀ f, mul (one (G.s f)) f (tgt_one _) = f
  right : ∀ f, mul f (one (G.t f)) (src_one _).symm = f
  assoc : ∀ f g h a b,
    mul (mul f g a) h ((tgt f g a).trans b) = mul f (mul g h b) (a.trans (src g h b).symm)

variable {G : Graph}

structure Simplex (C : Category G) (n : Nat) where
  v : Ix n → G.V
  e : ∀ (i j : Ix n), i ≤ j → G.E
  src : ∀ i j h, G.s (e i j h) = v i
  tgt : ∀ i j h, G.t (e i j h) = v j
  deg : ∀ i, e i i (by omega) = C.one (v i)
  tri : ∀ i j k a b, C.mul (e i j a) (e j k b)
    ((tgt i j a).trans (src j k b).symm) = e i k (by omega)

variable {C : Category G}

theorem simplex_ext {x y : Simplex C n} (v : ∀ i, x.v i = y.v i)
    (e : ∀ i j h, x.e i j h = y.e i j h) : x = y := by
  cases x; cases y; congr
  · exact funext v
  · exact funext fun i => funext fun j => funext (e i j)

def restrictSimplex (f : OrderMap m n) (x : Simplex C n) : Simplex C m where
  v i := x.v (f.val i)
  e i j h := x.e (f.val i) (f.val j) (f.mono h)
  src _ _ _ := x.src ..
  tgt _ _ _ := x.tgt ..
  deg i := x.deg (f.val i)
  tri _ _ _ _ _ := x.tri ..

def nerve (C : Category G) : Simplicial where
  obj := Simplex C
  pull := restrictSimplex
  unit _ := rfl
  comp _ _ _ := rfl

def adjacent (x : Simplex C n) : Spine G n where
  v := x.v
  e i j h := x.e i j (by omega)
  src _ _ _ := x.src ..
  tgt _ _ _ := x.tgt ..


theorem spine_ext {x y : Spine G n} (v : ∀ i, x.v i = y.v i)
    (e : ∀ i j h, x.e i j h = y.e i j h) : x = y := by
  cases x; cases y; congr
  · exact funext v
  · exact funext fun i => funext fun j => funext (e i j)

theorem same_edge {x y : Simplex C n} (h : adjacent x = adjacent y)
    (i j : Ix n) (ij : i ≤ j) : x.e i j ij = y.e i j ij := by
  have v : ∀ i, x.v i = y.v i := fun i => congrArg (fun z => z.v i) h
  by_cases same : i = j
  · subst j; rw [x.deg, y.deg, v]
  by_cases next : i.val + 1 = j.val
  · exact congrArg (fun z => z.e i j next) h
  let k : Ix n := ⟨j.val-1, by omega⟩
  have succ : k.val+1 = j.val := by change j.val - 1 + 1 = j.val; omega
  have ik : i ≤ k := by omega
  have kj : k ≤ j := by omega
  have short : x.e k j kj = y.e k j kj := congrArg (fun z => z.e k j succ) h
  have long := same_edge h i k ik
  rw [← x.tri i k j ik kj, ← y.tri i k j ik kj]
  congr 1
termination_by j.val - i.val
decreasing_by omega

theorem simplex_unique {x y : Simplex C n} (h : adjacent x = adjacent y) : x = y :=
  simplex_ext (fun i => congrArg (fun z => z.v i) h) (same_edge h)

theorem mul_congr {f f' g g' : G.E} {a : G.t f = G.s g} {b : G.t f' = G.s g'}
    (hf : f = f') (hg : g = g') : C.mul f g a = C.mul f' g' b := by
  subst f' g'
  rfl

def fold (C : Category G) (p : Spine G n) (i j : Ix n) (ij : i ≤ j) :
    {f : G.E // G.s f = p.v i ∧ G.t f = p.v j} :=
  if same : i = j then
    ⟨C.one (p.v i), C.src_one _, (C.tgt_one _).trans (congrArg p.v same)⟩
  else
    let k : Ix n := ⟨j.val-1, by omega⟩
    have succ : k.val+1 = j.val := by change j.val - 1 + 1 = j.val; omega
    let f := fold C p i k (by omega)
    let g := p.e k j succ
    have a : G.t f.val = G.s g := f.property.2.trans (p.src k j succ).symm
    ⟨C.mul f.val g a, (C.src _ _ _).trans f.property.1, (C.tgt _ _ _).trans (p.tgt k j succ)⟩
termination_by j.val - i.val
decreasing_by omega

variable (C : Category G) (p : Spine G n)

theorem fold_self (i : Ix n) : (fold C p i i (by omega)).val = C.one (p.v i) := by
  rw [fold]; simp only [↓reduceDIte]

theorem fold_step (i k j : Ix n) (ik : i ≤ k) (s : k.val+1 = j.val) :
    (fold C p i j (by omega)).val = C.mul (fold C p i k ik).val (p.e k j s)
      ((fold C p i k ik).property.2.trans (p.src _ _ _).symm) := by
  conv => lhs; rw [fold]; simp only [show i ≠ j by omega, ↓reduceDIte]
  have he : k = (⟨j.val-1, Nat.lt_of_le_of_lt (Nat.sub_le _ _) j.isLt⟩ : Ix n) := Fin.ext (by change k.val = j.val-1; omega)
  subst k; rfl

theorem fold_next (i j : Ix n) (s : i.val+1 = j.val) :
    (fold C p i j (by omega)).val = p.e i j s := by
  rw [fold_step C p i i j (by omega) s]
  exact (mul_congr ((fold_self C p i).trans (congrArg C.one (p.src i j s).symm)) rfl).trans (C.left _)

theorem fold_split (i j k : Ix n) (a : i ≤ j) (b : j ≤ k) :
    C.mul (fold C p i j a).val (fold C p j k b).val
      ((fold C p i j a).property.2.trans (fold C p j k b).property.1.symm)
      = (fold C p i k (by omega)).val := by
  by_cases same : j = k
  · subst k
    exact (mul_congr rfl ((fold_self C p j).trans (congrArg C.one (fold C p i j a).property.2.symm))).trans
      (C.right _)
  let r : Ix n := ⟨k.val-1, by omega⟩
  have s : r.val+1 = k.val := by change k.val - 1 + 1 = k.val; omega
  have jr : j ≤ r := by omega
  have ir : i ≤ r := by omega
  have u := (fold C p i j a).property.2.trans (fold C p j r jr).property.1.symm
  have v := (fold C p j r jr).property.2.trans (p.src r k s).symm
  have assoc := C.assoc _ _ _ u v
  exact ((mul_congr rfl (fold_step C p j r k jr s)).trans assoc.symm).trans
    ((mul_congr (fold_split i j r a jr) rfl).trans (fold_step C p i r k ir s).symm)
termination_by k.val - j.val
decreasing_by omega

def extend : Simplex C n where
  v := p.v
  e i j h := (fold C p i j h).val
  src i j h := (fold C p i j h).property.1
  tgt i j h := (fold C p i j h).property.2
  deg := fold_self C p
  tri := fold_split C p

theorem extend_spine : adjacent (extend C p) = p := spine_ext (fun _ => rfl) (fold_next C p)

theorem extend_unique : ∃ x : Simplex C n, adjacent x = p ∧ ∀ y, adjacent y = p → y = x :=
  ⟨extend C p, extend_spine C p, fun _ h => simplex_unique (h.trans (extend_spine C p).symm)⟩

namespace Simplicial

variable (X : Simplicial)

def graph : Graph where
  V := X.obj 0
  E := X.obj 1
  s := X.pull (constMap 0 (0 : Ix 1))
  t := X.pull (constMap 0 (1 : Ix 1))

def vertex (x : X.obj n) (i : Ix n) := X.pull (constMap 0 i) x
def edge (x : X.obj n) (i j : Ix n) (a : i ≤ j) := X.pull (seg i j a) x

theorem vertex_pull (f : OrderMap m n) (x : X.obj n) (i : Ix m) :
    X.vertex (X.pull f x) i = X.vertex x (f.val i) := X.comp ..

theorem edge_pull (f : OrderMap m n) (x : X.obj n) (i j : Ix m) (a : i ≤ j) :
    X.edge (X.pull f x) i j a = X.edge x (f.val i) (f.val j) (f.mono a) := by
  unfold edge
  rw [X.comp]
  congr 1
  apply ord_ext
  intro k
  simp only [after, seg]
  split <;> rfl

theorem src_edge (x : X.obj n) (i j : Ix n) (a : i ≤ j) :
    X.graph.s (X.edge x i j a) = X.vertex x i :=
  X.vertex_pull (seg i j a) x 0

theorem tgt_edge (x : X.obj n) (i j : Ix n) (a : i ≤ j) :
    X.graph.t (X.edge x i j a) = X.vertex x j :=
  X.vertex_pull (seg i j a) x 1

theorem edge_one (x : X.obj 1) : X.edge x 0 1 (by decide) = x := by
  have e : seg (0 : Ix 1) 1 (by decide) = ident 1 := by
    apply ord_ext
    intro k
    show (if k.val = 0 then (0 : Ix 1) else 1) = k
    split
    · apply Fin.ext; change 0 = k.val; omega
    · apply Fin.ext; change 1 = k.val; omega
  unfold edge
  rw [e, X.unit]

theorem vertex_zero (x : X.obj 0) : X.vertex x 0 = x := by
  have e : constMap 0 (0 : Ix 0) = ident 0 := by
    apply ord_ext
    intro k
    show (0 : Ix 0) = k
    omega
  unfold vertex
  rw [e, X.unit]

def spine (x : X.obj n) : Spine X.graph n where
  v := X.vertex x
  e i j h := X.edge x i j (by omega)
  src _ _ _ := X.src_edge ..
  tgt _ _ _ := X.tgt_edge ..

def SegalCondition : Prop :=
  ∀ n (p : Spine X.graph n), ∃ x : X.obj n, X.spine x = p ∧ ∀ y, X.spine y = p → y = x

end Simplicial

def downSpine (p : Spine (nerve C).graph n) : Spine G n where
  v i := (p.v i).v 0
  e i j h := (p.e i j h).e 0 1 (by decide)
  src i j h := ((p.e i j h).src 0 1 (by decide)).trans
    (congrArg (fun z : Simplex C 0 => z.v 0) (p.src i j h))
  tgt i j h := ((p.e i j h).tgt 0 1 (by decide)).trans
    (congrArg (fun z : Simplex C 0 => z.v 0) (p.tgt i j h))

theorem down_spine (x : Simplex C n) : downSpine C ((nerve C).spine x) = adjacent x := rfl

theorem point_ext {x y : Simplex C 0} (h : x.v 0 = y.v 0) : x = y := by
  apply simplex_unique
  apply spine_ext
  · intro i
    have e : i = 0 := Fin.ext (by change i.val = 0; omega)
    subst i; exact h
  · intro i j a; omega

theorem line_ext {x y : Simplex C 1} (h : x.e 0 1 (by decide) = y.e 0 1 (by decide)) : x = y := by
  apply simplex_unique
  apply spine_ext
  · intro i
    change x.v i = y.v i
    by_cases same : i.val = 0
    · have eq : i = 0 := Fin.ext same
      subst i
      exact ((x.src 0 1 (by decide)).symm.trans (congrArg G.s h)).trans (y.src ..)
    · have eq : i = 1 := Fin.ext (by change i.val = 1; omega)
      subst i
      exact ((x.tgt 0 1 (by decide)).symm.trans (congrArg G.t h)).trans (y.tgt ..)
  · intro i j a
    have f : i = 0 := Fin.ext (by change i.val = 0; omega)
    have g : j = 1 := Fin.ext (by change j.val = 1; omega)
    subst i j; exact h

theorem down_injective (x y : Spine (nerve C).graph n) (eq : downSpine C x = downSpine C y) :
    x = y := by
  apply spine_ext
  · intro i
    exact point_ext C (congrArg (fun z => z.v i) eq)
  · intro i j a
    exact line_ext C (congrArg (fun z => z.e i j a) eq)

theorem nerve_segal : (nerve C).SegalCondition := by
  intro n p
  obtain ⟨x,h,uniq⟩ := extend_unique C (downSpine C p)
  refine ⟨x, down_injective C _ _ h, ?_⟩
  intro y e
  exact uniq y (congrArg (downSpine C) e)


def pairPath (f g : G.E) (a : G.t f = G.s g) : Spine G 2 where
  v i := if i.val = 0 then G.s f else if i.val = 1 then G.t f else G.t g
  e i _ _ := if i.val = 0 then f else g
  src i j h := by repeat' first | split | rfl | exact a.symm | omega
  tgt i j h := by split <;> split <;> (try split) <;> first | rfl | omega

def triplePath (f g h : G.E) (a : G.t f = G.s g) (b : G.t g = G.s h) : Spine G 3 where
  v i := if i.val = 0 then G.s f else if i.val = 1 then G.t f else if i.val = 2 then G.t g else G.t h
  e i _ _ := if i.val = 0 then f else if i.val = 1 then g else h
  src i j p := by
    repeat' first | split | rfl | exact a.symm | exact b.symm | omega
  tgt i j p := by
    repeat' first | split | rfl | omega

namespace Simplicial

variable {X : Simplicial} (S : X.SegalCondition)

theorem same_simplex (S : X.SegalCondition) {x y : X.obj n} (e : X.spine x = X.spine y) : x = y := by
  obtain ⟨_,_,u⟩ := S n (X.spine y)
  exact (u x e).trans (u y rfl).symm

noncomputable def fill (S : X.SegalCondition) (p : Spine X.graph n) := (S n p).choose

theorem filled (p : Spine X.graph n) : X.spine (fill S p) = p := (S n p).choose_spec.1

def identityEdge (X : Simplicial) (v : X.obj 0) : X.obj 1 := X.pull (constMap 1 0) v

theorem edge_degenerate (x : X.obj n) (i : Ix n) :
    X.edge x i i (by omega) = X.identityEdge (X.vertex x i) := by
  unfold edge identityEdge vertex
  rw [X.comp]
  congr 1
  apply ord_ext
  intro k
  simp [seg,after,constMap]

theorem start_id (X : Simplicial) (v : X.obj 0) : X.graph.s (X.identityEdge v) = v :=
  (X.vertex_pull (constMap 1 0) v 0).trans (X.vertex_zero v)

theorem end_id (X : Simplicial) (v : X.obj 0) : X.graph.t (X.identityEdge v) = v :=
  (X.vertex_pull (constMap 1 0) v 1).trans (X.vertex_zero v)

noncomputable def product (S : X.SegalCondition) (f g : X.obj 1) (a : X.graph.t f = X.graph.s g) :=
  X.edge (fill S (pairPath f g a)) 0 2 (by decide)

theorem product_src (f g : X.obj 1) (a : X.graph.t f = X.graph.s g) :
    X.graph.s (product S f g a) = X.graph.s f :=
  (X.src_edge _ _ _ _).trans (congrArg (fun z => z.v 0) (filled S (pairPath f g a)))

theorem product_tgt (f g : X.obj 1) (a : X.graph.t f = X.graph.s g) :
    X.graph.t (product S f g a) = X.graph.t g :=
  (X.tgt_edge _ _ _ _).trans (congrArg (fun z => z.v 2) (filled S (pairPath f g a)))

theorem product_triangle {x : X.obj 2} {f g : X.obj 1}
    (a : X.graph.t f = X.graph.s g)
    (u : X.edge x 0 1 (by decide) = f) (v : X.edge x 1 2 (by decide) = g) :
    product S f g a = X.edge x 0 2 (by decide) := by
  have z0 : (0 : Ix 2).val = 0 := rfl
  have z1 : (1 : Ix 2).val = 1 := rfl
  have z2 : (2 : Ix 2).val = 2 := rfl
  have eq : X.spine x = pairPath f g a := by
    apply spine_ext
    · intro i
      have : i = 0 ∨ i = 1 ∨ i = 2 := by omega
      rcases this with rfl | rfl | rfl
      · exact (X.src_edge x 0 1 (by decide)).symm.trans (congrArg X.graph.s u)
      · exact (X.tgt_edge x 0 1 (by decide)).symm.trans (congrArg X.graph.t u)
      · exact (X.tgt_edge x 1 2 (by decide)).symm.trans (congrArg X.graph.t v)
    · intro i j h
      have : (i = 0 ∧ j = 1) ∨ (i = 1 ∧ j = 2) := by omega
      rcases this with ⟨rfl,rfl⟩ | ⟨rfl,rfl⟩
      · exact u
      · exact v
  unfold product
  rw [same_simplex S ((filled S _).trans eq.symm)]

theorem triangle (x : X.obj n) (i j k : Ix n) (a : i ≤ j) (b : j ≤ k) {f g : X.obj 1}
    (e : X.graph.t f = X.graph.s g)
    (u : X.edge x i j a = f) (v : X.edge x j k b = g) :
    product S f g e = X.edge x i k (by omega) := by
  let d := face i j k a b
  exact (product_triangle S (x := X.pull d x) e
    ((X.edge_pull d x 0 1 (by decide)).trans u)
    ((X.edge_pull d x 1 2 (by decide)).trans v)).trans (X.edge_pull d x 0 2 (by decide))

theorem assoc (f g h : X.obj 1) (a : X.graph.t f = X.graph.s g) (b : X.graph.t g = X.graph.s h) :
    product S (product S f g a) h ((product_tgt S f g a).trans b) =
    product S f (product S g h b) (a.trans (product_src S g h b).symm) := by
  let p := triplePath (G := X.graph) f g h a b
  let x := fill S p
  have u : X.edge x 0 1 (by decide) = f := congrArg (fun z => z.e 0 1 (by decide)) (filled S p)
  have v : X.edge x 1 2 (by decide) = g := congrArg (fun z => z.e 1 2 (by decide)) (filled S p)
  have w : X.edge x 2 3 (by decide) = h := congrArg (fun z => z.e 2 3 (by decide)) (filled S p)
  have fg := triangle S x 0 1 2 (by decide) (by decide) a u v
  have gh := triangle S x 1 2 3 (by decide) (by decide) b v w
  exact (triangle S x 0 2 3 (by decide) (by decide) _ fg.symm w).trans
    (triangle S x 0 1 3 (by decide) (by decide) _ u gh.symm).symm

noncomputable def reconstruct (S : X.SegalCondition) : Category X.graph where
  one := X.identityEdge
  src_one := X.start_id
  tgt_one := X.end_id
  mul := product S
  src := product_src S
  tgt := product_tgt S
  left f := (triangle S f 0 0 1 (by decide) (by decide) (X.end_id _)
    (edge_degenerate f 0) (X.edge_one f)).trans (X.edge_one f)
  right f := (triangle S f 0 1 1 (by decide) (by decide) (X.start_id _).symm
    (X.edge_one f) (edge_degenerate f 1)).trans (X.edge_one f)
  assoc := assoc S

noncomputable def compareSimplex (S : X.SegalCondition) (x : X.obj n) : Simplex (reconstruct S) n where
  v := X.vertex x
  e := X.edge x
  src := X.src_edge x
  tgt := X.tgt_edge x
  deg := edge_degenerate x
  tri i j k a b := triangle S x i j k a b _ rfl rfl

theorem compare_natural (f : OrderMap m n) (x : X.obj n) :
    compareSimplex S (X.pull f x) = restrictSimplex f (compareSimplex S x) :=
  simplex_ext (X.vertex_pull f x) (X.edge_pull f x)

theorem compare_bijective (y : Simplex (reconstruct S) n) :
    ∃ x : X.obj n, compareSimplex S x = y ∧ ∀ z, compareSimplex S z = y → z = x := by
  refine ⟨fill S (adjacent y), simplex_unique (filled S _), ?_⟩
  intro z hz
  exact same_simplex S ((congrArg adjacent hz).trans (filled S _).symm)

structure Map (X Y : Simplicial) where
  app : ∀ {n}, X.obj n → Y.obj n
  natural : ∀ {m n} (f : OrderMap m n) (x : X.obj n), app (X.pull f x) = Y.pull f (app x)

structure Iso (X Y : Simplicial) where
  toMap : Map X Y
  inv : Map Y X
  left : ∀ {n} (x : X.obj n), inv.app (toMap.app x) = x
  right : ∀ {n} (y : Y.obj n), toMap.app (inv.app y) = y

variable {Y : Simplicial}

noncomputable def comparison (S : X.SegalCondition) : Iso X (nerve (reconstruct S)) where
  toMap := ⟨compareSimplex S,compare_natural S⟩
  inv := {
    app := fun y => fill S (adjacent y)
    natural := by
      intro m n f y
      change fill S (adjacent (restrictSimplex f y)) = X.pull f (fill S (adjacent y))
      apply same_simplex S
      rw [filled]
      have h : compareSimplex S (fill S (adjacent y)) = y := simplex_unique (filled S _)
      exact (congrArg adjacent ((compare_natural S f _).trans (congrArg (restrictSimplex f) h))).symm
  }
  left _ := same_simplex S (filled S _)
  right _ := simplex_unique (filled S _)

def Map.onSpine (F : Map X Y) (p : Spine X.graph n) : Spine Y.graph n where
  v i := F.app (p.v i)
  e i j h := F.app (p.e i j h)
  src i j h := (F.natural (constMap 0 (0 : Ix 1)) (p.e i j h)).symm.trans (congrArg F.app (p.src i j h))
  tgt i j h := (F.natural (constMap 0 (1 : Ix 1)) (p.e i j h)).symm.trans (congrArg F.app (p.tgt i j h))

theorem Map.map_spine (F : Map X Y) (x : X.obj n) : F.onSpine (X.spine x) = Y.spine (F.app x) :=
  spine_ext (fun i => F.natural (constMap 0 i) x) (fun i j h => F.natural (seg i j (by omega)) x)

theorem transport_segal (F : Iso X Y) (s : Y.SegalCondition) : X.SegalCondition := by
  intro n p
  obtain ⟨y,h,uniq⟩ := s n (F.toMap.onSpine p)
  refine ⟨F.inv.app y, ?_, ?_⟩
  · rw [← F.inv.map_spine, h]
    exact spine_ext (fun i => F.left (p.v i)) (fun i j a => F.left (p.e i j a))
  · intro x e
    have eq := uniq (F.toMap.app x) ((F.toMap.map_spine x).symm.trans (congrArg F.toMap.onSpine e))
    exact (F.left x).symm.trans (congrArg F.inv.app eq)

theorem characterization (X : Simplicial.{u}) : X.SegalCondition ↔
    ∃ (G : Graph.{u}) (C : Category G), Nonempty (Iso X (nerve C)) := by
  constructor
  · intro h
    exact ⟨X.graph, reconstruct h, ⟨comparison h⟩⟩
  · rintro ⟨G,C,⟨F⟩⟩
    exact transport_segal F (nerve_segal C)

end Simplicial

end Flang.Segal

/- Spans with an explicit apex. Compose left to right, using the pullback
   of the two inner legs. A 2-cell fixes both feet. -/
namespace Flang.Segal

universe u

structure Span (X Y : Type u) where
  apex : Type u
  l : apex → X
  r : apex → Y

namespace Span

variable {X Y Z W V : Type u}
variable {A A' A'' : Span X Y} {B B' B'' : Span Y Z} {C C' : Span Z W} {D : Span W V}

structure Cell (A A' : Span X Y) where
  val : A.apex → A'.apex
  left : ∀ a, A'.l (val a) = A.l a
  right : ∀ a, A'.r (val a) = A.r a

theorem cell_ext {f g : Cell A A'} (h : ∀ a, f.val a = g.val a) : f = g := by
  cases f; cases g; congr; exact funext h

def unit (A : Span X Y) : Cell A A := ⟨id, fun _ => rfl, fun _ => rfl⟩

def vertical (f : Cell A A') (g : Cell A' A'') : Cell A A'' :=
  ⟨fun a => g.val (f.val a), fun a => (g.left _).trans (f.left a), fun a => (g.right _).trans (f.right a)⟩

theorem vertical_left (f : Cell A A') : vertical (unit A) f = f := rfl
theorem vertical_right (f : Cell A A') : vertical f (unit A') = f := rfl

theorem vertical_assoc {E : Span X Y} (f : Cell A A') (g : Cell A' A'') (h : Cell A'' E) :
    vertical (vertical f g) h = vertical f (vertical g h) := rfl

structure Pair (A : Span X Y) (B : Span Y Z) where
  fst : A.apex
  snd : B.apex
  mid : A.r fst = B.l snd

def lift {P : Type u} (a : P → A.apex) (b : P → B.apex) (h : ∀ p, A.r (a p) = B.l (b p)) :
    P → Pair A B := fun p => ⟨a p,b p,h p⟩

theorem pullback {P : Type u} (a : P → A.apex) (b : P → B.apex) (h : ∀ p, A.r (a p) = B.l (b p)) :
    ∃ k : P → Pair A B, (∀ p, (k p).fst = a p) ∧ (∀ p, (k p).snd = b p) ∧
      ∀ j : P → Pair A B, (∀ p, (j p).fst = a p) → (∀ p, (j p).snd = b p) → j = k := by
  refine ⟨lift a b h, fun _ => rfl, fun _ => rfl, ?_⟩
  intro j u v
  funext p
  have ha := u p
  have hb := v p
  unfold lift
  cases e : j p with
  | mk x y m =>
    rw [e] at ha hb
    cases ha; cases hb; rfl

def diagonal (X : Type u) : Span X X := ⟨X,id,id⟩

def join (A : Span X Y) (B : Span Y Z) : Span X Z :=
  ⟨Pair A B, fun p => A.l p.fst, fun p => B.r p.snd⟩

def horizontal (f : Cell A A') (g : Cell B B') : Cell (join A B) (join A' B') :=
  ⟨fun p => ⟨f.val p.fst, g.val p.snd, (f.right _).trans (p.mid.trans (g.left _).symm)⟩,
   fun p => f.left p.fst, fun p => g.right p.snd⟩

theorem horizontal_unit : horizontal (unit A) (unit B) = unit (join A B) := rfl

theorem interchange (f : Cell A A') (g : Cell B B') (h : Cell A' A'') (k : Cell B' B'') :
    vertical (horizontal f g) (horizontal h k) = horizontal (vertical f h) (vertical g k) := rfl

def alpha (A : Span X Y) (B : Span Y Z) (C : Span Z W) :
    Cell (join (join A B) C) (join A (join B C)) :=
  ⟨fun p => ⟨p.fst.fst,⟨p.fst.snd,p.snd,p.mid⟩,p.fst.mid⟩, fun _ => rfl, fun _ => rfl⟩

def unalpha (A : Span X Y) (B : Span Y Z) (C : Span Z W) :
    Cell (join A (join B C)) (join (join A B) C) :=
  ⟨fun p => ⟨⟨p.fst,p.snd.fst,p.mid⟩,p.snd.snd,p.snd.mid⟩, fun _ => rfl, fun _ => rfl⟩

def lam (A : Span X Y) : Cell (join (diagonal X) A) A :=
  ⟨fun p => p.snd, fun p => p.mid.symm, fun _ => rfl⟩

def rho (A : Span X Y) : Cell (join A (diagonal Y)) A :=
  ⟨fun p => p.fst, fun _ => rfl, fun p => p.mid⟩

def unlam (A : Span X Y) : Cell A (join (diagonal X) A) :=
  ⟨fun a => ⟨A.l a,a,rfl⟩, fun _ => rfl, fun _ => rfl⟩

def unrho (A : Span X Y) : Cell A (join A (diagonal Y)) :=
  ⟨fun a => ⟨a,A.r a,rfl⟩, fun _ => rfl, fun _ => rfl⟩

theorem associator_iso :
    vertical (alpha A B C) (unalpha A B C) = unit _ ∧ vertical (unalpha A B C) (alpha A B C) = unit _ :=
  ⟨rfl,rfl⟩

theorem left_iso : vertical (lam A) (unlam A) = unit _ ∧ vertical (unlam A) (lam A) = unit _ := by
  refine ⟨cell_ext ?_,rfl⟩
  rintro ⟨x,a,h⟩
  change x = A.l a at h
  subst x; rfl

theorem right_iso : vertical (rho A) (unrho A) = unit _ ∧ vertical (unrho A) (rho A) = unit _ := by
  refine ⟨cell_ext ?_,rfl⟩
  rintro ⟨a,y,h⟩
  change A.r a = y at h
  subst y; rfl

theorem left_natural (f : Cell A A') :
    vertical (lam A) f = vertical (horizontal (unit (diagonal X)) f) (lam A') := rfl

theorem right_natural (f : Cell A A') :
    vertical (rho A) f = vertical (horizontal f (unit (diagonal Y))) (rho A') := rfl

theorem natural (f : Cell A A') (g : Cell B B') (h : Cell C C') :
    vertical (alpha A B C) (horizontal f (horizontal g h)) =
    vertical (horizontal (horizontal f g) h) (alpha A' B' C') := rfl

theorem triangle :
    vertical (alpha A (diagonal Y) B) (horizontal (unit A) (lam B)) = horizontal (rho A) (unit B) := rfl

theorem pentagon :
    vertical (vertical (horizontal (alpha A B C) (unit D)) (alpha A (join B C) D))
      (horizontal (unit A) (alpha B C D)) =
    vertical (alpha (join A B) C D) (alpha A B (join C D)) := rfl

structure Monad (T : Span X X) where
  eta : Cell (diagonal X) T
  mu : Cell (join T T) T
  left : vertical (horizontal eta (unit T)) mu = lam T
  right : vertical (horizontal (unit T) eta) mu = rho T
  assoc : vertical (horizontal mu (unit T)) mu =
    vertical (vertical (alpha T T T) (horizontal (unit T) mu)) mu

end Span

open Span

def arrows (G : Graph) : Span G.V G.V := ⟨G.E,G.s,G.t⟩

variable {G H : Graph}

def Category.toMonad (K : Category G) : Span.Monad (arrows G) where
  eta := ⟨K.one,K.src_one,K.tgt_one⟩
  mu := ⟨fun p => K.mul p.fst p.snd p.mid, fun p => K.src _ _ _, fun p => K.tgt _ _ _⟩
  left := by
    apply cell_ext
    rintro ⟨x,f,h⟩
    change x = G.s f at h
    subst x
    exact K.left f
  right := by
    apply cell_ext
    rintro ⟨f,x,h⟩
    change G.t f = x at h
    subst x
    exact K.right f
  assoc := cell_ext fun p => K.assoc p.fst.fst p.fst.snd p.snd p.fst.mid p.mid

def recover (M : Span.Monad (arrows G)) : Category G where
  one := M.eta.val
  src_one := M.eta.left
  tgt_one := M.eta.right
  mul f g h := M.mu.val ⟨f,g,h⟩
  src f g h := M.mu.left ⟨f,g,h⟩
  tgt f g h := M.mu.right ⟨f,g,h⟩
  left f := congrArg (fun c => c.val ⟨G.s f,f,rfl⟩) M.left
  right f := congrArg (fun c => c.val ⟨f,G.t f,rfl⟩) M.right
  assoc f g h a b := congrArg (fun c => c.val ⟨⟨f,g,a⟩,h,b⟩) M.assoc

theorem recover_category (K : Category G) : recover K.toMonad = K := rfl
theorem recover_monad (M : Span.Monad (arrows G)) : (recover M).toMonad = M := rfl

/- Varying the feet together gives the usual functors. These are maps
   over a function on objects, with squares for the unit and multiplication.
   They are not arbitrary lax morphisms whose underlying 1-cell is a span. -/
structure Graph.Map (G H : Graph) where
  obj : G.V → H.V
  arr : G.E → H.E
  src : ∀ a, H.s (arr a) = obj (G.s a)
  tgt : ∀ a, H.t (arr a) = obj (G.t a)

namespace Graph.Map

variable {J : Graph}

def identity (G : Graph) : G.Map G := ⟨id,id,fun _ => rfl,fun _ => rfl⟩

def thenMap (F : G.Map H) (L : H.Map J) : G.Map J :=
  ⟨fun x => L.obj (F.obj x), fun a => L.arr (F.arr a),
   fun a => (L.src _).trans (congrArg L.obj (F.src a)),
   fun a => (L.tgt _).trans (congrArg L.obj (F.tgt a))⟩

theorem composable (F : G.Map H) {a b : G.E} (h : G.t a = G.s b) : H.t (F.arr a) = H.s (F.arr b) :=
  (F.tgt _).trans ((congrArg F.obj h).trans (F.src _).symm)

def onPairs (F : G.Map H) (p : Span.Pair (arrows G) (arrows G)) : Span.Pair (arrows H) (arrows H) :=
  ⟨F.arr p.fst, F.arr p.snd, F.composable p.mid⟩

structure Functorial (F : G.Map H) (K : Category G) (L : Category H) : Prop where
  id : ∀ x, F.arr (K.one x) = L.one (F.obj x)
  comp : ∀ a b h, F.arr (K.mul a b h) = L.mul (F.arr a) (F.arr b) (F.composable h)

structure RespectsMonad (F : G.Map H) (M : Span.Monad (arrows G)) (N : Span.Monad (arrows H)) : Prop where
  eta : (fun x => F.arr (M.eta.val x)) = fun x => N.eta.val (F.obj x)
  mu : (fun p => F.arr (M.mu.val p)) = fun p => N.mu.val (F.onPairs p)

theorem maps_iff (F : G.Map H) (K : Category G) (L : Category H) :
    F.Functorial K L ↔ F.RespectsMonad K.toMonad L.toMonad := by
  constructor
  · intro h
    exact ⟨funext h.id, funext fun p => h.comp p.fst p.snd p.mid⟩
  · intro h
    exact ⟨congrFun h.eta, fun a b e => congrFun h.mu ⟨a,b,e⟩⟩

theorem identity_respects (M : Span.Monad (arrows G)) : (identity G).RespectsMonad M M := ⟨rfl,rfl⟩

theorem composite_respects {F : G.Map H} {L : H.Map J} {M : Span.Monad (arrows G)}
    {N : Span.Monad (arrows H)} {P : Span.Monad (arrows J)}
    (f : F.RespectsMonad M N) (g : L.RespectsMonad N P) : (F.thenMap L).RespectsMonad M P :=
  ⟨funext fun x => (congrArg L.arr (congrFun f.eta x)).trans (congrFun g.eta (F.obj x)),
   funext fun p => (congrArg L.arr (congrFun f.mu p)).trans (congrFun g.mu (F.onPairs p))⟩

end Graph.Map

theorem segal_iff_span (X : Simplicial.{u}) : X.SegalCondition ↔
    ∃ (G : Graph.{u}) (M : Span.Monad (arrows G)), Nonempty (Simplicial.Iso X (nerve (recover M))) := by
  rw [Simplicial.characterization]
  constructor
  · rintro ⟨K,C,i⟩
    exact ⟨K,C.toMonad,i⟩
  · rintro ⟨K,M,i⟩
    exact ⟨K,recover M,i⟩

end Flang.Segal
