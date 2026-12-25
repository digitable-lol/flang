import Semantics.Requirement

namespace «Эталон»

/-- При чтении в два шага имя номера не должно скрывать имя списка. -/
def «раскрытьИндекс» (x : String) : «Выр» → «Выр»
  | .«пусть» k i (.«форма» n [.«имя» y, .«имя» z]) =>
      if n = "элемент" ∧ k = y ∧ z = x ∧ k ≠ x
      then .«форма» "элемент" [i, .«имя» x]
      else .«пусть» k i (.«форма» n [.«имя» y, .«имя» z])
  | b => b

theorem «раскрыть-индекс-верно» (P : «Программа») (ρ : «Среда») (x : String)
    (l : «Зн») (b : «Выр») (m : Nat) (v : «Зн»)
    (h : «выч» P m ((x, l) :: ρ) b = .ok v) :
    «выч» P m ((x, l) :: ρ) («раскрытьИндекс» x b) = .ok v := by
  unfold «раскрытьИндекс»
  split
  · rename_i k i n y z
    split
    · rename_i ok
      obtain ⟨hn, hy, hz, hk⟩ := ok
      subst n y z
      cases m with
      | zero => simp [«выч»] at h
      | succ m =>
        simp only [«выч», «шаг», «вычВсе»] at h ⊢
        cases e : «выч» P m ((x, l) :: ρ) i with
        | error c => rw [e] at h; cases h
        | ok w =>
          rw [e] at h
          change «выч» P m ((k, w) :: (x, l) :: ρ)
            (.«форма» "элемент" [.«имя» k, .«имя» x]) = .ok v at h
          cases m with
          | zero => simp [«выч»] at h
          | succ t =>
            simp only [«выч», «шаг», «вычВсе»] at h
            cases t with
            | zero => cases h
            | succ t =>
              have hne : ¬ x = k := Ne.symm hk
              simpa [«выч», «шаг», «вычВсе», «найти», hk, hne] using h
    · exact h
  · exact h

/-- Переносим чтение элемента из тела в левую часть постусловия.
    Свободные имена правой части имеют те же значения в обеих средах. -/
