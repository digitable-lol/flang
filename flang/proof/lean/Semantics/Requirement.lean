import Semantics.Closed
import Semantics.Lengths

set_option linter.unusedVariables false

namespace «Эталон»

def «тотЖеЗн» : «Зн» → «Зн» → Bool
  | .«число» a, .«число» b => decide (a = b)
  | .«строка» a, .«строка» b => decide (a = b)
  | .«признак» a, .«признак» b => decide (a = b)
  | .«ничто», .«ничто» => true
  | _, _ => false

theorem «тотЖеЗн-верно» (v w : «Зн») (h : «тотЖеЗн» v w = true) : v = w := by
  cases v <;> cases w <;> simp_all [«тотЖеЗн»]

mutual
def «тотЖе» : «Выр» → «Выр» → Bool
  | .«лит» v, .«лит» w => «тотЖеЗн» v w
  | .«имя» x, .«имя» y => decide (x = y)
  | .«двучлен» o a b, .«двучлен» o' a' b' => decide (o = o') && «тотЖе» a a' && «тотЖе» b b'
  | .«если» c t e, .«если» c' t' e' => «тотЖе» c c' && «тотЖе» t t' && «тотЖе» e e'
  | .«поле» t p, .«поле» t' p' => «тотЖе» t t' && decide (p = p')
  | .«форма» n as, .«форма» n' as' => decide (n = n') && «тотЖеВсе» as as'
  | .«вызов» f as, .«вызов» f' as' => decide (f = f') && «тотЖеВсе» as as'
  | _, _ => false
def «тотЖеВсе» : List «Выр» → List «Выр» → Bool
  | [], [] => true
  | a :: r, b :: s => «тотЖе» a b && «тотЖеВсе» r s
  | _, _ => false
end

mutual
theorem «тотЖе-верно» : ∀ a b, «тотЖе» a b = true → a = b
  | .«лит» v, b, h => by
    cases b with
    | «лит» w => simp only [«тотЖе»] at h; rw [«тотЖеЗн-верно» v w h]
    | _ => simp [«тотЖе»] at h
  | .«имя» x, b, h => by
    cases b with
    | «имя» y => simp only [«тотЖе», decide_eq_true_eq] at h; rw [h]
    | _ => simp [«тотЖе»] at h
  | .«двучлен» o a b, c, h => by
    cases c with
    | «двучлен» o' a' b' =>
      simp only [«тотЖе», Bool.and_eq_true, decide_eq_true_eq] at h
      obtain ⟨⟨ho, ha⟩, hb⟩ := h
      rw [ho, «тотЖе-верно» a a' ha, «тотЖе-верно» b b' hb]
    | _ => simp [«тотЖе»] at h
  | .«если» c t e, d, h => by
    cases d with
    | «если» c' t' e' =>
      simp only [«тотЖе», Bool.and_eq_true] at h
      obtain ⟨⟨hc, ht⟩, he⟩ := h
      rw [«тотЖе-верно» c c' hc, «тотЖе-верно» t t' ht, «тотЖе-верно» e e' he]
    | _ => simp [«тотЖе»] at h
  | .«поле» t p, d, h => by
    cases d with
    | «поле» t' p' =>
      simp only [«тотЖе», Bool.and_eq_true, decide_eq_true_eq] at h
      obtain ⟨ht, hp⟩ := h
      rw [«тотЖе-верно» t t' ht, hp]
    | _ => simp [«тотЖе»] at h
  | .«форма» n as, d, h => by
    cases d with
    | «форма» n' as' =>
      simp only [«тотЖе», Bool.and_eq_true, decide_eq_true_eq] at h
      obtain ⟨hn, ha⟩ := h
      rw [hn, «тотЖеВсе-верно» as as' ha]
    | _ => simp [«тотЖе»] at h
  | .«вызов» f as, d, h => by
    cases d with
    | «вызов» f' as' =>
      simp only [«тотЖе», Bool.and_eq_true, decide_eq_true_eq] at h
      obtain ⟨hf, ha⟩ := h
      rw [hf, «тотЖеВсе-верно» as as' ha]
    | _ => simp [«тотЖе»] at h
  | .«пусть» _ _ _, b, h | .«разбор» _ _, b, h | .«свёртка» _ _ _ _ _, b, h | .«отобразить» _ _ _, b, h
  | .«отфильтровать» _ _ _, b, h | .«список» _, b, h | .«запись» _, b, h | .«конструктор» _ _, b, h
  | .«ссылка» _ _, b, h | .«применить» _ _, b, h => by cases b <;> simp [«тотЖе»] at h
theorem «тотЖеВсе-верно» : ∀ as bs, «тотЖеВсе» as bs = true → as = bs
  | [], [], h => rfl
  | a :: r, b :: s, h => by
    simp only [«тотЖеВсе», Bool.and_eq_true] at h
    rw [«тотЖе-верно» a b h.1, «тотЖеВсе-верно» r s h.2]
  | [], _ :: _, h | _ :: _, [], h => by simp [«тотЖеВсе»] at h
end

def «принятьПосылкой» («связка» : String) («посылки» : List «Выр») («цель» : «Выр») : Bool :=
  «посылки».any («тотЖе» «цель») && !(«посылки».any (fun p => («свободные» p).contains «связка»))

theorem «без-связки» (P : «Программа») (m : Nat) (p : «Выр») («связка» : String) (v : «Зн»)
    (hp : («свободные» p).contains «связка» = false) (ρ : «Среда») :
    «выч» P m ((«связка», v) :: ρ) p = «выч» P m ρ p := by
  have hs : ∀ ρ', (∀ y ∈ «свободные» p, «найти» y ρ' = «найти» y ρ) → «Согласны» [] ρ ρ' («свободные» p) := by
    intro ρ' h y hy
    simp only [«найти», Option.none_or]
    exact h y hy
  have h1 := «подст-верна» P m [] ρ ((«связка», v) :: ρ) p (hs _ (fun y hy => by
    have hne : «связка» ≠ y := by
      intro he
      subst he
      simp [hy] at hp
    simp [«найти», hne]))
  have h2 := «подст-верна» P m [] ρ ρ p (hs _ (fun y _ => rfl))
  rw [← h1, h2]

theorem «посылкой-верно» («связка» : String) («посылки» : List «Выр») («цель» : «Выр»)
    (h : «принятьПосылкой» «связка» «посылки» «цель» = true) (P : «Программа») (m : Nat) (ρ : «Среда»)
    (v : «Зн») (hpre : ∀ p ∈ «посылки», «выч» P m ρ p = .ok (.«признак» true)) :
    «выч» P m ((«связка», v) :: ρ) «цель» = .ok (.«признак» true) := by
  unfold «принятьПосылкой» at h
  simp only [Bool.and_eq_true, List.any_eq_true, Bool.not_eq_true', List.any_eq_false] at h
  obtain ⟨⟨p, hp, heq⟩, hfree⟩ := h
  rw [«тотЖе-верно» _ _ heq, «без-связки» P m p «связка» v (by simpa using hfree p hp) ρ]
  exact hpre p hp

/-- Выражение, чьё значение равно себе, когда себе равны значения имён `ps`: литерал, равный себе,
имя из `ps`, двучлен, длина, выбор из двух таких. Не всякое значение эталона равно себе: запись с
повторённым именем поля себе не равна («поляРавны» ищет поле по имени и берёт первое). -/
def «себеРавное» (ps : List String) : «Выр» → Bool
  | .«лит» v => «равны» v v
  | .«имя» x => ps.contains x
  | .«двучлен» _ _ _ => true
  | .«форма» n _ => decide (n = "длина")
  | .«если» _ t e => «себеРавное» ps t && «себеРавное» ps e
  | _ => false

theorem «длина-число» (vs : List «Зн») (u : «Зн») (h : «форма» "длина" vs = .ok u) : ∃ d, u = .«число» d := by
  match vs with
  | [] => simp [«форма», «беда»] at h
  | [v] =>
    obtain ⟨k, _, hu⟩ := «форма-длина-обратно» v u h
    exact ⟨_, hu⟩
  | _ :: _ :: _ => simp [«форма», «беда»] at h

theorem «себеРавное-верно» (P : «Программа») (ps : List String) (ρ : «Среда»)
    (hρ : ∀ x ∈ ps, ∀ u, «найти» x ρ = some u → «равны» u u = true) :
    ∀ (m : Nat) (e : «Выр») (v : «Зн»), «себеРавное» ps e = true → «выч» P m ρ e = .ok v → «равны» v v = true
  | 0, e, v, _, hv => by simp [«выч»] at hv
  | m + 1, .«лит» w, v, h, hv => by
    simp only [«выч», «шаг», Except.ok.injEq] at hv
    subst hv
    exact h
  | m + 1, .«имя» x, v, h, hv => by
    simp only [«себеРавное», List.contains_iff_mem] at h
    simp only [«выч», «шаг»] at hv
    cases hx : «найти» x ρ with
    | none => rw [hx] at hv; cases hv
    | some u =>
      rw [hx] at hv
      cases hv
      exact hρ x h _ hx
  | m + 1, .«двучлен» op a b, v, h, hv => by
    simp only [«выч», «шаг»] at hv
    cases hx : «выч» P m ρ a with
    | error c => rw [hx] at hv; cases hv
    | ok x =>
      rw [hx] at hv
      cases hy : «выч» P m ρ b with
      | error c => rw [hy] at hv; cases hv
      | ok y =>
        rw [hy] at hv
        exact «равны-плоское» v («двучлен-плоский» op x y v hv)
  | m + 1, .«форма» n as, v, h, hv => by
    simp only [«себеРавное», decide_eq_true_eq] at h
    subst h
    simp only [«выч», «шаг»] at hv
    cases hvs : «вычВсе» («выч» P m) ρ as with
    | error c => rw [hvs] at hv; cases hv
    | ok vs =>
      rw [hvs] at hv
      obtain ⟨d, rfl⟩ := «длина-число» vs v hv
      simp [«равны», «равен64»]
  | m + 1, .«если» c t e, v, h, hv => by
    simp only [«себеРавное», Bool.and_eq_true] at h
    simp only [«выч», «шаг»] at hv
    cases hc : «выч» P m ρ c with
    | error c' => rw [hc] at hv; cases hv
    | ok u =>
      rw [hc] at hv
      cases u with
      | «признак» b =>
        cases b with
        | true => exact «себеРавное-верно» P ps ρ hρ m t v h.1 hv
        | false => exact «себеРавное-верно» P ps ρ hρ m e v h.2 hv
      | _ => cases hv
  | m + 1, .«пусть» _ _ _, v, h, _ | m + 1, .«вызов» _ _, v, h, _ | m + 1, .«разбор» _ _, v, h, _
  | m + 1, .«свёртка» _ _ _ _ _, v, h, _ | m + 1, .«отобразить» _ _ _, v, h, _
  | m + 1, .«отфильтровать» _ _ _, v, h, _ | m + 1, .«список» _, v, h, _ | m + 1, .«запись» _, v, h, _
  | m + 1, .«конструктор» _ _, v, h, _ | m + 1, .«поле» _ _, v, h, _ | m + 1, .«ссылка» _ _, v, h, _
  | m + 1, .«применить» _ _, v, h, _ => by simp [«себеРавное»] at h

theorem «привязанное-из-доводов» : ∀ (ps : List String) (vs : List «Зн») (x : String) (u : «Зн»),
    «найти» x («привязать» ps vs) = some u → u ∈ vs
  | [], _, x, u, h => by simp [«привязать», «найти»] at h
  | _ :: _, [], x, u, h => by simp [«привязать», «найти»] at h
  | p :: ps, w :: vs, x, u, h => by
    simp only [«привязать», List.zip_cons_cons, «найти»] at h
    split at h
    · cases h; exact List.mem_cons_self
    · exact List.mem_cons_of_mem _ («привязанное-из-доводов» ps vs x u h)

theorem «плюс64-перестановка» (x y : «Д64») : «плюс64» x y = «плюс64» y x := by
  cases x <;> cases y <;> simp only [«плюс64»]
  · rename_i a b
    cases a <;> cases b <;> rfl
  · rename_i a x b y
    rw [Int.add_comm, Bool.and_comm]

theorem «умножить64-перестановка» (x y : «Д64») : «умножить64» x y = «умножить64» y x := by
  cases x <;> cases y <;> simp only [«умножить64»]
  · rename_i a b
    cases a <;> cases b <;> rfl
  · rename_i a b y
    cases a <;> cases b <;> rfl
  · rename_i a x b
    cases a <;> cases b <;> rfl
  · rename_i a x b y
    rw [Nat.mul_comm y x]
    cases a <;> cases b <;> rfl

theorem «точно-перестановка» (a b : «Зн») :
    «точно?» b a = («точно?» a b).map (Option.map (fun p => (p.2, p.1))) := by
  unfold «точно?»
  cases «разряды?» a <;> cases «разряды?» b <;> simp only [Option.map]
  rename_i x y
  cases «разрядыВЧисло» x <;> cases «разрядыВЧисло» y <;> rfl

/-- Сумма и произведение эталона не зависят от порядка сторон: точный счёт складывает и умножает
натуральные, счёт binary64 — «плюс64» и «умножить64». -/
theorem «двучлен-перестановка» (op : String) (hop : op = "add" ∨ op = "mul") (a b : «Зн») :
    «двучлен» op a b = «двучлен» op b a := by
  have hd : («дробь?» b && «дробь?» a) = («дробь?» a && «дробь?» b) := Bool.and_comm _ _
  rcases hop with rfl | rfl
  · simp only [«двучлен», hd, «точно-перестановка» a b]
    cases ht : «точно?» a b with
    | some o =>
      cases o with
      | some p => simp [«точныйСчёт», Nat.add_comm]
      | none => simp
    | none =>
      cases a <;> cases b <;> simp [«счёт64», «плюс64-перестановка»]
  · simp only [«двучлен», hd, «точно-перестановка» a b]
    cases ht : «точно?» a b with
    | some o =>
      cases o with
      | some p => simp [«точныйСчёт», Nat.mul_comm]
      | none => simp
    | none =>
      cases a <;> cases b <;> simp [«счёт64», «умножить64-перестановка»]

/-- Выражение `e` даёт то же значение, что тело: то же дерево, сумма или произведение с
переставленными сторонами либо основание свёртки по выписанному пустому списку. -/
def «тотЖеДоПерестановки» : «Выр» → «Выр» → Bool
  | .«двучлен» o a b, .«двучлен» o' a' b' =>
    «тотЖе» (.«двучлен» o a b) (.«двучлен» o' a' b') ||
      (decide (o = "add" ∨ o = "mul") && decide (o = o') && «тотЖе» a b' && «тотЖе» b a')
  | e, .«свёртка» (.«список» []) n _ _ _ => «тотЖе» e n
  | e, e' => «тотЖе» e e'

theorem «до-перестановки-значение» (P : «Программа») (ρ : «Среда») (e e' : «Выр»)
    (h : «тотЖеДоПерестановки» e e' = true) (k m : Nat) (y v : «Зн»)
    (hy : «выч» P k ρ e = .ok y) (hv : «выч» P m ρ e' = .ok v) : y = v := by
  have same : ∀ (e e' : «Выр») (m' : Nat) (v' : «Зн»), «тотЖе» e e' = true → «выч» P k ρ e = .ok y →
      «выч» P m' ρ e' = .ok v' → y = v' := by
    intro e e' m' v' hs hy hv
    rw [«тотЖе-верно» _ _ hs] at hy
    have h1 := «топливо-моно» P (Nat.le_max_left k m') ρ e' hy (by intro c; cases c)
    have h2 := «топливо-моно» P (Nat.le_max_right k m') ρ e' hv (by intro c; cases c)
    rw [h1] at h2
    cases h2
    rfl
  unfold «тотЖеДоПерестановки» at h
  split at h
  · rename_i o a b o' a' b'
    simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq] at h
    rcases h with h | ⟨⟨⟨hop, ho⟩, hab⟩, hba⟩
    · exact same _ _ m v h hy hv
    · subst ho
      rw [«тотЖе-верно» _ _ hab, «тотЖе-верно» _ _ hba] at hy
      have h1 := «топливо-моно» P (Nat.le_max_left k m) ρ _ hy (by intro c; cases c)
      have h2 := «топливо-моно» P (Nat.le_max_right k m) ρ _ hv (by intro c; cases c)
      generalize max k m = M at h1 h2
      match M, h1, h2 with
      | 0, h1, _ => simp [«выч»] at h1
      | j + 1, h1, h2 =>
        simp only [«выч», «шаг»] at h1 h2
        cases hb : «выч» P j ρ b' with
        | error c => rw [hb] at h1; cases h1
        | ok x =>
          cases ha : «выч» P j ρ a' with
          | error c => rw [ha] at h2; cases h2
          | ok z =>
            rw [hb, ha] at h1
            rw [ha, hb] at h2
            have h1' : «двучлен» o x z = .ok y := h1
            have h2' : «двучлен» o z x = .ok v := h2
            rw [«двучлен-перестановка» o hop x z, h2'] at h1'
            cases h1'
            rfl
  · rename_i n a x s
    match m, hv with
    | 0, hv => simp [«выч»] at hv
    | j + 1, hv =>
      simp only [«выч», «шаг»] at hv
      cases hl : «выч» P j ρ (.«список» []) with
      | error c => rw [hl] at hv; cases hv
      | ok lv =>
        rw [hl] at hv
        cases hn : «выч» P j ρ n with
        | error c => rw [hn] at hv; cases hv
        | ok nv =>
          rw [hn] at hv
          have hlv : lv = .«список» [] := by
            match j, hl with
            | 0, hl => simp [«выч»] at hl
            | i + 1, hl =>
              simp only [«выч», «шаг», «вычВсе»] at hl
              cases hl
              rfl
          subst hlv
          have hv' : «свернуть» («выч» P j) ρ a x s nv [] = .ok v := hv
          simp only [«свернуть», Except.ok.injEq] at hv'
          subst hv'
          exact same _ _ j nv h hy hn
  · exact same _ _ m v h hy hv

/-- Постусловие `результат равен e`, где `e` — то же дерево, что тело функции, тело с
переставленными сторонами суммы или произведения либо основание свёртки по выписанному пустому
списку. -/
def «равноТелу?» (g : «Функция») (q : «Постусловие») : Bool :=
  match q.«выражение» with
  | .«двучлен» op (.«имя» y) e =>
    decide (op = "eq") && decide (y = q.«связка») && «тотЖеДоПерестановки» e g.«тело» &&
      !(«свободные» e).contains q.«связка» && «себеРавное» g.«параметры» e
  | _ => false

def «принятьТелом» (P : «Программа») (f : String) (i : Nat) : Bool :=
  match «функцияПрограммы» P f with
  | none => false
  | some g =>
    match g.«постусловия»[i]? with
    | none => false
    | some q => «равноТелу?» g q

theorem «равно-телу-верно» (P : «Программа») (g : «Функция») (q : «Постусловие») (h : «равноТелу?» g q = true)
    (vs : List «Зн») (hs : ∀ u ∈ vs, «равны» u u = true) (m m' : Nat) (v w : «Зн»)
    (hb : «выч» P m («привязать» g.«параметры» vs) g.«тело» = .ok v)
    (hq : «выч» P m' ((q.«связка», v) :: «привязать» g.«параметры» vs) q.«выражение» = .ok w) :
    w = .«признак» true := by
  unfold «равноТелу?» at h
  split at h
  · rename_i op y e he
    simp only [Bool.and_eq_true, decide_eq_true_eq, Bool.not_eq_true'] at h
    obtain ⟨⟨⟨⟨hop, hy⟩, hsame⟩, hfree⟩, hself⟩ := h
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
          have hyy : «равны» y y = true :=
            «себеРавное-верно» P g.«параметры» _
              (fun x _ u hx => hs u («привязанное-из-доводов» _ _ x u hx)) k e y hself hy
          have hyv : y = v := «до-перестановки-значение» P _ e g.«тело» hsame k m y v hy hb
          rw [hxv, hyv] at hq
          have hq' : «двучлен» "eq" v v = .ok w := hq
          simp only [«двучлен», ↓reduceIte, Except.ok.injEq] at hq'
          rw [← hq', ← hyv, hyy]
  · cases h

/-- Постусловие «результат равен телу» верно на всяких доводах, равных себе. -/
theorem «тело-есть-результат» (P : «Программа») (f : String) (i : Nat) (h : «принятьТелом» P f i = true) :
    ∃ g q, «функцияПрограммы» P f = some g ∧ g.«постусловия»[i]? = some q ∧
      ∀ vs, (∀ u ∈ vs, «равны» u u = true) → ∀ m m' v w,
        «выч» P m («привязать» g.«параметры» vs) g.«тело» = .ok v →
        «выч» P m' ((q.«связка», v) :: «привязать» g.«параметры» vs) q.«выражение» = .ok w →
        w = .«признак» true := by
  unfold «принятьТелом» at h
  cases hg : «функцияПрограммы» P f with
  | none => simp [hg] at h
  | some g =>
    simp only [hg] at h
    cases hq : g.«постусловия»[i]? with
    | none => simp [hq] at h
    | some q =>
      simp only [hq] at h
      exact ⟨g, q, rfl, hq, fun vs hs m m' v w hb hw => «равно-телу-верно» P g q h vs hs m m' v w hb hw⟩

def «даётНет» : «Исход» → Bool
  | .ok (.«признак» false) => true
  | _ => false

/-- Утверждение ложно на среде `ρ`: посылки дают «да», тело вычислено, постусловие даёт «нет». -/
def «опровергнутьНа» (P : «Программа») (f : String) (i N : Nat) («посылки» : List «Выр») (ρ : «Среда») : Bool :=
  match «функцияПрограммы» P f with
  | none => false
  | some g =>
    match g.«постусловия»[i]? with
    | none => false
    | some q =>
      decide (g.«параметры» = ρ.map (·.1)) && «посылки».all (fun p => «даётДа» («выч» P N ρ p)) &&
        match «выч» P N ρ g.«тело» with
        | .ok v => «даётНет» («выч» P N ((q.«связка», v) :: ρ) q.«выражение»)
        | .error _ => false

/-- Опровергнутое утверждение ложно в эталоне: на среде `ρ` при любом запасе от взятого посылки
дают «да», тело кончается значением, а постусловие на нём даёт «нет». -/
theorem «опровергнуто-на-значениях» (P : «Программа») (f : String) (i N : Nat) («посылки» : List «Выр»)
    (ρ : «Среда») (h : «опровергнутьНа» P f i N «посылки» ρ = true) :
    ∃ g q v, «функцияПрограммы» P f = some g ∧ g.«постусловия»[i]? = some q ∧
      g.«параметры» = ρ.map (·.1) ∧ ∀ m, N ≤ m →
        (∀ p ∈ «посылки», «выч» P m ρ p = .ok (.«признак» true)) ∧
        «выч» P m ρ g.«тело» = .ok v ∧
        «выч» P m ((q.«связка», v) :: ρ) q.«выражение» = .ok (.«признак» false) := by
  unfold «опровергнутьНа» at h
  cases hg : «функцияПрограммы» P f with
  | none => simp [hg] at h
  | some g =>
    simp only [hg] at h
    cases hq : g.«постусловия»[i]? with
    | none => simp [hq] at h
    | some q =>
      simp only [hq, Bool.and_eq_true, decide_eq_true_eq, List.all_eq_true] at h
      obtain ⟨⟨hps, hpre⟩, hrest⟩ := h
      cases hb : «выч» P N ρ g.«тело» with
      | error c => rw [hb] at hrest; cases hrest
      | ok v =>
        rw [hb] at hrest
        have hrest' : «даётНет» («выч» P N ((q.«связка», v) :: ρ) q.«выражение») = true := hrest
        have hno : «выч» P N ((q.«связка», v) :: ρ) q.«выражение» = .ok (.«признак» false) := by
          unfold «даётНет» at hrest'
          split at hrest'
          · next heq => exact heq
          · cases hrest'
        refine ⟨g, q, v, rfl, hq, hps, fun m hm => ⟨fun p hp => ?_, ?_, ?_⟩⟩
        · have hp' := hpre p hp
          unfold «даётДа» at hp'
          split at hp'
          · next heq => exact «топливо-моно» P hm ρ p heq (by intro c; cases c)
          · cases hp'
        · exact «топливо-моно» P hm ρ _ hb (by intro c; cases c)
        · exact «топливо-моно» P hm _ _ hno (by intro c; cases c)

namespace «ПробыТела»

def «ч» (k : Nat) : «Выр» := .«лит» (.«число» («изЦелого» k))

def «пост» (e : «Выр») : «Постусловие» :=
  { «связка» := "результат", «код» := "FLANG_PROPERTY", «выражение» := .«двучлен» "eq" (.«имя» "результат") e }

def «ф» (n : String) (ps : List String) (b : «Выр») (qs : List «Постусловие») : «Функция» :=
  { «имя» := n, «параметры» := ps, «тело» := b, «постусловия» := qs }

def «минус» : «Выр» := .«двучлен» "sub" («ч» 0) (.«имя» "х")

def «тотЖеХ» : «Функция» := «ф» "Тот же" ["х"] (.«имя» "х") []

def «пять» : «Функция» := «ф» "Пять" ["х"] (.«вызов» "Тот же" [«ч» 5]) [«пост» (.«имя» "х")]

def «двойное» : «Зн» := .«запись» [("поле", .«число» («изЦелого» 1)), ("поле", .«число» («изЦелого» 2))]

#guard «принятьТелом» [«ф» "Тот же" ["х"] (.«имя» "х") [«пост» (.«имя» "х")]] "Тот же" 0
#guard «принятьТелом» [«ф» "Мера" ["элементы"] (.«форма» "длина" [.«имя» "элементы"])
  [«пост» (.«форма» "длина" [.«имя» "элементы"])]] "Мера" 0
#guard «принятьТелом» [«ф» "Нуль" ["н"] («ч» 0) [«пост» («ч» 0)]] "Нуль" 0
#guard «принятьТелом» [«ф» "Противоположное" ["х"] «минус» [«пост» «минус»]] "Противоположное" 0
#guard !«принятьТелом» [«тотЖеХ», «пять»] "Пять" 0
#guard !«принятьТелом» [«ф» "Нуль" ["н"] («ч» 0) [«пост» («ч» 1)]] "Нуль" 0
#guard !«принятьТелом» [«ф» "Нуль" ["н"] («ч» 0) [«пост» («ч» 0)]] "Нуль" 1
#guard !«принятьТелом» [«ф» "Чужое имя" ["х"] (.«имя» "у") [«пост» (.«имя» "у")]] "Чужое имя" 0
#guard !«принятьТелом» [«ф» "Сам себе" ["х"] (.«имя» "результат") [«пост» (.«имя» "результат")]] "Сам себе" 0
#guard !«принятьТелом» [«ф» "Запись" [] (.«лит» «двойное») [«пост» (.«лит» «двойное»)]] "Запись" 0
#guard !«принятьТелом» [«ф» "В списке" ["х"] (.«список» [.«имя» "х"]) [«пост» (.«список» [.«имя» "х"])]] "В списке" 0
#guard «равны» «двойное» «двойное» = false
#guard «принятьТелом» [«ф» "Сумма наоборот" ["а", "б"] (.«двучлен» "add" (.«имя» "а") (.«имя» "б"))
  [«пост» (.«двучлен» "add" (.«имя» "б") (.«имя» "а"))]] "Сумма наоборот" 0
#guard «принятьТелом» [«ф» "Удвоить" ["н"] (.«двучлен» "mul" (.«имя» "н") («ч» 2))
  [«пост» (.«двучлен» "mul" («ч» 2) (.«имя» "н"))]] "Удвоить" 0
#guard «принятьТелом» [«ф» "По пустому" ["основа"]
  (.«свёртка» (.«список» []) (.«имя» "основа") "акк" "эл" (.«двучлен» "add" (.«имя» "акк") (.«имя» "эл")))
  [«пост» (.«имя» "основа")]] "По пустому" 0
#guard !«принятьТелом» [«ф» "По непустому" ["основа"]
  (.«свёртка» (.«список» [«ч» 1]) (.«имя» "основа") "акк" "эл" (.«двучлен» "add" (.«имя» "акк") (.«имя» "эл")))
  [«пост» (.«имя» "основа")]] "По непустому" 0
#guard !«принятьТелом» [«ф» "По доводу" ["основа", "элементы"]
  (.«свёртка» (.«имя» "элементы") (.«имя» "основа") "акк" "эл" (.«двучлен» "add" (.«имя» "акк") (.«имя» "эл")))
  [«пост» (.«имя» "основа")]] "По доводу" 0
#guard !«принятьТелом» [«ф» "Разность наоборот" ["а", "б"] (.«двучлен» "sub" (.«имя» "а") (.«имя» "б"))
  [«пост» (.«двучлен» "sub" (.«имя» "б") (.«имя» "а"))]] "Разность наоборот" 0
#guard !«принятьТелом» [«ф» "Склейка наоборот" ["а", "б"] (.«двучлен» "concat" (.«имя» "а") (.«имя» "б"))
  [«пост» (.«двучлен» "concat" (.«имя» "б") (.«имя» "а"))]] "Склейка наоборот" 0
#guard !«принятьТелом» [«ф» "Сумма с чужим" ["а", "б"] (.«двучлен» "add" (.«имя» "а") (.«имя» "б"))
  [«пост» (.«двучлен» "add" (.«имя» "б") (.«имя» "б"))]] "Сумма с чужим" 0
#guard !«принятьТелом» [«ф» "Сумма произведением" ["а", "б"] (.«двучлен» "add" (.«имя» "а") (.«имя» "б"))
  [«пост» (.«двучлен» "mul" (.«имя» "б") (.«имя» "а"))]] "Сумма произведением" 0
#guard «опровергнутьНа» [«ф» "Разность наоборот" ["а", "б"] (.«двучлен» "sub" (.«имя» "а") (.«имя» "б"))
  [«пост» (.«двучлен» "sub" (.«имя» "б") (.«имя» "а"))]] "Разность наоборот" 0 8 []
  [("а", .«число» («изЦелого» 0)), ("б", .«число» («изЦелого» 1))]
#guard «опровергнутьНа» [«тотЖеХ», «пять»] "Пять" 0 8 [] [("х", .«число» («изЦелого» 0))]
#guard !«опровергнутьНа» [«тотЖеХ», «пять»] "Пять" 0 8 [] [("х", .«число» («изЦелого» 5))]
#guard !«опровергнутьНа» [«тотЖеХ», «пять»] "Пять" 0 8 [.«двучлен» "gt" (.«имя» "х") («ч» 0)]
  [("х", .«число» («изЦелого» 0))]
#guard !«опровергнутьНа» [«тотЖеХ», «пять»] "Пять" 0 8 [] [("у", .«число» («изЦелого» 0))]
#guard !«опровергнутьНа» [«тотЖеХ», «пять»] "Пять" 0 1 [] [("х", .«число» («изЦелого» 0))]
#guard !«опровергнутьНа» [«ф» "Противоположное" ["х"] «минус» [«пост» «минус»]] "Противоположное" 0 8 []
  [("х", .«число» («изЦелого» 3))]

end «ПробыТела»

theorem «образы-длина» (rec : «Среда» → «Выр» → «Исход») (ρ : «Среда») (x : String) (s : «Выр») :
    ∀ (xs ws : List «Зн»), «образы» rec ρ x s xs = .ok ws → ws.length = xs.length
  | [], ws, h => by
    simp only [«образы»] at h
    cases h
    rfl
  | v :: r, ws, h => by
    simp only [«образы»] at h
    cases hw : rec ((x, v) :: ρ) s with
    | error c => rw [hw] at h; cases h
    | ok w =>
      rw [hw] at h
      cases hr : «образы» rec ρ x s r with
      | error c => rw [hr] at h; cases h
      | ok ws' =>
        rw [hr] at h
        cases h
        simp [«образы-длина» rec ρ x s r ws' hr]

theorem «длина-имени» (P : «Программа») (ρ : «Среда») (y : String) :
    ∀ (m : Nat) (x : «Зн»), «выч» P m ρ (.«форма» "длина" [.«имя» y]) = .ok x →
      ∃ u k, «найти» y ρ = some u ∧ «длинаЗн» u = some k ∧ x = .«число» («изЦелого» k)
  | 0, x, h => by simp [«выч»] at h
  | m + 1, x, h => by
    simp only [«выч», «шаг», «вычВсе»] at h
    cases hu : «выч» P m ρ (.«имя» y) with
    | error c => rw [hu] at h; cases h
    | ok u =>
      rw [hu] at h
      have h' : «форма» "длина" [u] = .ok x := h
      obtain ⟨k, hk, hx⟩ := «форма-длина-обратно» u x h'
      exact ⟨u, k, «имя-значение» P m ρ y u hu, hk, hx⟩

/-- Тело, которое сохраняет меру своего довода `l`: отображение списка `l` и разложение строки `l`
на символы. -/
def «сохраняетМеру?» (l : String) : «Выр» → Bool
  | .«отобразить» (.«имя» y) _ _ => decide (y = l)
  | .«форма» n [.«имя» y] => decide (n = "символы" ∧ y = l)
  | _ => false

theorem «сохраняет-меру-верно» (P : «Программа») (l : String) (ρ : «Среда») (m : Nat) (e : «Выр») (v : «Зн»)
    (h : «сохраняетМеру?» l e = true) (hv : «выч» P m ρ e = .ok v) :
    ∃ u k, «найти» l ρ = some u ∧ «длинаЗн» u = some k ∧ «длинаЗн» v = some k := by
  unfold «сохраняетМеру?» at h
  split at h
  · rename_i y x s
    simp only [decide_eq_true_eq] at h
    subst h
    match m, hv with
    | 0, hv => simp [«выч»] at hv
    | j + 1, hv =>
      simp only [«выч», «шаг»] at hv
      cases hl : «выч» P j ρ (.«имя» y) with
      | error c => rw [hl] at hv; cases hv
      | ok lv =>
        rw [hl] at hv
        have hy := «имя-значение» P j ρ y lv hl
        cases lv with
        | «список» xs =>
          have hv' : («образы» («выч» P j) ρ x s xs >>= fun ws => pure (.«список» ws)) = .ok v := hv
          cases hw : «образы» («выч» P j) ρ x s xs with
          | error c => rw [hw] at hv'; cases hv'
          | ok ws =>
            rw [hw] at hv'
            cases hv'
            exact ⟨_, xs.length, hy, rfl, by simp [«длинаЗн», «образы-длина» _ ρ x s xs ws hw]⟩
        | _ => cases hv
  · rename_i n y
    simp only [decide_eq_true_eq] at h
    obtain ⟨rfl, rfl⟩ := h
    match m, hv with
    | 0, hv => simp [«выч»] at hv
    | j + 1, hv =>
      simp only [«выч», «шаг», «вычВсе»] at hv
      cases hu : «выч» P j ρ (.«имя» y) with
      | error c => rw [hu] at hv; cases hv
      | ok u =>
        rw [hu] at hv
        have hy := «имя-значение» P j ρ y u hu
        have hv' : «форма» "символы" [u] = .ok v := hv
        cases u with
        | «строка» t =>
          simp [«форма»] at hv'
          subst hv'
          exact ⟨_, t.length, hy, rfl, by simp [«длинаЗн», String.length_toList]⟩
        | _ => simp [«форма», «беда»] at hv'
  · cases h

/-- Постусловие `(длина результат) равен (длина l)` при теле, которое сохраняет меру довода `l`. -/
def «мераСохранена?» (g : «Функция») (q : «Постусловие») : Bool :=
  match q.«выражение» with
  | .«двучлен» op (.«форма» n [.«имя» y]) (.«форма» n' [.«имя» l]) =>
    decide (op = "eq" ∧ n = "длина" ∧ n' = "длина" ∧ y = q.«связка» ∧ l ≠ q.«связка») && «сохраняетМеру?» l g.«тело»
  | _ => false

def «принятьМеру» (P : «Программа») (f : String) (i : Nat) : Bool :=
  match «функцияПрограммы» P f with
  | none => false
  | some g =>
    match g.«постусловия»[i]? with
    | none => false
    | some q => «мераСохранена?» g q

theorem «мера-сохранена-верно» (P : «Программа») (g : «Функция») (q : «Постусловие»)
    (h : «мераСохранена?» g q = true) (ρ : «Среда») (m m' : Nat) (v w : «Зн»)
    (hb : «выч» P m ρ g.«тело» = .ok v)
    (hq : «выч» P m' ((q.«связка», v) :: ρ) q.«выражение» = .ok w) : w = .«признак» true := by
  unfold «мераСохранена?» at h
  split at h
  · rename_i op n y n' l he
    simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    obtain ⟨⟨rfl, rfl, rfl, rfl, hne⟩, hkeep⟩ := h
    obtain ⟨u, k, hu, hk, hvk⟩ := «сохраняет-меру-верно» P l ρ m g.«тело» v hkeep hb
    rw [he] at hq
    match m', hq with
    | 0, hq => simp [«выч»] at hq
    | j + 1, hq =>
      simp only [«выч», «шаг»] at hq
      cases hx : «выч» P j ((q.«связка», v) :: ρ) (.«форма» "длина" [.«имя» q.«связка»]) with
      | error c => rw [hx] at hq; cases hq
      | ok x =>
        rw [hx] at hq
        cases hy : «выч» P j ((q.«связка», v) :: ρ) (.«форма» "длина" [.«имя» l]) with
        | error c => rw [hy] at hq; cases hq
        | ok y =>
          rw [hy] at hq
          obtain ⟨u1, k1, hu1, hk1, rfl⟩ := «длина-имени» P _ _ j x hx
          obtain ⟨u2, k2, hu2, hk2, rfl⟩ := «длина-имени» P _ _ j y hy
          simp only [«найти», ↓reduceIte, Option.some.injEq] at hu1
          subst hu1
          have hl : «найти» l ((q.«связка», v) :: ρ) = «найти» l ρ := by
            have hne' : ¬ q.«связка» = l := fun hc => hne hc.symm
            simp only [«найти», hne', ↓reduceIte]
          rw [hl, hu] at hu2
          cases hu2
          rw [hvk] at hk1
          rw [hk] at hk2
          cases hk1
          cases hk2
          have hq' : «двучлен» "eq" (.«число» («изЦелого» k)) (.«число» («изЦелого» k)) = .ok w := hq
          simp only [«двучлен», ↓reduceIte, Except.ok.injEq] at hq'
          rw [← hq']
          simp [«равны», «равен64»]
  · cases h

/-- Длина результата равна длине довода, когда тело — отображение списка-довода либо разложение
строки-довода на символы: на любой среде и при любом запасе. -/
theorem «мера-сохранена» (P : «Программа») (f : String) (i : Nat) (h : «принятьМеру» P f i = true) :
    ∃ g q, «функцияПрограммы» P f = some g ∧ g.«постусловия»[i]? = some q ∧
      ∀ ρ m m' v w, «выч» P m ρ g.«тело» = .ok v →
        «выч» P m' ((q.«связка», v) :: ρ) q.«выражение» = .ok w → w = .«признак» true := by
  unfold «принятьМеру» at h
  cases hg : «функцияПрограммы» P f with
  | none => simp [hg] at h
  | some g =>
    simp only [hg] at h
    cases hq : g.«постусловия»[i]? with
    | none => simp [hq] at h
    | some q =>
      simp only [hq] at h
      exact ⟨g, q, rfl, hq, fun ρ m m' v w hb hw => «мера-сохранена-верно» P g q h ρ m m' v w hb hw⟩

namespace «ПробыМеры»

def «длина» (x : String) : «Выр» := .«форма» "длина" [.«имя» x]

def «пост» (x : String) : «Постусловие» :=
  { «связка» := "результат", «код» := "FLANG_PROPERTY", «выражение» := .«двучлен» "eq" («длина» "результат") («длина» x) }

def «ф» (ps : List String) (b : «Выр») (q : «Постусловие») : «Функция» :=
  { «имя» := "Ф", «параметры» := ps, «тело» := b, «постусловия» := [q] }

def «постПлюсОдин» : «Постусловие» :=
  { «связка» := "результат", «код» := "FLANG_PROPERTY",
    «выражение» := .«двучлен» "eq" («длина» "результат")
      (.«двучлен» "add" («длина» "элементы") (.«лит» (.«число» («изЦелого» 1)))) }

def «единицы» : «Выр» := .«отобразить» (.«имя» "элементы") "эл" (.«лит» (.«число» («изЦелого» 1)))

#guard «принятьМеру» [«ф» ["элементы"] «единицы» («пост» "элементы")] "Ф" 0
#guard «принятьМеру» [«ф» ["текст"] (.«форма» "символы" [.«имя» "текст"]) («пост» "текст")] "Ф" 0
#guard !«принятьМеру» [«ф» ["элементы", "прочие"] «единицы» («пост» "прочие")] "Ф" 0
#guard !«принятьМеру» [«ф» ["элементы"] (.«отфильтровать» (.«имя» "элементы") "эл" (.«лит» (.«признак» true)))
  («пост» "элементы")] "Ф" 0
#guard !«принятьМеру» [«ф» ["элементы"] (.«форма» "хвост" [.«имя» "элементы"]) («пост» "элементы")] "Ф" 0
#guard !«принятьМеру» [«ф» ["текст"] (.«форма» "символы" [.«форма» "к строке" [.«имя» "текст"]]) («пост» "текст")] "Ф" 0
#guard !«принятьМеру» [«ф» ["результат"] (.«отобразить» (.«имя» "результат") "эл" (.«имя» "эл")) («пост» "результат")] "Ф" 0
#guard !«принятьМеру» [«ф» ["элементы"] «единицы» «постПлюсОдин»] "Ф" 0
#guard !«принятьМеру» [«ф» ["элементы"] «единицы» («пост» "элементы")] "Ф" 1

end «ПробыМеры»

/-- Выражение, стоящее на месте `k` (счёт с единицы) в списке, который строит тело: выписанный
список и приписывание к такому списку. -/
def «элементВыр» : Nat → «Выр» → Option «Выр»
  | 0, _ => none
  | k + 1, .«список» es => es[k]?
  | k + 1, .«форма» n [x, l] =>
    if n = "приписать" then (if k = 0 then some x else «элементВыр» k l) else none
  | _ + 1, _ => none

theorem «вычВсе-место» (rec : «Среда» → «Выр» → «Исход») (ρ : «Среда») :
    ∀ (es : List «Выр») (vs : List «Зн») (k : Nat) (x : «Выр»),
      «вычВсе» rec ρ es = .ok vs → es[k]? = some x → ∃ u, vs[k]? = some u ∧ rec ρ x = .ok u
  | [], vs, k, x, h, hk => by simp at hk
  | e :: r, vs, k, x, h, hk => by
    simp only [«вычВсе»] at h
    cases he : rec ρ e with
    | error c => rw [he] at h; cases h
    | ok v =>
      rw [he] at h
      cases hr : «вычВсе» rec ρ r with
      | error c => rw [hr] at h; cases h
      | ok w =>
        rw [hr] at h
        cases h
        cases k with
        | zero =>
          simp only [List.getElem?_cons_zero, Option.some.injEq] at hk
          subst hk
          exact ⟨v, rfl, he⟩
        | succ j =>
          simp only [List.getElem?_cons_succ] at hk
          obtain ⟨u, hu, hx⟩ := «вычВсе-место» rec ρ r w j x hr hk
          exact ⟨u, by simpa using hu, hx⟩

theorem «лит-значение» (P : «Программа») (ρ : «Среда») (c : «Зн») :
    ∀ (m : Nat) (u : «Зн»), «выч» P m ρ (.«лит» c) = .ok u → u = c
  | 0, u, h => by simp [«выч»] at h
  | m + 1, u, h => by
    simp only [«выч», «шаг», Except.ok.injEq] at h
    exact h.symm

theorem «элемент-верно» (P : «Программа») (ρ : «Среда») :
    ∀ (k : Nat) (e x : «Выр»), «элементВыр» k e = some x → ∀ (m : Nat) (v : «Зн»), «выч» P m ρ e = .ok v →
      ∃ l u m', v = .«список» l ∧ l[k - 1]? = some u ∧ «выч» P m' ρ x = .ok u := by
  intro k
  induction k with
  | zero => intro e x h; simp [«элементВыр»] at h
  | succ k ih =>
    intro e x h m v hv
    unfold «элементВыр» at h
    split at h
    · rename_i heq; cases heq
    · rename_i k' es heq
      cases heq
      match m, hv with
      | 0, hv => simp [«выч»] at hv
      | j + 1, hv =>
        simp only [«выч», «шаг»] at hv
        cases hvs : «вычВсе» («выч» P j) ρ es with
        | error c => rw [hvs] at hv; cases hv
        | ok vs =>
          rw [hvs] at hv
          cases hv
          obtain ⟨u, hu, hx⟩ := «вычВсе-место» _ ρ es vs k x hvs h
          exact ⟨vs, u, j, rfl, by simpa using hu, hx⟩
    · rename_i k' n a l heq
      cases heq
      split at h
      · rename_i hn
        subst hn
        match m, hv with
        | 0, hv => simp [«выч»] at hv
        | j + 1, hv =>
          simp only [«выч», «шаг», «вычВсе»] at hv
          cases ha : «выч» P j ρ a with
          | error c => rw [ha] at hv; cases hv
          | ok va =>
            rw [ha] at hv
            cases hl : «выч» P j ρ l with
            | error c => rw [hl] at hv; cases hv
            | ok vl =>
              rw [hl] at hv
              have hv' : «форма» "приписать" [va, vl] = .ok v := hv
              cases vl with
              | «список» r =>
                simp [«форма»] at hv'
                subst hv'
                split at h
                · rename_i hk
                  subst hk
                  cases h
                  exact ⟨va :: r, va, j, rfl, rfl, ha⟩
                · rename_i hk
                  obtain ⟨l', u, m', hl', hu, hx⟩ := ih l x h j (.«список» r) hl
                  cases hl'
                  refine ⟨va :: r, u, m', rfl, ?_, hx⟩
                  cases k with
                  | zero => exact absurd rfl hk
                  | succ k'' => simpa using hu
              | _ => simp [«форма», «беда»] at hv'
      · cases h
    · cases h

/-- Постусловие `(элемент К в результат) равен r`, где К выписано числом, а `r` — то самое выражение,
что стоит в теле на месте К. -/
def «элементНаМесте?» (g : «Функция») (q : «Постусловие») : Bool :=
  match q.«выражение» with
  | .«двучлен» op (.«форма» n [.«лит» iv, .«имя» y]) r =>
    decide (op = "eq" ∧ n = "элемент" ∧ y = q.«связка») &&
      !(«свободные» r).contains q.«связка» && «себеРавное» g.«параметры» r &&
      match «индекс?» iv with
      | some k =>
        decide (1 ≤ k) &&
          match «элементВыр» k.toNat g.«тело» with
          | some x => «тотЖе» r x
          | none => false
      | none => false
  | _ => false

def «принятьЭлемент» (P : «Программа») (f : String) (i : Nat) : Bool :=
  match «функцияПрограммы» P f with
  | none => false
  | some g =>
    match g.«постусловия»[i]? with
    | none => false
    | some q => «элементНаМесте?» g q

theorem «элемент-на-месте-верно» (P : «Программа») (g : «Функция») (q : «Постусловие»)
    (h : «элементНаМесте?» g q = true) (vs : List «Зн») (hs : ∀ u ∈ vs, «равны» u u = true) (m m' : Nat)
    (v w : «Зн») (hb : «выч» P m («привязать» g.«параметры» vs) g.«тело» = .ok v)
    (hq : «выч» P m' ((q.«связка», v) :: «привязать» g.«параметры» vs) q.«выражение» = .ok w) :
    w = .«признак» true := by
  unfold «элементНаМесте?» at h
  split at h
  · rename_i op n iv y r he
    simp only [Bool.and_eq_true, decide_eq_true_eq, Bool.not_eq_true'] at h
    obtain ⟨⟨⟨⟨rfl, rfl, rfl⟩, hfree⟩, hself⟩, hplace⟩ := h
    split at hplace
    · rename_i k hidx
      simp only [Bool.and_eq_true, decide_eq_true_eq] at hplace
      obtain ⟨hk1, hx⟩ := hplace
      split at hx
      · rename_i x hel
        have hrx := «тотЖе-верно» _ _ hx
        obtain ⟨l, u, m0, rfl, hu, hxu⟩ := «элемент-верно» P _ k.toNat g.«тело» x hel m v hb
        rw [he] at hq
        match m', hq with
        | 0, hq => simp [«выч»] at hq
        | a + 1, hq =>
          simp only [«выч», «шаг»] at hq
          cases hX : «выч» P a ((q.«связка», .«список» l) :: «привязать» g.«параметры» vs)
              (.«форма» "элемент" [.«лит» iv, .«имя» q.«связка»]) with
          | error c => rw [hX] at hq; cases hq
          | ok X =>
            rw [hX] at hq
            cases hY : «выч» P a ((q.«связка», .«список» l) :: «привязать» g.«параметры» vs) r with
            | error c => rw [hY] at hq; cases hq
            | ok Y =>
              rw [hY] at hq
              have hXu : X = u := by
                match a, hX with
                | 0, hX => simp [«выч»] at hX
                | b + 1, hX =>
                  simp only [«выч», «шаг», «вычВсе»] at hX
                  cases h1 : «выч» P b ((q.«связка», .«список» l) :: «привязать» g.«параметры» vs) (.«лит» iv) with
                  | error c => rw [h1] at hX; cases hX
                  | ok i1 =>
                    rw [h1] at hX
                    cases h2 : «выч» P b ((q.«связка», .«список» l) :: «привязать» g.«параметры» vs)
                        (.«имя» q.«связка») with
                    | error c => rw [h2] at hX; cases hX
                    | ok i2 =>
                      rw [h2] at hX
                      have e1 := «лит-значение» P _ iv b i1 h1
                      have e2 := «имя-значение» P b _ _ i2 h2
                      simp only [«найти», ↓reduceIte, Option.some.injEq] at e2
                      subst e1
                      subst e2
                      have hX' : «форма» "элемент" [i1, .«список» l] = .ok X := hX
                      have hlen : k.toNat - 1 < l.length := by
                        cases hg : l[k.toNat - 1]? with
                        | none => rw [hg] at hu; cases hu
                        | some z => exact (List.getElem?_eq_some_iff.mp hg).1
                      have hle : k ≤ (l.length : Int) := by omega
                      simp [«форма», hidx, hk1, hle] at hX'
                      rw [← hX']
                      simp [hu]
              have hYu : Y = u := by
                rw [«без-связки» P a r q.«связка» _ hfree, hrx] at hY
                have h1 := «топливо-моно» P (Nat.le_max_left a m0) _ _ hY (by intro c; cases c)
                have h2 := «топливо-моно» P (Nat.le_max_right a m0) _ _ hxu (by intro c; cases c)
                rw [h1] at h2
                cases h2
                rfl
              have huu : «равны» u u = true := by
                rw [← hrx] at hxu
                exact «себеРавное-верно» P g.«параметры» _
                  (fun z _ t hz => hs t («привязанное-из-доводов» _ _ z t hz)) m0 r u hself hxu
              rw [hXu, hYu] at hq
              have hq' : «двучлен» "eq" u u = .ok w := hq
              simp only [«двучлен», ↓reduceIte, Except.ok.injEq] at hq'
              rw [← hq', huu]
      · cases hx
    · cases hplace
  · cases h

/-- Постусловие «элемент на выписанном месте равен стоящему там выражению» верно на всяких доводах,
равных себе. -/
theorem «элемент-на-месте» (P : «Программа») (f : String) (i : Nat) (h : «принятьЭлемент» P f i = true) :
    ∃ g q, «функцияПрограммы» P f = some g ∧ g.«постусловия»[i]? = some q ∧
      ∀ vs, (∀ u ∈ vs, «равны» u u = true) → ∀ m m' v w,
        «выч» P m («привязать» g.«параметры» vs) g.«тело» = .ok v →
        «выч» P m' ((q.«связка», v) :: «привязать» g.«параметры» vs) q.«выражение» = .ok w →
        w = .«признак» true := by
  unfold «принятьЭлемент» at h
  cases hg : «функцияПрограммы» P f with
  | none => simp [hg] at h
  | some g =>
    simp only [hg] at h
    cases hq : g.«постусловия»[i]? with
    | none => simp [hq] at h
    | some q =>
      simp only [hq] at h
      exact ⟨g, q, rfl, hq, fun vs hs m m' v w hb hw => «элемент-на-месте-верно» P g q h vs hs m m' v w hb hw⟩

namespace «ПробыЭлемента»

def «ч» (k : Nat) : «Выр» := .«лит» (.«число» («изЦелого» k))

def «пост» (k : Nat) (r : «Выр») : «Постусловие» :=
  { «связка» := "результат", «код» := "FLANG_PROPERTY",
    «выражение» := .«двучлен» "eq" (.«форма» "элемент" [«ч» k, .«имя» "результат"]) r }

def «ф» (ps : List String) (b : «Выр») (q : «Постусловие») : «Функция» :=
  { «имя» := "Ф", «параметры» := ps, «тело» := b, «постусловия» := [q] }

def «приписать» (x l : «Выр») : «Выр» := .«форма» "приписать" [x, l]

def «двое» : «Выр» := .«список» [.«имя» "первый", .«имя» "второй"]

#guard «принятьЭлемент» [«ф» ["первый", "элементы"] («приписать» (.«имя» "первый") (.«имя» "элементы"))
  («пост» 1 (.«имя» "первый"))] "Ф" 0
#guard «принятьЭлемент» [«ф» ["первый", "второй", "элементы"]
  («приписать» (.«имя» "первый") («приписать» (.«имя» "второй") (.«имя» "элементы"))) («пост» 2 (.«имя» "второй"))] "Ф" 0
#guard «принятьЭлемент» [«ф» ["первый", "второй"] «двое» («пост» 2 (.«имя» "второй"))] "Ф" 0
#guard «принятьЭлемент» [«ф» ["голова", "первый", "второй"] («приписать» (.«имя» "голова") «двое»)
  («пост» 2 (.«имя» "первый"))] "Ф" 0
#guard !«принятьЭлемент» [«ф» ["голова", "первый", "второй"] («приписать» (.«имя» "голова") «двое»)
  («пост» 2 (.«имя» "второй"))] "Ф" 0
#guard !«принятьЭлемент» [«ф» ["первый", "второй"] «двое» («пост» 3 (.«имя» "второй"))] "Ф" 0
#guard !«принятьЭлемент» [«ф» ["первый", "второй"] «двое» («пост» 0 (.«имя» "первый"))] "Ф" 0
#guard !«принятьЭлемент» [«ф» ["первый", "элементы"] («приписать» (.«имя» "первый") (.«имя» "элементы"))
  («пост» 2 (.«имя» "первый"))] "Ф" 0
#guard !«принятьЭлемент» [«ф» ["первый", "элементы"] (.«форма» "добавить" [.«имя» "первый", .«имя» "элементы"])
  («пост» 1 (.«имя» "первый"))] "Ф" 0
#guard !«принятьЭлемент» [«ф» ["первый"] (.«список» [.«список» [.«имя» "первый"]])
  («пост» 1 (.«список» [.«имя» "первый"]))] "Ф" 0

end «ПробыЭлемента»

theorem «индекс-целого» (n : Nat) (h : n ≤ 2 ^ 53) : «индекс?» (.«число» («изЦелого» n)) = some (n : Int) := by
  rw [«изЦелого-нат» n h]
  simp [«индекс?», «целое64?», «вЕдиницах», Nat.mul_div_cancel _ _root_.«шаг-полож»]

theorem «элемент-последний» (L : List «Зн») (vx : «Зн») (h : L.length + 1 ≤ 2 ^ 53) :
    «форма» "элемент" [.«число» («изЦелого» ((L.length + 1 : Nat) : Int)), .«список» (L ++ [vx])] = .ok vx := by
  have hi := «индекс-целого» (L.length + 1) h
  simp only [«форма»]
  rw [hi]
  simp
  intro hc
  omega

/-- Номер последнего места списка, дописанного к доводу `p`: `длина y`, где `y` — сам результат, либо
`(длина p) плюс 1`. -/
def «последнееМесто?» (y p : String) : «Выр» → Bool
  | .«форма» n [.«имя» z] => decide (n = "длина" ∧ z = y)
  | .«двучлен» op (.«форма» n [.«имя» z]) (.«лит» (.«число» d)) =>
    decide (op = "add" ∧ n = "длина" ∧ z = p) && «литНат?» d == some 1
  | _ => false

theorem «последнее-место-верно» (P : «Программа») (ρ : «Среда») (y p : String) (L : List «Зн») (vx : «Зн»)
    (hy : «найти» y ρ = some (.«список» (L ++ [vx]))) (hp : «найти» p ρ = some (.«список» L))
    (hL : L.length + 1 ≤ 2 ^ 53) (idx : «Выр») (h : «последнееМесто?» y p idx = true) (a : Nat) (iv : «Зн»)
    (hv : «выч» P a ρ idx = .ok iv) : iv = .«число» («изЦелого» ((L.length + 1 : Nat) : Int)) := by
  unfold «последнееМесто?» at h
  split at h
  · rename_i n z
    simp only [decide_eq_true_eq] at h
    obtain ⟨rfl, rfl⟩ := h
    obtain ⟨u, k, hu, hk, rfl⟩ := «длина-имени» P ρ _ a iv hv
    rw [hy] at hu
    cases hu
    simp only [«длинаЗн», List.length_append, List.length_cons, List.length_nil, Option.some.injEq] at hk
    rw [← hk]
  · rename_i op n z d
    simp only [Bool.and_eq_true, decide_eq_true_eq, beq_iff_eq] at h
    obtain ⟨⟨rfl, rfl, rfl⟩, hd⟩ := h
    obtain ⟨hd1, _⟩ := «литНат-верно» hd
    match a, hv with
    | 0, hv => simp [«выч»] at hv
    | b + 1, hv =>
      simp only [«выч», «шаг»] at hv
      cases h1 : «выч» P b ρ (.«форма» "длина" [.«имя» z]) with
      | error c => rw [h1] at hv; cases hv
      | ok x1 =>
        rw [h1] at hv
        cases h2 : «выч» P b ρ (.«лит» (.«число» d)) with
        | error c => rw [h2] at hv; cases hv
        | ok x2 =>
          rw [h2] at hv
          obtain ⟨u, k, hu, hk, rfl⟩ := «длина-имени» P ρ _ b x1 h1
          rw [hp] at hu
          cases hu
          simp only [«длинаЗн», Option.some.injEq] at hk
          subst hk
          have e2 := «лит-значение» P ρ _ b x2 h2
          subst e2
          rw [hd1] at hv
          have hv' : «двучлен» "add" (.«число» («изЦелого» L.length)) (.«число» («изЦелого» (1 : Nat))) = .ok iv := hv
          rw [«сложение-чисел» L.length 1 hL] at hv'
          cases hv'
          rfl
  · cases h

/-- Постусловие `(элемент К в результат) равен r`, где тело дописывает `r` к доводу-списку, а К —
номер последнего места: `длина результат` либо `(длина довода) плюс 1`. -/
def «последнийНаМесте?» (g : «Функция») (q : «Постусловие») : Bool :=
  match q.«выражение», g.«тело» with
  | .«двучлен» op (.«форма» n [idx, .«имя» y]) r, .«форма» n' [x, .«имя» p] =>
    decide (op = "eq" ∧ n = "элемент" ∧ y = q.«связка» ∧ n' = "добавить" ∧ p ≠ q.«связка») &&
      «последнееМесто?» q.«связка» p idx && «тотЖе» r x && !(«свободные» r).contains q.«связка» &&
      «себеРавное» g.«параметры» r
  | _, _ => false

def «принятьПоследний» (P : «Программа») (f : String) (i : Nat) : Bool :=
  match «функцияПрограммы» P f with
  | none => false
  | some g =>
    match g.«постусловия»[i]? with
    | none => false
    | some q => «последнийНаМесте?» g q

theorem «последний-на-месте-верно» (P : «Программа») (g : «Функция») (q : «Постусловие»)
    (h : «последнийНаМесте?» g q = true) (vs : List «Зн») (hs : ∀ u ∈ vs, «равны» u u = true)
    (hshort : «короткиеВсе» vs = true) (m m' : Nat) (v w : «Зн»)
    (hb : «выч» P m («привязать» g.«параметры» vs) g.«тело» = .ok v)
    (hq : «выч» P m' ((q.«связка», v) :: «привязать» g.«параметры» vs) q.«выражение» = .ok w) :
    w = .«признак» true := by
  unfold «последнийНаМесте?» at h
  split at h
  · rename_i op n idx y r n' x p he hbody
    simp only [Bool.and_eq_true, decide_eq_true_eq, Bool.not_eq_true'] at h
    obtain ⟨⟨⟨⟨⟨rfl, rfl, rfl, rfl, hne⟩, hidx⟩, hrx⟩, hfree⟩, hself⟩ := h
    have hrx' := «тотЖе-верно» _ _ hrx
    rw [hbody] at hb
    rw [he] at hq
    match m, hb with
    | 0, hb => simp [«выч»] at hb
    | j + 1, hb =>
      simp only [«выч», «шаг», «вычВсе»] at hb
      cases hx : «выч» P j («привязать» g.«параметры» vs) x with
      | error c => rw [hx] at hb; cases hb
      | ok vx =>
        rw [hx] at hb
        cases hpv : «выч» P j («привязать» g.«параметры» vs) (.«имя» p) with
        | error c => rw [hpv] at hb; cases hb
        | ok vp =>
          rw [hpv] at hb
          have hp := «имя-значение» P j _ p vp hpv
          have hb' : «форма» "добавить" [vx, vp] = .ok v := hb
          cases vp with
          | «список» L =>
            simp [«форма»] at hb'
            subst hb'
            have hLs : L.length < «предел48» :=
              «короткое-длина» («привязать-коротка» g.«параметры» vs hshort p _ hp) rfl
            have hL : L.length + 1 ≤ 2 ^ 53 := by
              rw [«предел48-число»] at hLs
              omega
            have hne' : ¬ q.«связка» = p := fun hc => hne hc.symm
            have hp' : «найти» p ((q.«связка», .«список» (L ++ [vx])) :: «привязать» g.«параметры» vs) =
                some (.«список» L) := by
              simp only [«найти», hne', ↓reduceIte]
              exact hp
            match m', hq with
            | 0, hq => simp [«выч»] at hq
            | a + 1, hq =>
              simp only [«выч», «шаг»] at hq
              cases hX : «выч» P a ((q.«связка», .«список» (L ++ [vx])) :: «привязать» g.«параметры» vs)
                  (.«форма» "элемент" [idx, .«имя» q.«связка»]) with
              | error c => rw [hX] at hq; cases hq
              | ok X =>
                rw [hX] at hq
                cases hY : «выч» P a ((q.«связка», .«список» (L ++ [vx])) :: «привязать» g.«параметры» vs) r with
                | error c => rw [hY] at hq; cases hq
                | ok Y =>
                  rw [hY] at hq
                  have hXv : X = vx := by
                    match a, hX with
                    | 0, hX => simp [«выч»] at hX
                    | b + 1, hX =>
                      simp only [«выч», «шаг», «вычВсе»] at hX
                      cases h1 : «выч» P b ((q.«связка», .«список» (L ++ [vx])) :: «привязать» g.«параметры» vs)
                          idx with
                      | error c => rw [h1] at hX; cases hX
                      | ok i1 =>
                        rw [h1] at hX
                        cases h2 : «выч» P b ((q.«связка», .«список» (L ++ [vx])) :: «привязать» g.«параметры» vs)
                            (.«имя» q.«связка») with
                        | error c => rw [h2] at hX; cases hX
                        | ok i2 =>
                          rw [h2] at hX
                          have e2 := «имя-значение» P b _ _ i2 h2
                          simp only [«найти», ↓reduceIte, Option.some.injEq] at e2
                          subst e2
                          have e1 := «последнее-место-верно» P _ q.«связка» p L vx
                            (by simp only [«найти», ↓reduceIte]) hp' hL idx hidx b i1 h1
                          have hX' : «форма» "элемент" [i1, .«список» (L ++ [vx])] = .ok X := hX
                          rw [e1, «элемент-последний» L vx hL] at hX'
                          cases hX'
                          rfl
                  rw [«без-связки» P a r q.«связка» _ hfree] at hY
                  have hYY : «равны» Y Y = true :=
                    «себеРавное-верно» P g.«параметры» _
                      (fun z _ t hz => hs t («привязанное-из-доводов» _ _ z t hz)) a r Y hself hY
                  have hYv : Y = vx := by
                    rw [hrx'] at hY
                    have h1 := «топливо-моно» P (Nat.le_max_left a j) _ _ hY (by intro c; cases c)
                    have h2 := «топливо-моно» P (Nat.le_max_right a j) _ _ hx (by intro c; cases c)
                    rw [h1] at h2
                    cases h2
                    rfl
                  rw [hXv, ← hYv] at hq
                  have hq' : «двучлен» "eq" Y Y = .ok w := hq
                  simp only [«двучлен», ↓reduceIte, Except.ok.injEq] at hq'
                  rw [← hq', hYY]
          | _ => simp [«форма», «беда»] at hb'
  · cases h

/-- Постусловие «последний элемент дописанного списка равен дописанному» верно на всяких доводах,
равных себе и коротких (длина меньше 2⁴⁸): на них номер последнего места считается точно. -/
theorem «последний-на-месте» (P : «Программа») (f : String) (i : Nat) (h : «принятьПоследний» P f i = true) :
    ∃ g q, «функцияПрограммы» P f = some g ∧ g.«постусловия»[i]? = some q ∧
      ∀ vs, (∀ u ∈ vs, «равны» u u = true) → «короткиеВсе» vs = true → ∀ m m' v w,
        «выч» P m («привязать» g.«параметры» vs) g.«тело» = .ok v →
        «выч» P m' ((q.«связка», v) :: «привязать» g.«параметры» vs) q.«выражение» = .ok w →
        w = .«признак» true := by
  unfold «принятьПоследний» at h
  cases hg : «функцияПрограммы» P f with
  | none => simp [hg] at h
  | some g =>
    simp only [hg] at h
    cases hq : g.«постусловия»[i]? with
    | none => simp [hq] at h
    | some q =>
      simp only [hq] at h
      exact ⟨g, q, rfl, hq, fun vs hs hsh m m' v w hb hw =>
        «последний-на-месте-верно» P g q h vs hs hsh m m' v w hb hw⟩

namespace «ПробыПоследнего»

def «один» : «Выр» := .«лит» (.«число» («изЦелого» 1))

def «длина» (x : String) : «Выр» := .«форма» "длина" [.«имя» x]

def «пост» (idx r : «Выр») : «Постусловие» :=
  { «связка» := "результат", «код» := "FLANG_PROPERTY",
    «выражение» := .«двучлен» "eq" (.«форма» "элемент" [idx, .«имя» "результат"]) r }

def «ф» (b : «Выр») (q : «Постусловие») : «Функция» :=
  { «имя» := "Ф", «параметры» := ["последний", "элементы"], «тело» := b, «постусловия» := [q] }

def «дописать» : «Выр» := .«форма» "добавить" [.«имя» "последний", .«имя» "элементы"]

def «заПрежними» : «Выр» := .«двучлен» "add" («длина» "элементы") «один»

#guard «принятьПоследний» [«ф» «дописать» («пост» («длина» "результат") (.«имя» "последний"))] "Ф" 0
#guard «принятьПоследний» [«ф» «дописать» («пост» «заПрежними» (.«имя» "последний"))] "Ф" 0
#guard !«принятьПоследний» [«ф» «дописать» («пост» («длина» "элементы") (.«имя» "последний"))] "Ф" 0
#guard !«принятьПоследний» [«ф» «дописать» («пост» «один» (.«имя» "последний"))] "Ф" 0
#guard !«принятьПоследний» [«ф» «дописать»
  («пост» (.«двучлен» "add" («длина» "элементы") (.«лит» (.«число» («изЦелого» 2)))) (.«имя» "последний"))] "Ф" 0
#guard !«принятьПоследний» [«ф» (.«форма» "приписать" [.«имя» "последний", .«имя» "элементы"])
  («пост» («длина» "результат") (.«имя» "последний"))] "Ф" 0
#guard !«принятьПоследний» [«ф» «дописать» («пост» («длина» "результат") (.«имя» "элементы"))] "Ф" 0

end «ПробыПоследнего»

end «Эталон»
