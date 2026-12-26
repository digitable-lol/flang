import Semantics.Conditions

namespace «Эталон».«Образ»
open «Д64»

private theorem step (P : «Программа») (m : Nat) (ρ : «Среда») (e : «Выр») :
    «выч» P (m+1) ρ e = «шаг» P («выч» P m) ρ e := rfl

def increment (a : String) : «Выр» := .«двучлен» "add" (.«имя» a) (num 1)
def push (a x : String) : «Выр» := .«форма» "добавить" [.«имя» x,.«имя» a]
def countIf (f a x : String) : «Выр» :=
  .«если» (.«применить» (.«имя» f) [.«имя» x]) (increment a) (.«имя» a)

/-- This is the exact integer range of binary64. Each increment still fits. -/
theorem count_exact (P : «Программа») (k : Nat) (ρ : «Среда») (a x : String) (xs : List «Зн»)
    (n : Nat) (h : n + xs.length ≤ 2^53) :
    «свернуть» («выч» P (k+2)) ρ a x (increment a) (.«число» («изЦелого» n)) xs =
      .ok (.«число» («изЦелого» (n + xs.length : Nat))) := by
  induction xs generalizing n with
  | nil => simp [«свернуть»]
  | cons y ys ih =>
    rw [List.length_cons] at h
    have hh := «сложение-чисел» n 1 (by omega)
    rw [«свернуть»]
    have hv : «выч» P (k+2) ((a,.«число» («изЦелого» n))::(x,y)::ρ) (increment a) =
        .ok (.«число» («изЦелого» (n+1 : Nat))) := by
      simp only [step, increment, num, «шаг», «найти», ↓reduceIte, bind, Except.bind]
      exact hh
    rw [hv]
    have ht := ih (n+1) (by omega)
    rw [show n+(y::ys).length = n+1+ys.length by simp; omega]
    exact ht

theorem rebuild (P : «Программа») (k : Nat) (ρ : «Среда») (a x : String) (hax : a ≠ x)
    (xs acc : List «Зн») :
    «свернуть» («выч» P (k+2)) ρ a x (push a x) (.«список» acc) xs = .ok (.«список» (acc ++ xs)) := by
  induction xs generalizing acc with
  | nil => simp [«свернуть»]
  | cons y ys ih =>
    have hv : «выч» P (k+2) ((a,.«список» acc)::(x,y)::ρ) (push a x) = .ok (.«список» (acc ++ [y])) := by
      simp [step, push, «шаг», «вычВсе», «найти», hax, «форма», bind, Except.bind, pure, Except.pure]
    rw [«свернуть»,hv]
    have ht := ih (acc ++ [y])
    rw [List.append_assoc] at ht
    exact ht

/-- The callback can be arbitrary. A successful step either preserves the
    counter or increments it. This lemma makes no termination claim. -/
