import Semantics.Conditions
import Semantics.Lengths

namespace «Эталон».Recorded
open «Д64» «Образ»

private theorem step (P : «Программа») (m : Nat) (ρ : «Среда») (e : «Выр») :
    «выч» P (m+1) ρ e = «шаг» P («выч» P m) ρ e := rfl

theorem lengthZero (s : String) : («равен64» («изЦелого» s.length) («изЦелого» 0)) = s.isEmpty := by
  by_cases h : s.length = 0
  · simp [«равен64»,String.isEmpty_iff, String.length_eq_zero_iff.mp h]
  · have ne : «изЦелого» s.length ≠ «изЦелого» 0 := by
      intro he
      exact h («изЦелого-ниже» (n := 0) (by decide) he)
    simp [«равен64», ne, mt String.length_eq_zero_iff.mpr h]

def guardText (x : String) (builtin : Bool) : «Выр» :=
  if builtin then .«форма» "пусто" [.«имя» x] else .«двучлен» "eq" (size x) (num 0)

def goal (x a r : String) (builtin : Bool) : «Выр» :=
  .«если» (guardText x builtin) (eqName r a) (flag true)

def splitText (x a : String) (rest : List («Образец» × «Выр»)) : «Выр» :=
  .«разбор» (.«имя» x) ((.«пусто»,.«имя» a) :: rest)

/-- The only constrained branch is the empty string. The rest of the cases
    may compute any value. Both guards mean the same thing for every string. -/
theorem split_ok (P : «Программа») (x a r : String) (s : String) (d : «Д64»)
    (rest : List («Образец» × «Выр»)) (builtin : Bool)
    (hxa : x ≠ a) (hrx : r ≠ x) (hra : r ≠ a) :
    valid P [(x,.«строка» s),(a,.«число» d)] r (splitText x a rest) (goal x a r builtin) := by
  intro k v hb
  have guard : «выч» P (k+5) [(r,v),(x,.«строка» s),(a,.«число» d)] (guardText x builtin) =
      .ok (.«признак» s.isEmpty) := by
    cases builtin <;> simp [guardText, size, num, step, «шаг», «найти», hrx, bind, Except.bind,
        pure, Except.pure, «вычВсе», «форма», «двучлен», «равны», lengthZero]
  rw [goal,step,«шаг»,guard]
  cases h : s.isEmpty with
  | false => simp [bind,Except.bind, flag, step, «шаг»]
  | true =>
    simp [splitText,step,«шаг»,«найти», «разобрать»,«подходит»,«вставить»,h,hxa,bind,Except.bind] at hb
    subst v
    simp [eqName,step,«шаг»,«найти»,hra,hxa,bind,Except.bind,«двучлен»,«равны»,«равен64»]

def accepts (P : «Программа») (f : String) (i : Nat) : Bool :=
  match «функцияПрограммы» P f with
  | some g =>
    match g.«параметры», g.«постусловия»[i]?, g.«тело» with
    | [x,a], some q, .«разбор» (.«имя» y) ((.«пусто»,.«имя» z) :: _) =>
      decide (x = y ∧ a = z ∧ x ≠ a ∧ q.«связка» ≠ x ∧ q.«связка» ≠ a) &&
        (matchesExpr q.«выражение» (goal x a q.«связка» true) ||
         matchesExpr q.«выражение» (goal x a q.«связка» false))
    | _,_,_ => false
  | none => false

theorem checked (P : «Программа») (f : String) (i : Nat) (h : accepts P f i = true) :
    ∃ g q x a, «функцияПрограммы» P f = some g ∧ g.«параметры» = [x,a] ∧
      g.«постусловия»[i]? = some q ∧ ∀ s d, valid P [(x,.«строка» s),(a,.«число» d)]
        q.«связка» g.«тело» q.«выражение» := by
  unfold accepts at h
  split at h
  next g hg =>
    split at h
    · rename_i x a q y z rest hp hq hb
      simp only [Bool.and_eq_true,decide_eq_true_eq,Bool.or_eq_true] at h
      obtain ⟨⟨rfl,rfl,hxa,hrx,hra⟩,hc⟩ := h
      refine ⟨g,q,x,a,hg,hp,hq,?_⟩
      intro s d
      rw [hb]
      rcases hc with h|h <;> rw [same h] <;> exact split_ok P _ _ _ _ _ _ _ hxa hrx hra
    · cases h
  · cases h

private def sample (x a r : String) (q : «Выр») : «Программа» :=
  [⟨"f",["text","init"],splitText x a [],[⟨r,"",q⟩]⟩]

#guard accepts (sample "text" "init" "r" (goal "text" "init" "r" true)) "f" 0
#guard accepts (sample "text" "init" "r" (goal "text" "init" "r" false)) "f" 0
#guard !accepts (sample "text" "init" "r" (goal "text" "other" "r" false)) "f" 0
#guard !accepts (sample "text" "other" "r" (goal "text" "init" "r" true)) "f" 0
#guard !accepts (sample "text" "init" "text" (goal "text" "init" "text" true)) "f" 0

end «Эталон».Recorded
