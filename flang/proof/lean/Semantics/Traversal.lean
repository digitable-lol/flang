import Semantics.Positions
import Semantics.Termination

namespace «Эталон».Traversal
open «Образ»

private theorem step (P : «Программа») (m : Nat) (ρ : «Среда») (e : «Выр») :
    «выч» P (m+1) ρ e = «шаг» P («выч» P m) ρ e := rfl

/-- All strings are leaves, including a one-character string matched
    by a cons pattern. Captures and list elements are strictly smaller. -/
noncomputable def rank : «Зн» → Nat
  | .«строка» _ => 0
  | v => sizeOf v

def bound (n : Nat) (ρ : «Среда») := ∀ b ∈ ρ, rank b.2 ≤ n

theorem rank_le (v : «Зн») : rank v ≤ sizeOf v := by
  cases v <;> simp [rank]

theorem subitem (xs : List «Зн») (a : «Зн») (ha : a ∈ xs) :
    rank a < rank (.«список» xs) := by
  have hh := List.sizeOf_lt_of_mem ha
  have h := rank_le a
  simp [rank] at h ⊢
  omega

theorem capture (k : String) (cap : «Среда») (a : String × «Зн») (ha : a ∈ cap) :
    rank a.2 < rank (.«вариант» k cap) := by
  have hh := List.sizeOf_lt_of_mem ha
  have h := rank_le a.2
  cases a
  simp [rank] at h hh ⊢
  omega

theorem lookup (n : Nat) (ρ : «Среда») (hn : bound n ρ) (x : String) (v : «Зн»)
    (hx : «найти» x ρ = some v) : rank v ≤ n := by
  induction ρ with
  | nil => cases hx
  | cons p ps ih =>
    rw [«найти»] at hx
    split at hx
    · cases hx
      exact hn p (by simp)
    · exact ih (fun b hb => hn b (by simp [hb])) hx

theorem closure (n : Nat) (g : «Функция») (cap : «Среда») (y : «Зн»)
    (hc : bound n cap) (hy : rank y ≤ n) : bound n («связатьСЗахватом» g cap [y]) := by
  intro b hb
  unfold «связатьСЗахватом» at hb
  rcases List.mem_append.mp hb with hb | hb
  · obtain ⟨p,_,h⟩ := List.mem_filterMap.mp hb
    split at h
    · rename_i a ha
      cases h
      exact hc a (List.mem_of_find?_eq_some ha)
    · cases h
  · unfold «привязать» at hb
    cases hp : «свободныеПараметры» g cap with
    | nil => simp [hp] at hb
    | cons p ps =>
      simp [hp] at hb
      subst b
      exact hy

def ends (P : «Программа») (g : «Функция») (ρ : «Среда») : Prop :=
  ∃ N, ∀ m, N ≤ m → «вызватьТело» («выч» P m) g ρ ≠ .error .«топливо»

def smaller (P : «Программа») (n : Nat) : Prop :=
  0 < n → ∀ g ∈ P, ∀ ρ, (∀ b ∈ ρ, rank b.2 < n) → ends P g ρ

def callback (f y : String) : «Выр» := .«применить» (.«имя» f) [.«имя» y]

theorem tag_mem (P : «Программа») (k : String) (g : «Функция») (h : «функцияТега» P k = some g) : g ∈ P := by
  unfold «функцияТега» at h
  split at h
  · rename_i u hu
    cases h
    exact List.mem_of_find?_eq_some hu
  · exact List.mem_of_find?_eq_some h

/-- The caller passes a value from the list to a closure obtained from
    the current environment. If the callback is missing or malformed, the
    evaluator returns an ordinary error, never an infinite computation. -/
