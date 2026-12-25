import Semantics.Requirement

namespace «Эталон»

/-- Нельзя считать любое значение равным себе. Для списка достаточно
    рефлексивности его элементов. -/
theorem «равны-при-дописывании» (x : «Зн») (hx : «равны» x x = true) :
    ∀ xs, «равныСписки» xs xs = true → «равныСписки» (xs ++ [x]) (xs ++ [x]) = true
  | [], _ => by simp [«равныСписки», hx]
  | y :: ys, h => by
    simp only [«равныСписки», Bool.and_eq_true] at h
    simp [«равныСписки», h.1, «равны-при-дописывании» x hx ys h.2]

theorem «равны-при-построении» {op : String} (hop : op = "приписать" ∨ op = "добавить")
    {x t v : «Зн»} (hx : «равны» x x = true) (ht : «равны» t t = true)
    (h : «форма» op [x,t] = .ok v) : «равны» v v = true := by
  rcases hop with rfl | rfl <;> cases t <;> simp [«форма», «беда»] at h
  · subst v
    simpa [«равны», «равныСписки», hx] using ht
  · subst v
    simp only [«равны»] at ht ⊢
    exact «равны-при-дописывании» x hx _ ht

theorem «выписанные-равны» (P : «Программа») (ps : List String) (ρ : «Среда») (m : Nat)
    (hρ : ∀ x ∈ ps, ∀ u, «найти» x ρ = some u → «равны» u u = true) :
    ∀ es vs, es.all («себеРавное» ps) = true →
      «вычВсе» («выч» P m) ρ es = .ok vs → «равныСписки» vs vs = true
  | [], vs, _, h => by simp [«вычВсе»] at h; subst vs; rfl
  | e :: r, vs, he, h => by
    simp only [List.all_cons, Bool.and_eq_true] at he
    simp only [«вычВсе»] at h
    cases hx : «выч» P m ρ e with
    | error c => rw [hx] at h; cases h
    | ok x =>
      rw [hx] at h
      cases ht : «вычВсе» («выч» P m) ρ r with
      | error c => rw [ht] at h; cases h
      | ok t =>
        rw [ht] at h
        cases h
        simp only [«равныСписки», Bool.and_eq_true]
        exact ⟨«себеРавное-верно» P ps ρ hρ m e x he.1 hx, «выписанные-равны» P ps ρ m hρ r t he.2 ht⟩

/-- Проверка учитывает число вложенных конструкторов. Нулевой запас
    даёт только прежнее сравнение простых выражений. -/
def «таЖеСборкаСписка» (ps : List String) : Nat → «Выр» → «Выр» → Bool
  | _ + 1, .«список» es, .«список» fs =>
    «тотЖеВсе» es fs && es.all («себеРавное» ps)
  | k + 1, .«форма» n [x,l], .«форма» m [y,r] =>
    decide (n = "приписать" ∨ n = "добавить") && decide (n = m) &&
      «тотЖе» x y && «себеРавное» ps x && «таЖеСборкаСписка» ps k l r
  | _, e, f => «тотЖе» e f && «себеРавное» ps e