theorem «перенос-элемента» (P : «Программа») (ρ : «Среда») (x y : String)
    (b r : «Выр») (l v w : «Зн») (m a : Nat)
    (hx : («свободные» r).contains x = false) (hy : («свободные» r).contains y = false)
    (hb : «выч» P m ((x, l) :: ρ) b = .ok v)
    (hq : «выч» P a ((y, v) :: ρ) (.«двучлен» "eq" (.«имя» y) r) = .ok w) :
    ∃ k, «выч» P k ((x, l) :: ρ) (.«двучлен» "eq" b r) = .ok w := by
  cases a with
  | zero => simp [«выч»] at hq
  | succ a =>
    simp only [«выч», «шаг»] at hq
    cases hv : «выч» P a ((y, v) :: ρ) (.«имя» y) with
    | error c => rw [hv] at hq; cases hq
    | ok u =>
      rw [hv] at hq
      have hu := «имя-значение» P a _ _ _ hv
      simp only [«найти», ↓reduceIte, Option.some.injEq] at hu
      subst u
      cases hr : «выч» P a ((y, v) :: ρ) r with
      | error c => rw [hr] at hq; cases hq
      | ok z =>
        rw [hr] at hq
        have hr' : «выч» P a ((x, l) :: ρ) r = .ok z := by
          rw [«без-связки» P a r x _ hx]
          rw [«без-связки» P a r y _ hy] at hr
          exact hr
        have hb' := «топливо-моно» P (Nat.le_max_left m a) _ _ hb (by intro c; cases c)
        have hr'' := «топливо-моно» P (Nat.le_max_right m a) _ _ hr' (by intro c; cases c)
        refine ⟨max m a + 1, ?_⟩
        simp only [«выч», «шаг», hb', hr'']
        exact hq

/-- Проверяем чтение элемента по месту или длине списка. Обе связки должны
    оставлять свободными имена в ожидаемом значении. -/
def «индексВТеле?» (g : «Функция») (q : «Постусловие») : Bool :=
  match g.«тело», q.«выражение» with
  | .«пусть» x xs b, .«двучлен» op (.«имя» y) r =>
      let q' : «Постусловие» := ⟨x, q.«код», .«двучлен» "eq" («раскрытьИндекс» x b) r⟩
      let g' := { g with «тело» := xs }
      decide (op = "eq" ∧ y = q.«связка») && !(«свободные» r).contains x &&
        !(«свободные» r).contains q.«связка» && («элементНаМесте?» g' q' || «последнийНаМесте?» g' q')
  | _, _ => false

def «принятьИндекс» (P : «Программа») (f : String) (i : Nat) : Bool :=
  match «функцияПрограммы» P f with
  | none => false
  | some g =>
    match g.«постусловия»[i]? with
    | none => false
    | some q => «индексВТеле?» g q

theorem «индекс-верно» (P : «Программа») (g : «Функция») (q : «Постусловие»)
    (h : «индексВТеле?» g q = true) (vs : List «Зн») (hs : ∀ u ∈ vs, «равны» u u = true)
    (hshort : «короткиеВсе» vs = true) (m m' : Nat) (v w : «Зн»)
    (hb : «выч» P m («привязать» g.«параметры» vs) g.«тело» = .ok v)
    (hq : «выч» P m' ((q.«связка», v) :: «привязать» g.«параметры» vs) q.«выражение» = .ok w) :
    w = .«признак» true := by
  unfold «индексВТеле?» at h
  split at h
  · rename_i x xs b op y r hbody hpost
    simp only [Bool.and_eq_true, decide_eq_true_eq, Bool.not_eq_true', Bool.or_eq_true] at h
    obtain ⟨⟨⟨⟨hop, hy⟩, hfree⟩, hres⟩, alt⟩ := h
    subst op y
    rw [hbody] at hb
    rw [hpost] at hq
    cases m with
    | zero => simp [«выч»] at hb
    | succ m =>
      simp only [«выч», «шаг»] at hb
      cases hl : «выч» P m («привязать» g.«параметры» vs) xs with
      | error c => rw [hl] at hb; cases hb
      | ok l =>
        rw [hl] at hb
        have hnorm := «раскрыть-индекс-верно» P («привязать» g.«параметры» vs) x l b m v hb
        obtain ⟨k, hw⟩ := «перенос-элемента» P _ x q.«связка» _ r l v w m m' hfree hres hnorm hq
        rcases alt with a | a
        · exact «элемент-на-месте-верно» P _ _ a vs hs m k l w hl hw
        · exact «последний-на-месте-верно» P _ _ a vs hs hshort m k l w hl hw
  · cases h

theorem «индекс-доказан» (P : «Программа») (f : String) (i : Nat) (h : «принятьИндекс» P f i = true) :
    ∃ g q, «функцияПрограммы» P f = some g ∧ g.«постусловия»[i]? = some q ∧
      ∀ vs, (∀ u ∈ vs, «равны» u u = true) → «короткиеВсе» vs = true → ∀ m m' v w,
        «выч» P m («привязать» g.«параметры» vs) g.«тело» = .ok v →
        «выч» P m' ((q.«связка», v) :: «привязать» g.«параметры» vs) q.«выражение» = .ok w →
        w = .«признак» true := by
  unfold «принятьИндекс» at h
  cases hg : «функцияПрограммы» P f with
  | none => simp [hg] at h
  | some g =>
    cases hq : g.«постусловия»[i]? with
    | none => simp [hg, hq] at h
    | some q =>
      simp only [hg, hq] at h
      exact ⟨g, q, rfl, hq, «индекс-верно» P g q h⟩

namespace «ПробыИндекса»

def «проверить» (xs b : «Выр») (r : String := "x") (op : String := "eq") : Bool :=
  let q : «Постусловие» :=
    { «связка» := "v", «код» := "FLANG_PROPERTY",
      «выражение» := .«двучлен» op (.«имя» "v") (.«имя» r) }
  let g : «Функция» :=
    { «имя» := "Ф", «параметры» := ["x", "y", "xs", "a", "v"],
      «тело» := .«пусть» "a" xs b, «постусловия» := [q] }
  «принятьИндекс» [g] "Ф" 0

def «спереди» (x : String) : «Выр» := .«форма» "приписать" [.«имя» x, .«имя» "xs"]
def «сзади» : «Выр» := .«форма» "добавить" [.«имя» "x", .«имя» "xs"]
def «взять» (i : «Выр») : «Выр» := .«форма» "элемент" [i, .«имя» "a"]
def «номер» (n : Nat) : «Выр» := .«лит» (.«число» («изЦелого» n))
def «длина» : «Выр» := .«форма» "длина" [.«имя» "a"]

#guard «проверить» («спереди» "x") («взять» («номер» 1))
#guard «проверить» «сзади» («взять» «длина»)
#guard «проверить» «сзади» (.«пусть» "i" «длина» («взять» (.«имя» "i")))
#guard !«проверить» «сзади» (.«пусть» "a" «длина» («взять» (.«имя» "a")))
#guard !«проверить» «сзади» («взять» «длина») "y"
#guard !«проверить» «сзади» («взять» «длина») "x" "ne"
#guard !«проверить» («спереди» "x") («взять» («номер» 0))
#guard !«проверить» («спереди» "x") («взять» («номер» 2))
#guard !«проверить» («спереди» "a") («взять» («номер» 1)) "a"
#guard !«проверить» («спереди» "v") («взять» («номер» 1)) "v"

end «ПробыИндекса»
end «Эталон»