theorem callback_ends (P : «Программа») (n : Nat) (ih : smaller P n)
    (f y : String) (u : Option «Зн») (w : «Зн»)
    (hu : ∀ a, u = some a → rank a ≤ n) (hw : rank w < n ∨ rank w = 0) :
    ∃ N, ∀ m, N ≤ m → ∀ ρ, «найти» f ρ = u → «найти» y ρ = some w →
      «выч» P m ρ (callback f y) ≠ .error .«топливо» := by
  cases u with
  | none =>
    refine ⟨2,fun m hm ρ hf hy => ?_⟩
    obtain ⟨k,rfl⟩ : ∃ k, m = k+2 := ⟨m-2,by omega⟩
    simp [step, «шаг», callback, hf, «беда», bind, Except.bind]
  | some a =>
    have hh := hu a rfl
    cases a with
    | «вариант» tag cap =>
      cases hg : «функцияТега» P tag with
      | none =>
        refine ⟨2,fun m hm ρ hf hy => ?_⟩
        obtain ⟨k,rfl⟩ : ∃ k, m = k+2 := ⟨m-2,by omega⟩
        simp [step, «шаг», callback, hf, hy, hg, «вычВсе», «вне», bind, Except.bind, pure, Except.pure]
      | some g =>
        have hpos : 0 < n := by simp [rank] at hh; omega
        have hcap : bound (n-1) cap := by
          intro b hb
          have := capture tag cap b hb
          omega
        have hbound := closure (n-1) g cap w hcap (by omega)
        obtain ⟨N,hN⟩ := ih hpos g (tag_mem P tag g hg) _ (fun b hb => Nat.lt_of_le_of_lt (hbound b hb) (by omega))
        refine ⟨N+2,fun m hm ρ hf hy => ?_⟩
        obtain ⟨k,rfl⟩ : ∃ k, m = k+2 := ⟨m-2,by omega⟩
        simp only [callback,step,«шаг»,hf,hy,hg,«вычВсе»,bind,Except.bind,pure,Except.pure]
        split
        · exact hN _ (by omega)
        · exact «беда-жива» _
    | _ =>
      refine ⟨2,fun m hm ρ hf hy => ?_⟩
      obtain ⟨k,rfl⟩ : ∃ k, m = k+2 := ⟨m-2,by omega⟩
      simp [step, «шаг», callback, hf, hy, «вычВсе», «беда», bind, Except.bind, pure, Except.pure]
def done (P : «Программа») (ρ : «Среда») (b : «Выр») : Prop :=
  ∃ N, ∀ m, N ≤ m → «выч» P m ρ b ≠ .error .«топливо»

def firstOrder (b : «Выр») : Bool := «годно» (fun _ => false) b

theorem plain_done (P : «Программа») (b : «Выр») (h : firstOrder b = true) : «Доживает» P b :=
  «годно-доживает» P _ (fun _ _ h _ => by cases h) b h

def validPosts (g : «Функция») := g.«постусловия».all (fun q => firstOrder q.«выражение»)

theorem posts_done (P : «Программа») (g : «Функция») (ρ : «Среда»)
    (h : validPosts g = true) (hb : done P ρ g.«тело») : ends P g ρ := by
  obtain ⟨Nb,b⟩ := hb
  obtain ⟨Np,p⟩ := «доживают-по» P (fun q : «Постусловие» => q.«выражение») g.«постусловия»
    (fun q hq => plain_done P _ ((List.all_eq_true.mp h) q hq))
  refine ⟨max Nb Np,fun m hm => ?_⟩
  unfold «вызватьТело»
  exact «связать-живо» (b m (by omega)) (fun v => «пост-жив» ρ v _ (p m (by omega)))