theorem «сборка-списка-верна» (P : «Программа») (ps : List String) (ρ : «Среда»)
    (hρ : ∀ x ∈ ps, ∀ u, «найти» x ρ = some u → «равны» u u = true)
    (k : Nat) (e f : «Выр») (h : «таЖеСборкаСписка» ps k e f = true) :
    e = f ∧ ∀ m v, «выч» P m ρ e = .ok v → «равны» v v = true := by
  induction k generalizing e f with
  | zero =>
    simp [«таЖеСборкаСписка»] at h
    exact ⟨«тотЖе-верно» _ _ h.1, fun m v => «себеРавное-верно» P ps ρ hρ m e v h.2⟩
  | succ k ih =>
    unfold «таЖеСборкаСписка» at h
    split at h
    · rename_i d es fs hd
      have hk : d = k := Nat.succ.inj hd.symm
      subst d
      simp only [Bool.and_eq_true] at h
      refine ⟨by rw [«тотЖеВсе-верно» _ _ h.1], ?_⟩
      intro m v hv
      cases m with
      | zero => simp [«выч»] at hv
      | succ m =>
        simp only [«выч», «шаг»] at hv
        cases hx : «вычВсе» («выч» P m) ρ es with
        | error c => rw [hx] at hv; cases hv
        | ok xs =>
          rw [hx] at hv
          cases hv
          exact «выписанные-равны» P ps ρ m hρ es xs h.2 hx
    · rename_i d n x l t y r hd
      have hk : d = k := Nat.succ.inj hd.symm
      subst d
      simp only [Bool.and_eq_true, decide_eq_true_eq] at h
      obtain ⟨⟨⟨⟨hn,ht⟩,hxy⟩,hx⟩,hl⟩ := h
      obtain ⟨hlr, hr⟩ := ih l r hl
      refine ⟨by rw [ht, «тотЖе-верно» _ _ hxy, hlr], ?_⟩
      intro m v hv
      cases m with
      | zero => simp [«выч»] at hv
      | succ m =>
        simp only [«выч», «шаг», «вычВсе»] at hv
        cases h1 : «выч» P m ρ x with
        | error c => rw [h1] at hv; cases hv
        | ok a =>
          rw [h1] at hv
          cases h2 : «выч» P m ρ l with
          | error c => rw [h2] at hv; cases hv
          | ok b =>
            rw [h2] at hv
            exact «равны-при-построении» hn («себеРавное-верно» P ps ρ hρ m x a hx h1) (hr m b h2) hv
    · simp only [Bool.and_eq_true] at h
      exact ⟨«тотЖе-верно» _ _ h.1, fun m v => «себеРавное-верно» P ps ρ hρ m _ v h.2⟩


def «глубинаСборкиСписка» : «Выр» → Nat
  | .«форма» _ [_,l] => «глубинаСборкиСписка» l + 1
  | _ => 1

def «построенСписок» : «Выр» → Bool
  | .«форма» n [_,_] => decide (n = "приписать" ∨ n = "добавить")
  | .«список» _ => true
  | _ => false

def «равноСписку?» (g : «Функция») (q : «Постусловие») : Bool :=
  match q.«выражение» with
  | .«двучлен» op (.«имя» y) e =>
    decide (op = "eq") && decide (y = q.«связка») && «построенСписок» e &&
      !(«свободные» e).contains q.«связка» &&
      «таЖеСборкаСписка» g.«параметры» («глубинаСборкиСписка» e) e g.«тело»
  | _ => false

def «принятьСписок» (P : «Программа») (f : String) (i : Nat) : Bool :=
  match «функцияПрограммы» P f with
  | none => false
  | some g =>
    match g.«постусловия»[i]? with
    | none => false
    | some q => «равноСписку?» g q