theorem bounded (P : «Программа») (k : Nat) (ρ : «Среда») (a x : String) (c : «Выр»)
    (xs : List «Зн») (n : Nat) (h : n + xs.length ≤ 2^53) (v : «Зн»)
    (hv : «свернуть» («выч» P (k+3)) ρ a x (.«если» c (increment a) (.«имя» a))
      (.«число» («изЦелого» n)) xs = .ok v) :
    ∃ m : Nat, m ≤ n + xs.length ∧ v = .«число» («изЦелого» m) := by
  induction xs generalizing n with
  | nil => cases hv; exact ⟨n,by simp,rfl⟩
  | cons y ys ih =>
    rw [List.length_cons] at h ⊢
    rw [«свернуть», step, «шаг»] at hv
    let env : «Среда» := (a,.«число» («изЦелого» n))::(x,y)::ρ
    cases hc : «выч» P (k+2) env c with
    | error err => rw [hc] at hv; cases hv
    | ok b =>
      rw [hc] at hv
      cases b with
      | «признак» t =>
        cases t
        · have hv' : «выч» P (k+2) env (.«имя» a) = .ok (.«число» («изЦелого» n)) := by
            simp [env, step, «шаг», «найти»]
          unfold env at hv'
          simp only [bind, Except.bind, hv'] at hv
          obtain ⟨m,hm,he⟩ := ih n (by omega) hv
          exact ⟨m,by omega,he⟩
        · have hv' : «выч» P (k+2) env (increment a) = .ok (.«число» («изЦелого» (n+1 : Nat))) := by
            simp only [step, increment, num, «шаг», env, «найти», ↓reduceIte, bind, Except.bind]
            exact «сложение-чисел» n 1 (by omega)
          unfold env at hv'
          simp only [bind, Except.bind, hv'] at hv
          obtain ⟨m,hm,he⟩ := ih (n+1) (by omega) hv
          exact ⟨m,by omega,he⟩
      | _ => cases hv

def measure (x a y : String) : «Выр» := .«свёртка» (.«имя» x) (num 0) a y (increment a)
def lengthGoal (r x : String) : «Выр» := .«двучлен» "eq" (.«имя» r) (size x)
def copying (x a y : String) : «Выр» := .«свёртка» (.«имя» x) (.«список» []) a y (push a y)
def sameSize (r x : String) : «Выр» := .«двучлен» "eq" (size r) (size x)
def counting (f x a y : String) : «Выр» := .«свёртка» (.«имя» x) (num 0) a y (countIf f a y)
def upper (r x : String) : «Выр» := .«двучлен» "lte" (.«имя» r) (size x)

theorem measure_ok (P : «Программа») (x r a y : String) (xs : List «Зн») (hx : r ≠ x)
    (h : xs.length ≤ 2^53) :
    valid P [(x,.«список» xs)] r (measure x a y) (lengthGoal r x) := by
  intro k v hb
  have hc := count_exact P (k+3) [(x,.«список» xs)] a y xs 0 (by omega)
  simp only [Nat.zero_add] at hc
  simp only [step, «шаг», «найти», measure, num, ↓reduceIte, bind, Except.bind] at hb
  rw [hc] at hb
  cases hb
  have hs : «форма» "длина" [.«список» xs] = .ok (.«число» («изЦелого» xs.length)) := rfl
  simp [step, «шаг», «найти», lengthGoal, size, bind, Except.bind, pure, Except.pure,
      «вычВсе», hs, hx, «двучлен», «равны», «равен64»]

theorem copying_ok (P : «Программа») (x r a y : String) (ns : List «Д64») (hx : r ≠ x)
    (hay : a ≠ y) :
    let xs := ns.map «Зн».«число»
    valid P [(x,.«список» xs)] r (copying x a y) (eqName r x) ∧
    valid P [(x,.«список» xs)] r (copying x a y) (sameSize r x) := by
  intro xs
  have self : «равныСписки» xs xs = true := by
    unfold xs
    induction ns with
    | nil => rfl
    | cons n rest ih => simp [«равны», «равныСписки», «равен64», ih]
  have hc (k : Nat) : «выч» P (k+6) [(x,.«список» xs)] (copying x a y) = .ok (.«список» xs) := by
    simp only [step, «шаг», «найти», copying, «вычВсе», ↓reduceIte, bind, Except.bind, pure, Except.pure]
    simpa using rebuild P (k+3) [(x,.«список» xs)] a y hay xs []
  have hs : ∃ n, «форма» "длина" [.«список» xs] = .ok (.«число» n) := ⟨_,rfl⟩
  obtain ⟨n,hs⟩ := hs
  constructor <;> intro k v hb <;> rw [hc] at hb <;> cases hb <;>
    simp [step, «шаг», «найти», eqName, sameSize, size, bind, Except.bind, pure, Except.pure,
      «вычВсе», hs, hx, «двучлен», «равны», self, «равен64»]

theorem counting_ok (P : «Программа») (x r f a y : String) (u : «Зн») (xs : List «Зн»)
    (hx : r ≠ x) (hf : f ≠ x) (h : xs.length ≤ 2^53) :
    valid P [(f,u),(x,.«список» xs)] r (counting f x a y) (upper r x) := by
  intro k v hb
  simp only [step, «шаг», «найти», counting, num, hf, ↓reduceIte, bind, Except.bind] at hb
  obtain ⟨m,hm,he⟩ := bounded P (k+2) [(f,u),(x,.«список» xs)] a y
    (.«применить» (.«имя» f) [.«имя» y]) xs 0 (by omega) v hb
  subst v
  have hn := «целые-моно» (show m ≤ xs.length by omega)
  have hs : «форма» "длина" [.«список» xs] = .ok (.«число» («изЦелого» xs.length)) := rfl
  simp [step, «шаг», «найти», upper, size, bind, Except.bind, pure, Except.pure, «вычВсе», hs,
    hx, hf, «двучлен», «дробь?», «точно?», «разряды?», «порядок64», hn]

inductive FoldContext where
  | single (x : String)
  | callback (f x : String)

def foldContext : List String → List String → Option FoldContext
  | ["list-number"], [x] => some (.single x)
  | ["fn","list-number"], [f,x] => some (.callback f x)
  | _, _ => none

def foldCertified (P : «Программа») (r : String) (b q : «Выр») : FoldContext → Prop
  | .single x => ∀ ns : List «Д64», ns.length ≤ 2^53 →
      valid P [(x,.«список» (ns.map «Зн».«число»))] r b q
  | .callback f x => ∀ u (xs : List «Зн»), xs.length ≤ 2^53 → valid P [(f,u),(x,.«список» xs)] r b q

def foldAccepts (r : String) (b q : «Выр») (t : FoldContext) : Bool :=
  let (a,y) := match b with
    | .«свёртка» _ _ a y _ => (a,y)
    | _ => ("","")
  match t with
  | .single x =>
    decide (r ≠ x ∧ a ≠ y) && (
      (matchesExpr b (measure x a y) && matchesExpr q (lengthGoal r x)) ||
      (matchesExpr b (copying x a y) && (matchesExpr q (eqName r x) || matchesExpr q (sameSize r x))))
  | .callback f x =>
    decide (r ≠ x ∧ f ≠ x ∧ a ≠ y ∧ a ≠ f ∧ y ≠ f) &&
      matchesExpr b (counting f x a y) && matchesExpr q (upper r x)

theorem foldSound (P : «Программа») (r : String) (b q : «Выр») (t : FoldContext)
    (h : foldAccepts r b q t = true) : foldCertified P r b q t := by
  unfold foldAccepts at h
  generalize (match b with
    | .«свёртка» _ _ a y _ => (a,y)
    | _ => ("","")) = names at h
  obtain ⟨a,y⟩ := names
  cases t <;> simp only [Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq] at h
  · intro ns hn
    rcases h with ⟨⟨hx,hay⟩,⟨hb,hq⟩|⟨hb,hq|hq⟩⟩ <;> rw [same hb, same hq]
    · exact measure_ok P _ _ _ _ _ hx (by simpa)
    · exact (copying_ok P _ _ _ _ ns hx hay).1
    · exact (copying_ok P _ _ _ _ ns hx hay).2
  · intro u xs hn
    obtain ⟨⟨⟨hx,hf,_⟩,hb⟩,hq⟩ := h
    rw [same hb, same hq]
    exact counting_ok P _ _ _ _ _ u xs hx hf hn

def foldApplies (P : «Программа») (types : List String) (f : String) (i : Nat) : Bool :=
  match «функцияПрограммы» P f with
  | none => false
  | some g =>
    match g.«постусловия»[i]?, foldContext types g.«параметры» with
    | some q, some t => foldAccepts q.«связка» g.«тело» q.«выражение» t
    | _, _ => false

theorem foldChecked (P : «Программа») (types : List String) (f : String) (i : Nat)
    (h : foldApplies P types f i = true) :
    ∃ g q t, «функцияПрограммы» P f = some g ∧ g.«постусловия»[i]? = some q ∧
       foldContext types g.«параметры» = some t ∧ foldCertified P q.«связка» g.«тело» q.«выражение» t := by
  unfold foldApplies at h
  split at h
  · cases h
  · rename_i g hg
    split at h
    · rename_i q t hq ht
      exact ⟨g,q,t,hg,hq,ht,foldSound P _ _ _ _ h⟩
    · cases h

#guard foldAccepts "r" (measure "x" "a" "i") (lengthGoal "r" "x") (.single "x")
#guard !foldAccepts "r" (measure "x" "a" "i") (lengthGoal "r" "y") (.single "x")
#guard foldAccepts "r" (copying "x" "a" "i") (eqName "r" "x") (.single "x")
#guard !foldAccepts "r" (copying "x" "i" "i") (eqName "r" "x") (.single "x")
#guard !foldAccepts "r" (.«свёртка» (.«имя» "x") (.«список» []) "a" "i" (push "i" "a"))
  (eqName "r" "x") (.single "x")
#guard foldAccepts "r" (copying "x" "a" "i") (sameSize "r" "x") (.single "x")
#guard foldAccepts "r" (counting "f" "x" "a" "i") (upper "r" "x") (.callback "f" "x")
#guard !foldAccepts "r" (counting "f" "x" "a" "i") (lengthGoal "r" "x") (.callback "f" "x")
#guard !foldAccepts "r" (counting "f" "x" "a" "f") (upper "r" "x") (.callback "f" "x")
end «Эталон».«Образ»