theorem each (P : «Программа») (n : Nat) (ih : smaller P n)
    (ρ : «Среда») (hn : bound n ρ) (f y a : String) (hy : y ≠ f) (ha : a ≠ f) (hay : a ≠ y)
    (xs : List «Зн») (hxs : ∀ w ∈ xs, rank w < n) :
    ∃ N, ∀ m, N ≤ m →
      «образы» («выч» P m) ρ y (callback f y) xs ≠ .error .«топливо» ∧
      «отбор» («выч» P m) ρ y (callback f y) xs ≠ .error .«топливо» ∧
      ∀ acc, «свернуть» («выч» P m) ρ a y (countIf f a y) acc xs ≠ .error .«топливо» := by
  induction xs with
  | nil => exact ⟨0,fun _ _ => by simp [«образы»,«отбор»,«свернуть»]⟩
  | cons w ws tail =>
    obtain ⟨Nt,ht⟩ := tail (fun v hv => hxs v (List.mem_cons_of_mem _ hv))
    obtain ⟨Nc,hc⟩ := callback_ends P n ih f y («найти» f ρ) w (lookup n ρ hn f) (Or.inl (hxs w (by simp)))
    obtain ⟨Ni,hi⟩ := plain_done P (increment a) rfl
    refine ⟨Nt+Nc+Ni+2,fun m hm => ?_⟩
    obtain ⟨k,rfl⟩ : ∃ k, m = k+2 := ⟨m-2,by omega⟩
    obtain ⟨hmap,hfilter,hfold⟩ := ht (k+2) (by omega)
    have hcb := hc (k+2) (by omega) ((y,w)::ρ) (by simp [«найти»,hy]) (by simp [«найти»])
    refine ⟨?_,?_,?_⟩
    · rw [«образы»]
      exact «связать-живо» hcb (fun _ => «связать-живо» hmap (fun _ => by simp [pure,Except.pure]))
    · rw [«отбор»]
      refine «связать-живо» hcb (fun c => «связать-живо» hfilter (fun _ => ?_))
      split
      · simp [pure,Except.pure]
      · simp [pure,Except.pure]
      · exact «беда-жива» _
    · intro acc
      rw [«свернуть»]
      refine «связать-живо» ?_ hfold
      rw [countIf, step, «шаг»]
      refine «связать-живо» (hc (k+1) (by omega) ((a,acc)::(y,w)::ρ)
          (by simp [«найти»,hy,ha]) (by simp [«найти»,hay])) (fun _ => ?_)
      split
      · exact hi _ (by omega) _
      · simp [step, «шаг», «найти»]
      · exact «беда-жива» _

theorem scan (P : «Программа») (n : Nat) (ih : smaller P n)
    (ρ : «Среда») (hn : bound n ρ) (f x y a : String) (hy : y ≠ f) (ha : a ≠ f) (hay : a ≠ y) :
    done P ρ (.«отобразить» (.«имя» x) y (callback f y)) ∧
    done P ρ (.«отфильтровать» (.«имя» x) y (callback f y)) ∧
    done P ρ (counting f x a y) := by
  cases hx : «найти» x ρ with
  | none =>
    refine ⟨⟨2,?_⟩,⟨2,?_⟩,⟨2,?_⟩⟩ <;> intro m hm <;>
      obtain ⟨k,rfl⟩ : ∃ k, m = k+2 := ⟨m-2,by omega⟩ <;>
      simp [step, «шаг», counting, hx, «беда», bind, Except.bind]
  | some v =>
    cases v with
    | «список» xs =>
      have hl := lookup n ρ hn x _ hx
      obtain ⟨N,hN⟩ := each P n ih ρ hn f y a hy ha hay xs
        (fun w hw => Nat.lt_of_lt_of_le (subitem xs w hw) hl)
      refine ⟨⟨N+2,?_⟩,⟨N+2,?_⟩,⟨N+2,?_⟩⟩ <;> intro m hm <;>
        obtain ⟨k,rfl⟩ : ∃ k, m = k+2 := ⟨m-2,by omega⟩ <;>
        obtain ⟨hmap,hfilter,hfold⟩ := hN (k+1) (by omega)
      · rw [step,«шаг»]
        have hv : «выч» P (k+1) ρ (.«имя» x) = .ok (.«список» xs) := by simp [step, «шаг», hx]
        rw [hv]
        simp only [bind, Except.bind]
        exact «связать-живо» hmap (fun _ => by simp [pure,Except.pure])
      · rw [step,«шаг»]
        have hv : «выч» P (k+1) ρ (.«имя» x) = .ok (.«список» xs) := by simp [step, «шаг», hx]
        rw [hv]
        simp only [bind, Except.bind]
        exact «связать-живо» hfilter (fun _ => by simp [pure,Except.pure])
      · rw [counting,step,«шаг»]
        have hv : «выч» P (k+1) ρ (.«имя» x) = .ok (.«список» xs) := by simp [step, «шаг», hx]
        rw [hv]
        exact hfold _
    | _ =>
      refine ⟨⟨2,?_⟩,⟨2,?_⟩,⟨2,?_⟩⟩ <;> intro m hm <;>
        obtain ⟨k,rfl⟩ : ∃ k, m = k+2 := ⟨m-2,by omega⟩ <;>
        simp [step, «шаг», counting, hx, num, «беда», bind, Except.bind]