theorem «список-верно» (P : «Программа») (g : «Функция») (q : «Постусловие») (h : «равноСписку?» g q = true)
    (vs : List «Зн») (hs : ∀ u ∈ vs, «равны» u u = true) (m m' : Nat) (v w : «Зн»)
    (hb : «выч» P m («привязать» g.«параметры» vs) g.«тело» = .ok v)
    (hq : «выч» P m' ((q.«связка», v) :: «привязать» g.«параметры» vs) q.«выражение» = .ok w) :
    w = .«признак» true := by
  unfold «равноСписку?» at h
  split at h
  · rename_i op y e he
    simp only [Bool.and_eq_true, decide_eq_true_eq, Bool.not_eq_true'] at h
    obtain ⟨⟨⟨⟨hop, hy⟩, _⟩, hfree⟩, hlist⟩ := h
    subst hop
    subst hy
    rw [he] at hq
    match m', hq with
    | 0, hq => simp [«выч»] at hq
    | k + 1, hq =>
      simp only [«выч», «шаг»] at hq
      cases hx : «выч» P k ((q.«связка», v) :: «привязать» g.«параметры» vs) (.«имя» q.«связка») with
      | error c => rw [hx] at hq; cases hq
      | ok x =>
        rw [hx] at hq
        cases hy : «выч» P k ((q.«связка», v) :: «привязать» g.«параметры» vs) e with
        | error c => rw [hy] at hq; cases hq
        | ok y =>
          rw [hy] at hq
          have hxv : x = v := by
            match k, hx with
            | 0, hx => simp [«выч»] at hx
            | j + 1, hx =>
              simp only [«выч», «шаг», «найти», ↓reduceIte, Except.ok.injEq] at hx
              exact hx.symm
          rw [«без-связки» P k e q.«связка» v hfree] at hy
          obtain ⟨heq,hr⟩ := «сборка-списка-верна» P g.«параметры» («привязать» g.«параметры» vs)
            (fun z _ u hz => hs u («привязанное-из-доводов» _ _ z u hz)) _ _ _ hlist
          have hyy := hr k y hy
          rw [heq] at hy
          have h1 := «топливо-моно» P (Nat.le_max_left k m) _ _ hy (by intro c; cases c)
          have h2 := «топливо-моно» P (Nat.le_max_right k m) _ _ hb (by intro c; cases c)
          rw [h1] at h2
          have hyv : y = v := Except.ok.inj h2
          rw [hxv, hyv] at hq
          have hq' : «двучлен» "eq" v v = .ok w := hq
          simp only [«двучлен», ↓reduceIte, Except.ok.injEq] at hq'
          rw [← hq', ← hyv, hyy]
  · cases h

/-- Равенство результата построенному списку верно на всяких доводах, равных себе. -/
theorem «список-доказан» (P : «Программа») (f : String) (i : Nat) (h : «принятьСписок» P f i = true) :
    ∃ g q, «функцияПрограммы» P f = some g ∧ g.«постусловия»[i]? = some q ∧
      ∀ vs, (∀ u ∈ vs, «равны» u u = true) → ∀ m m' v w,
        «выч» P m («привязать» g.«параметры» vs) g.«тело» = .ok v →
        «выч» P m' ((q.«связка», v) :: «привязать» g.«параметры» vs) q.«выражение» = .ok w →
        w = .«признак» true := by
  unfold «принятьСписок» at h
  cases hg : «функцияПрограммы» P f with
  | none => simp [hg] at h
  | some g =>
    simp only [hg] at h
    cases hq : g.«постусловия»[i]? with
    | none => simp [hq] at h
    | some q =>
      simp only [hq] at h
      exact ⟨g, q, rfl, hq, fun vs hs m m' v w hb hw => «список-верно» P g q h vs hs m m' v w hb hw⟩

namespace «ПробыСборкиСписка»

def «проверить» (e t : «Выр») : Bool :=
  let q : «Постусловие» :=
    { «связка» := "результат", «код» := "FLANG_PROPERTY",
      «выражение» := .«двучлен» "eq" (.«имя» "результат") e }
  let g : «Функция» :=
    { «имя» := "Ф", «параметры» := ["x", "y", "xs"],
      «тело» := t, «постусловия» := [q] }
  «принятьСписок» [g] "Ф" 0

def «пара» : «Выр» := .«список» [.«имя» "x", .«имя» "y"]
def «спереди» : «Выр» := .«форма» "приписать" [.«имя» "x", «пара»]
def «сзади» : «Выр» := .«форма» "добавить" [.«имя» "y", .«имя» "xs"]

#guard «проверить» «пара» «пара»
#guard «проверить» «спереди» «спереди»
#guard «проверить» «сзади» «сзади»
#guard !«проверить» «пара» (.«список» [.«имя» "y", .«имя» "x"])
#guard !«проверить» «спереди» (.«форма» "добавить" [.«имя» "x", «пара»])
#guard !«проверить» «сзади» (.«форма» "добавить" [.«имя» "x", .«имя» "xs"])
#guard !«проверить» (.«список» [.«имя» "z"]) (.«список» [.«имя» "z"])

end «ПробыСборкиСписка»
end «Эталон»
