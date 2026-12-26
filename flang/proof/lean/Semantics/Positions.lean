import Semantics.Folds

namespace «Эталон».«Образ»
open «Д64»

private theorem step (P : «Программа») (m : Nat) (ρ : «Среда») (e : «Выр») :
    «выч» P (m+1) ρ e = «шаг» P («выч» P m) ρ e := rfl

def bump (d : String) : «Выр» := .«если» (.«двучлен» "eq" (.«имя» d) (num 0)) (num 0) (increment d)

def findPos (name x p h t d : String) (c : «Выр») : «Выр» :=
  .«разбор» (.«имя» x)
    [(.«пусто»,num 0),
     (.«звено» (some h) (some t), .«если» c (num 1)
      (.«пусть» d (.«вызов» name [.«имя» p,.«имя» t]) (bump d)))]

private theorem bump_bound (P : «Программа») (ρ : «Среда») (d : String) (k n : Nat)
    (hn : n+1 ≤ 2^53) (v : «Зн»)
    (hv : «выч» P (k+3) ((d,.«число» («изЦелого» n))::ρ) (bump d) = .ok v) :
    ∃ i : Nat, i ≤ n+1 ∧ v = .«число» («изЦелого» i) := by
  let env : «Среда» := (d,.«число» («изЦелого» n))::ρ
  have ha : «выч» P (k+2) env (increment d) = .ok (.«число» («изЦелого» (n+1 : Nat))) := by
    simp only [step, increment, num, «шаг», env, «найти», ↓reduceIte, bind, Except.bind]
    exact «сложение-чисел» n 1 hn
  rw [bump,step,«шаг»] at hv
  cases hc : «выч» P (k+2) env (.«двучлен» "eq" (.«имя» d) (num 0)) with
  | error err => rw [hc] at hv; cases hv
  | ok b =>
    rw [hc] at hv
    cases b with
    | «признак» t =>
      cases t
      · simp only [bind, Except.bind] at hv
        rw [ha] at hv
        cases hv
        exact ⟨_,Nat.le_refl _,rfl⟩
      · cases hv
        exact ⟨0,Nat.zero_le _,rfl⟩
    | _ => cases hv

/-- Induction uses the body that returned the recursive value. Its own
    postconditions are not assumptions of the induction step. -/
theorem find_bound (P : «Программа») (g : «Функция») (name x p h t d : String) (c : «Выр»)
    (hg : «функцияПрограммы» P name = some g) (hp : g.«параметры» = [p,x])
    (hb : g.«тело» = findPos name x p h t d c) (hpx : p ≠ x) (hph : h ≠ p) (hpt : t ≠ p) (hht : h ≠ t)
    (u : «Зн») (xs : List «Зн») (hx : xs.length ≤ 2^53) (m : Nat) (v : «Зн»)
    (hv : «выч» P m [(p,u),(x,.«список» xs)] g.«тело» = .ok v) :
    ∃ i : Nat, i ≤ xs.length ∧ v = .«число» («изЦелого» i) := by
  induction xs generalizing m v with
  | nil =>
    have hv' := «топливо-моно» P (show m ≤ m+2 by omega) _ _ hv (by simp)
    simp [hb, findPos, step, «шаг», «найти», hpx, «разобрать», «подходит», «вставить»,
      num, bind, Except.bind] at hv'
    exact ⟨0,Nat.zero_le _,hv'.symm⟩
  | cons y ys ih =>
    rw [List.length_cons] at hx ⊢
    let env : «Среда» := [(h,y),(t,.«список» ys),(p,u),(x,.«список» (y::ys))]
    have hv' := «топливо-моно» P (show m ≤ m+6 by omega) _ _ hv (by simp)
    have hstep : «выч» P (m+5) env (.«если» c (num 1)
        (.«пусть» d (.«вызов» name [.«имя» p,.«имя» t]) (bump d))) = .ok v := by
      rw [hb,findPos,step,«шаг»] at hv'
      have hl : «выч» P (m+5) [(p,u),(x,.«список» (y::ys))] (.«имя» x) =
          .ok (.«список» (y::ys)) := by simp [step, «шаг», «найти», hpx]
      rw [hl] at hv'
      exact hv'
    rw [step,«шаг»] at hstep
    cases hc : «выч» P (m+4) env c with
    | error err => rw [hc] at hstep; cases hstep
    | ok b =>
      rw [hc] at hstep
      cases b with
      | «признак» b =>
        cases b
        · have call : «выч» P (m+3) env (.«вызов» name [.«имя» p,.«имя» t]) =
              «вызватьТело» («выч» P (m+2)) g [(p,u),(x,.«список» ys)] := by
            simp [step, «шаг», env, «найти», hph, hpt, hht, «вычВсе», «привязать», hg, hp,
              bind, Except.bind, pure, Except.pure]
          simp only [bind, Except.bind] at hstep
          rw [step,«шаг»,call,«вызватьТело»] at hstep
          cases hr : «выч» P (m+2) [(p,u),(x,.«список» ys)] g.«тело» with
          | error err => rw [hr] at hstep; cases hstep
          | ok w =>
            rw [hr] at hstep
            simp only [bind, Except.bind] at hstep
            cases hq : «проверитьПост» («выч» P (m+2)) [(p,u),(x,.«список» ys)] w g.«постусловия» with
            | error err => rw [hq] at hstep; cases hstep
            | ok z =>
              rw [hq] at hstep
              have hz := «пост-сохраняет» _ _ _ _ _ hq
              subst z
              obtain ⟨j,hj,hjw⟩ := ih (by omega) _ w hr
              subst w
              obtain ⟨i,hi,hiv⟩ := bump_bound P env d m j (by omega) v hstep
              exact ⟨i,by omega,hiv⟩
        · cases hstep
          exact ⟨1,by omega,rfl⟩
      | _ => cases hstep