structure Search (P : «Программа») (g : «Функция») where
  x : String
  p : String
  h : String
  t : String
  d : String
  hg : «функцияПрограммы» P g.«имя» = some g
  hp : g.«параметры» = [p,x]
  hb : g.«тело» = findPos g.«имя» x p h t d (callback p h)
  hx : p ≠ x
  hh : h ≠ p
  ht : t ≠ p
  hh' : h ≠ t
  hq : validPosts g = true

variable {P : «Программа»} {g : «Функция»}

def Search.branch (s : Search P g) : «Выр» := .«если» (callback s.p s.h) (num 1)
  (.«пусть» s.d (.«вызов» g.«имя» [.«имя» s.p,.«имя» s.t]) (bump s.d))

theorem search_step (s : Search P g) (n : Nat) (ih : smaller P n)
    (ρ : «Среда») (hn : bound n ρ) (y ys : «Зн») (hy : rank y < n ∨ rank y = 0)
    (tail : ∀ u, «найти» s.p ρ = some u → ends P g [(s.p,u),(s.x,ys)]) :
    done P ((s.h,y)::(s.t,ys)::ρ) s.branch := by
  let env := (s.h,y)::(s.t,ys)::ρ
  cases hu : «найти» s.p ρ with
  | none =>
    refine ⟨3,fun m hm => ?_⟩
    obtain ⟨k,rfl⟩ : ∃ k, m = k+3 := ⟨m-3,by omega⟩
    simp [Search.branch,step,«шаг»,callback,«найти»,s.hh,s.ht,hu,«беда»,bind,Except.bind]
  | some u =>
    obtain ⟨Nc,hc⟩ := callback_ends P n ih s.p s.h («найти» s.p ρ) y (lookup n ρ hn s.p) hy
    obtain ⟨Nt,ht⟩ := tail u hu
    obtain ⟨Nb,hb⟩ := plain_done P (bump s.d) rfl
    refine ⟨Nb+Nt+Nc+4,fun m hm => ?_⟩
    obtain ⟨k,rfl⟩ : ∃ k, m = k+4 := ⟨m-4,by omega⟩
    have hr : «выч» P (k+2) env (.«вызов» g.«имя» [.«имя» s.p,.«имя» s.t]) =
        «вызватьТело» («выч» P (k+1)) g [(s.p,u),(s.x,ys)] := by
      simp [step, «шаг», env, «найти», s.hh, s.ht, s.hh', hu, «вычВсе», «привязать», s.hg,
        s.hp, bind, Except.bind, pure, Except.pure]
    rw [Search.branch,step,«шаг»]
    refine «связать-живо» (hc (k+3) (by omega) env (by simp [env, «найти»,s.hh,s.ht])
        (by simp [env, «найти»])) (fun b => ?_)
    split
    · simp [num, step, «шаг»]
    · rw [step,«шаг»,hr]
      exact «связать-живо» (ht _ (by omega)) (fun v => hb _ (by omega) _)
    · exact «беда-жива» _

theorem search_body (s : Search P g) (ρ : «Среда») (z y ys : «Зн»)
    (hz : «найти» s.x ρ = some z)
    (hm : «подходит» .«пусто» z = .ok none)
    (hh : «подходит» (.«звено» (some s.h) (some s.t)) z = .ok (some [(s.h,y),(s.t,ys)]))
    (hs : done P ((s.h,y)::(s.t,ys)::ρ) s.branch) : ends P g ρ := by
  refine posts_done P g ρ s.hq ?_
  obtain ⟨N,hN⟩ := hs
  refine ⟨N+2,fun m hm' => ?_⟩
  obtain ⟨k,rfl⟩ : ∃ k, m = k+2 := ⟨m-2,by omega⟩
  rw [s.hb,findPos,step,«шаг»]
  have hx : «выч» P (k+1) ρ (.«имя» s.x) = .ok z := by simp [step,«шаг»,hz]
  rw [hx]
  simp only [bind,Except.bind,«разобрать»,hm,hh]
  exact hN _ (by omega)

theorem tailBound (s : Search P g) (n : Nat) (ρ : «Среда») (hn : bound n ρ)
    (u : «Зн») (hu : «найти» s.p ρ = some u) (ys : «Зн») (hy : rank ys ≤ n) :
    bound n [(s.p,u),(s.x,ys)] := by
  intro b hb
  simp at hb
  rcases hb with rfl | rfl
  · exact lookup n ρ hn s.p _ hu
  · exact hy

theorem search_list (s : Search P g) (n : Nat) (ih : smaller P n) (xs : List «Зн»)
    (ρ : «Среда») (hn : bound n ρ) (hx : «найти» s.x ρ = some (.«список» xs)) :
    ends P g ρ := by
  induction xs generalizing ρ with
  | nil =>
    refine posts_done P g ρ s.hq ⟨2,fun m hm => ?_⟩
    obtain ⟨k,rfl⟩ : ∃ k, m = k+2 := ⟨m-2,by omega⟩
    simp [s.hb,findPos,step,«шаг»,hx,«разобрать»,«подходит»,num,bind,Except.bind]
  | cons y ys tail =>
    have hl := lookup n ρ hn s.x _ hx
    refine search_body s ρ _ y (.«список» ys) hx rfl rfl ?_
    refine search_step s n ih ρ hn y _ (.inl (Nat.lt_of_lt_of_le (subitem _ _ (by simp)) hl)) ?_
    intro u hu
    have ht : rank (.«список» ys) ≤ n := by simp [rank] at hl ⊢; omega
    exact tail _ (tailBound s n ρ hn u hu _ ht) (by simp [«найти»,s.hx])

theorem search_text (s : Search P g) (n : Nat) (ih : smaller P n) (xs : List Char)
    (ρ : «Среда») (hn : bound n ρ) (hx : «найти» s.x ρ = some (.«строка» (String.ofList xs))) :
    ends P g ρ := by
  induction xs generalizing ρ with
  | nil =>
    refine posts_done P g ρ s.hq ⟨2,fun m hm => ?_⟩
    obtain ⟨k,rfl⟩ : ∃ k, m = k+2 := ⟨m-2,by omega⟩
    simp [s.hb,findPos,step,«шаг»,hx,«разобрать»,«подходит»,num,bind,Except.bind]
  | cons y ys tail =>
    refine search_body s ρ _ (.«строка» (String.singleton y)) (.«строка» (String.ofList ys)) hx ?_ ?_ ?_
    · simp [«подходит»]
    · simp [«подходит»]
    refine search_step s n ih ρ hn _ _ (.inr rfl) ?_
    intro u hu
    exact tail _ (tailBound s n ρ hn u hu (.«строка» (String.ofList ys)) (Nat.zero_le _)) (by simp [«найти»,s.hx])

theorem search_end (s : Search P g) (n : Nat) (ih : smaller P n) (ρ : «Среда») (hn : bound n ρ) : ends P g ρ := by
  cases hx : «найти» s.x ρ with
  | none =>
    refine posts_done P g ρ s.hq ⟨2,fun m hm => ?_⟩
    obtain ⟨k,rfl⟩ : ∃ k, m = k+2 := ⟨m-2,by omega⟩
    simp [s.hb,findPos,step,«шаг»,hx,«беда»,bind,Except.bind]
  | some v =>
    cases v with
    | «список» xs => exact search_list s n ih xs ρ hn hx
    | «строка» t => exact search_text s n ih t.toList ρ hn (by simpa)
    | _ =>
      refine posts_done P g ρ s.hq ⟨2,fun m hm => ?_⟩
      obtain ⟨k,rfl⟩ : ∃ k, m = k+2 := ⟨m-2,by omega⟩
      simp [s.hb,findPos,step,«шаг»,hx,«разобрать»,«подходит»,«беда»,bind,Except.bind]

def searchShape (g : «Функция») (z : Position) : Bool :=
  decide (g.«параметры» = [z.p,z.x] ∧ z.p ≠ z.x ∧ z.h ≠ z.p ∧ z.t ≠ z.p ∧ z.h ≠ z.t) &&
    matchesExpr z.c (callback z.p z.h)