theorem find_ok (P : «Программа») (g : «Функция») (name x p h t d r : String) (c : «Выр»)
    (hg : «функцияПрограммы» P name = some g) (hp : g.«параметры» = [p,x])
    (hb : g.«тело» = findPos name x p h t d c) (hpx : p ≠ x) (hph : h ≠ p) (hpt : t ≠ p)
    (hht : h ≠ t) (hr : r ≠ x) (u : «Зн») (xs : List «Зн») (hx : xs.length ≤ 2^53) :
    valid P [(p,u),(x,.«список» xs)] r g.«тело» (atLeastZero (.«имя» r)) ∧
    valid P [(p,u),(x,.«список» xs)] r g.«тело» (upper r x) := by
  constructor <;> intro k v hv <;>
    obtain ⟨i,hi,he⟩ := find_bound P g name x p h t d c hg hp hb hpx hph hpt hht u xs hx _ v hv <;>
    subst v
  · have hn := «целые-моно» (Nat.zero_le i)
    simp [step, «шаг», «найти», atLeastZero, num, bind, Except.bind,
      «двучлен», «дробь?», «точно?», «разряды?», «порядок64»]
    exact hn
  · have hn := «целые-моно» hi
    have hs : «форма» "длина" [.«список» xs] = .ok (.«число» («изЦелого» xs.length)) := rfl
    simp [step, «шаг», «найти», upper, size, bind, Except.bind, pure, Except.pure, «вычВсе», hs,
      hr, hpx, «двучлен», «дробь?», «точно?», «разряды?», «порядок64», hn]

structure Position where
  x : String
  p : String
  h : String
  t : String
  d : String
  c : «Выр»

def readPosition (name : String) : «Выр» → Option Position
  | .«разбор» (.«имя» x)
      [(.«пусто»,zero),(.«звено» (some h) (some t), .«если» c one
        (.«пусть» d (.«вызов» f [.«имя» p,.«имя» y]) b))] =>
    if decide (name = f ∧ t = y) && matchesExpr zero (num 0) && matchesExpr one (num 1) &&
        matchesExpr b (bump d) then some ⟨x,p,h,t,d,c⟩ else none
  | _ => none

theorem readPosition_ok (name : String) (b : «Выр») (z : Position) (h : readPosition name b = some z) :
    b = findPos name z.x z.p z.h z.t z.d z.c := by
  unfold readPosition at h
  split at h
  · split at h
    · rename_i ok
      cases h
      simp only [Bool.and_eq_true, decide_eq_true_eq] at ok
      obtain ⟨⟨⟨⟨rfl,rfl⟩,hz⟩,ho⟩,hb⟩ := ok
      rw [same hz, same ho, same hb]
      rfl
    · cases h
  · cases h

def posAccepts (pars : List String) (z : Position) (r : String) (q : «Выр») : Bool :=
  decide (pars = [z.p,z.x] ∧ z.p ≠ z.x ∧ z.h ≠ z.p ∧ z.t ≠ z.p ∧ z.h ≠ z.t ∧ r ≠ z.x) &&
    (matchesExpr q (atLeastZero (.«имя» r)) || matchesExpr q (upper r z.x))

def posApplies (P : «Программа») (types : List String) (name : String) (i : Nat) : Bool :=
  match «функцияПрограммы» P name with
  | none => false
  | some g =>
    match g.«постусловия»[i]?, readPosition name g.«тело» with
    | some q, some z => decide (types = ["fn","list-number"]) &&
        posAccepts g.«параметры» z q.«связка» q.«выражение»
    | _, _ => false

theorem posChecked (P : «Программа») (types : List String) (name : String) (i : Nat)
    (h : posApplies P types name i = true) :
    ∃ g q z, «функцияПрограммы» P name = some g ∧ g.«постусловия»[i]? = some q ∧
       readPosition name g.«тело» = some z ∧ types = ["fn","list-number"] ∧ g.«параметры» = [z.p,z.x] ∧
       ∀ u xs, List.length xs ≤ 2^53 → valid P [(z.p,u),(z.x,.«список» xs)] q.«связка» g.«тело» q.«выражение» := by
  unfold posApplies at h
  split at h
  · cases h
  · rename_i g hg
    split at h
    · rename_i q z hq hz
      simp only [posAccepts, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq] at h
      obtain ⟨ht,⟨hp,hpx,hph,hpt,hht,hr⟩,goal⟩ := h
      refine ⟨g,q,z,hg,hq,hz,ht,hp,?_⟩
      intro u xs hx
      have hh := find_ok P g name z.x z.p z.h z.t z.d q.«связка» z.c hg hp
        (readPosition_ok name _ z hz) hpx hph hpt hht hr u xs hx
      rcases goal with goal | goal <;> rw [same goal]
      · exact hh.1
      · exact hh.2
    · cases h

private def positionTest := findPos "find" "xs" "p" "h" "t" "d" (flag true)
#guard (readPosition "find" positionTest).isSome
#guard (readPosition "wrong" positionTest).isNone
#guard (readPosition "find" (num 1)).isNone
#guard posAccepts ["p","xs"] ⟨"xs","p","h","t","d",flag true⟩ "r" (upper "r" "xs")
#guard !posAccepts ["p","xs"] ⟨"xs","p","h","h","d",flag true⟩ "r" (upper "r" "xs")
#guard !posAccepts ["p","xs"] ⟨"xs","p","h","p","d",flag true⟩ "r" (upper "r" "xs")
#guard !posAccepts ["p","xs"] ⟨"xs","p","h","t","d",flag true⟩ "r" (upper "r" "other")
end «Эталон».«Образ»