def search? (g : «Функция») : Bool :=
  match readPosition g.«имя» g.«тело» with
  | some z => searchShape g z
  | none => false

theorem search_spec (hg : «функцияПрограммы» P g.«имя» = some g)
    (hq : validPosts g) (h : search? g) : Nonempty (Search P g) := by
  unfold search? at h
  split at h
  · rename_i z hz
    simp only [searchShape, Bool.and_eq_true, decide_eq_true_eq] at h
    obtain ⟨⟨hp,hx,hh,ht,hh'⟩,hc⟩ := h
    have hb := readPosition_ok _ _ _ hz
    rw [same hc] at hb
    exact ⟨⟨z.x,z.p,z.h,z.t,z.d,hg,hp,hb,hx,hh,ht,hh',hq⟩⟩
  · cases h

def scan? : «Выр» → Bool
  | .«отобразить» (.«имя» _) y (.«применить» (.«имя» f) [.«имя» z])
  | .«отфильтровать» (.«имя» _) y (.«применить» (.«имя» f) [.«имя» z]) => decide (y = z ∧ y ≠ f)
  | .«свёртка» (.«имя» _) start a y (.«если» (.«применить» (.«имя» f) [.«имя» z]) t (.«имя» b)) =>
    decide (y = z ∧ y ≠ f ∧ a ≠ f ∧ a ≠ y ∧ a = b) && matchesExpr start (num 0) && matchesExpr t (increment a)
  | _ => false

theorem scan_end (n : Nat) (ih : smaller P n) (ρ : «Среда») (hn : bound n ρ)
    (b : «Выр») (h : scan? b = true) : done P ρ b := by
  unfold scan? at h
  split at h
  · rename_i x y f z
    obtain ⟨rfl,hy⟩ := of_decide_eq_true h
    have ha : f ++ y ++ "!" ≠ f := by
      intro e; have he := congrArg String.length e
      simp only [String.length_append, show "!".length = 1 from rfl] at he; omega
    have hay : f ++ y ++ "!" ≠ y := by
      intro e; have he := congrArg String.length e
      simp only [String.length_append, show "!".length = 1 from rfl] at he; omega
    exact (scan P n ih ρ hn f x y _ hy ha hay).1
  · rename_i x y f z
    obtain ⟨rfl,hy⟩ := of_decide_eq_true h
    have ha : f ++ y ++ "!" ≠ f := by
      intro e; have he := congrArg String.length e
      simp only [String.length_append, show "!".length = 1 from rfl] at he; omega
    have hay : f ++ y ++ "!" ≠ y := by
      intro e; have he := congrArg String.length e
      simp only [String.length_append, show "!".length = 1 from rfl] at he; omega
    exact (scan P n ih ρ hn f x y _ hy ha hay).2.1
  · simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    obtain ⟨⟨⟨rfl,hy,ha,hay,rfl⟩,hs⟩,ht⟩ := h
    rw [same hs,same ht]
    exact (scan P n ih ρ hn _ _ _ _ hy ha hay).2.2
  · cases h

def admissible (g : «Функция») : Bool :=
  validPosts g && (firstOrder g.«тело» || scan? g.«тело» || search? g)

/-- Dynamic calls are allowed only after checking every potential target.
    Repeated names are excluded so recursive calls refer to the current body. -/
def closed (P : «Программа») : Bool := decide ((P.map (·.«имя»)).Nodup) && P.all admissible

theorem unique (P : «Программа») (g : «Функция») (hg : g ∈ P)
    (h : (P.map (·.«имя»)).Nodup) : «функцияПрограммы» P g.«имя» = some g := by
  induction P with
  | nil => cases hg
  | cons a t ih =>
    simp only [List.map_cons,List.nodup_cons] at h
    rcases List.mem_cons.mp hg with rfl | hg
    · simp [«функцияПрограммы»]
    · have hne : a.«имя» ≠ g.«имя» := by
        intro he
        exact h.1 (List.mem_map.mpr ⟨g,hg,he.symm⟩)
      simpa [«функцияПрограммы»,hne] using ih hg h.2

theorem bounded_end (P : «Программа») (hc : closed P = true) (n : Nat) :
    ∀ g ∈ P, ∀ ρ, bound n ρ → ends P g ρ := by
  induction n using Nat.strongRecOn with
  | ind n ih =>
    have smaller' : smaller P n := by
      intro hn g hg ρ hb
      exact ih (n-1) (by omega) g hg ρ (fun b h => by have := hb b h; omega)
    intro g hg ρ hn
    simp only [closed,Bool.and_eq_true,decide_eq_true_eq,List.all_eq_true] at hc
    have hh := hc.2 g hg
    simp only [admissible,Bool.and_eq_true,Bool.or_eq_true] at hh
    rcases hh with ⟨hq,(h|h)|h⟩
    · obtain ⟨N,hN⟩ := plain_done P _ h
      exact posts_done P g ρ hq ⟨N,fun m hm => hN m hm ρ⟩
    · exact posts_done P g ρ hq (scan_end n smaller' ρ hn _ h)
    · obtain ⟨s⟩ := search_spec (unique P g hg hc.1) hq h
      exact search_end s n smaller' ρ hn

theorem someBound (ρ : «Среда») : ∃ n, bound n ρ := by
  induction ρ with
  | nil => exact ⟨0,fun _ h => by cases h⟩
  | cons y ys ih =>
    obtain ⟨n,hn⟩ := ih
    refine ⟨max (rank y.2) n,fun b hb => ?_⟩
    rcases List.mem_cons.mp hb with rfl | hb
    · exact Nat.le_max_left _ _
    · exact Nat.le_trans (hn b hb) (Nat.le_max_right _ _)

def accepts (P : «Программа») (f : String) (named : List String) : Bool :=
  match «функцияПрограммы» P f with
  | none => false
  | some g =>
    scan? g.«тело» && («зовыТела» g).isEmpty && named.isEmpty && closed P

/-- No premise on the input environment or on a callback. For each environment
    the invocation including its postconditions stabilises at a non-fuel result. -/
theorem checked (P : «Программа») (f : String) (named : List String)
    (h : accepts P f named = true) :
    ∃ g, «функцияПрограммы» P f = some g ∧
      (∀ c, c ∈ named ↔ c ∈ «зовыТела» g) ∧ f ∉ «зовыТела» g ∧
      ∀ ρ, ∃ N r, r ≠ .error .«топливо» ∧ ∀ m, N ≤ m → «вызватьТело» («выч» P m) g ρ = r := by
  unfold accepts at h
  split at h
  · cases h
  · rename_i g hg
    simp only [Bool.and_eq_true,List.isEmpty_iff] at h
    obtain ⟨⟨⟨_,hb⟩,hn⟩,hc⟩ := h
    refine ⟨g,hg,by simp [hb,hn],by simp [hb],?_⟩
    intro ρ
    obtain ⟨n,hbound⟩ := someBound ρ
    obtain ⟨N,hN⟩ := bounded_end P hc n g (List.mem_of_find?_eq_some hg) ρ hbound
    refine ⟨N,_,hN N (Nat.le_refl N),fun m hm => ?_⟩
    obtain ⟨k,rfl⟩ := Nat.exists_eq_add_of_le hm
    rcases «тело-раньше» («топливо-запас» P N k) g ρ with h | h
    · exact absurd h (hN N (Nat.le_refl N))
    · exact h.symm

private def mapBody := «Выр».«отобразить» (.«имя» "xs") "y" (callback "f" "y")
private def mapFn : «Функция» := ⟨"map",["f","xs"],mapBody,[]⟩
private def loopFn : «Функция» := ⟨"loop",[],.«вызов» "loop" [],[]⟩

#guard accepts [mapFn] "map" []
#guard !accepts [mapFn] "map" ["other"]
#guard !accepts [mapFn,mapFn] "map" []
#guard !accepts [mapFn,loopFn] "map" []
#guard !scan? (.«отобразить» (.«имя» "xs") "y" (callback "y" "y"))
#guard !scan? (.«отфильтровать» (.«имя» "xs") "y" (callback "f" "xs"))
#guard !scan? (counting "a" "xs" "a" "y")
#guard !search? ⟨"p",["f","x"],findPos "p" "x" "f" "h" "t" "d" (callback "f" "x"),[]⟩
end «Эталон».Traversal
