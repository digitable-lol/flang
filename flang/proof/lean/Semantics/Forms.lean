import Semantics.Lengths

namespace «Эталон»

/- Two calls to length on the same argument produce equal values even when
   the length exceeds the exact integer range of binary64. No arithmetic on
   lengths is needed. The index must still refer to the same binding. -/
def «доводДлины?» (F : «Записи») : «Терм» → Option «Терм»
  | .«рез» k =>
    match «запись?» k F with
    | some (false, "длина", [x]) => some x
    | _ => none
  | _ => none

theorem «довод-длины-верен» {P : «Программа»} {M : Nat} {σ : «Среда»} {res : «Итоги»} {F : «Записи»}
    (hF : «ВерныФормы» P M σ res F) {t x : «Терм»} (h : «доводДлины?» F t = some x) :
    ∃ vs v, «значВсех» σ res [x] = .ok vs ∧ «форма» "длина" vs = .ok v ∧ «значТерм» σ res t = .ok v := by
  cases t with
  | «рез» k =>
    simp only [«доводДлины?»] at h
    split at h
    · rename_i arg hk
      cases h
      obtain ⟨vs, v, hvs, hv, hf⟩ := hF k false "длина" [x] («запись-член» hk)
      exact ⟨vs, v, hvs, hf, by simp only [«значТерм», hv]⟩
    · cases h
  | _ => simp [«доводДлины?»] at h

def «однаДлина?» (s : «ПутьД») : «Терм» → Bool
  | .«двучлен» "eq" a b =>
    match «доводДлины?» s.«формы» a, «доводДлины?» s.«формы» b with
    | some x, some y => «равноТерм» x y
    | _, _ => false
  | _ => false

theorem «одна-длина-верно» {P : «Программа»} {M : Nat} {σ : «Среда»} {res : «Итоги»} {s : «ПутьД»}
    (hF : «ВерныФормы» P M σ res s.«формы») {t : «Терм»} (h : «однаДлина?» s t = true) :
    «значТерм» σ res t = .ok (.«признак» true) := by
  unfold «однаДлина?» at h
  split at h
  · rename_i a b
    split at h
    · rename_i x y hx hy
      have he := «равноТерм-верно» _ _ h
      subst y
      obtain ⟨vs, u, hv, hu, ha⟩ := «довод-длины-верен» hF hx
      obtain ⟨ws, v, hw, hv', hb⟩ := «довод-длины-верен» hF hy
      rw [hv] at hw
      cases hw
      rw [hu] at hv'
      cases hv'
      have hflat : «плоское» u = true := by
        cases vs with
        | nil => simp [«форма», «беда»] at hu
        | cons z zs =>
          cases zs with
          | nil =>
            obtain ⟨n, _, heq⟩ := «форма-длина-обратно» z u hu
            rw [heq]
            rfl
          | cons z' zs => simp [«форма», «беда»] at hu
      simp only [«значТерм», ha, hb, bind, Except.bind, «двучлен», ↓reduceIte, «равны-плоское» u hflat]
    · cases h
  · cases h


/-- Prefix evidence only uses empty text or the left operand of a
    concatenation. Matching the two terms is essential under rebinding. -/
def «началоТерма?» (a b : «Терм») : Bool :=
  «равноТерм» b (.«знач» (.«строка» "")) ||
  match a with
  | .«двучлен» "concat" x _ => «равноТерм» b x
  | _ => false

theorem «начало-терма-верно» (σ : «Среда») (res : «Итоги») (a b : «Терм») (va vb w : «Зн»)
    (h : «началоТерма?» a b = true) (ha : «значТерм» σ res a = .ok va) (hb : «значТерм» σ res b = .ok vb)
    (hw : «форма» "начинается с" [va, vb] = .ok w) : w = .«признак» true := by
  simp only [«началоТерма?», Bool.or_eq_true] at h
  rcases h with h | h
  · have he := «равноТерм-верно» _ _ h
    subst b
    simp only [«значТерм», Except.ok.injEq] at hb
    subst vb
    cases va with
    | «строка» s =>
      have hp : s.startsWith "" = true := by rw [String.startsWith_string_iff]; simp
      simp [«форма», hp] at hw
      exact hw.symm
    | _ => simp [«форма», «беда»] at hw
  · split at h
    · rename_i x y
      have he := «равноТерм-верно» _ _ h
      subst b
      simp only [«значТерм», hb, bind, Except.bind] at ha
      cases hy : «значТерм» σ res y with
      | error e => rw [hy] at ha; cases ha
      | ok vy =>
        rw [hy] at ha
        change «двучлен» "concat" vb vy = .ok va at ha
        cases vb with
        | «строка» p =>
          cases vy with
          | «строка» t =>
            simp [«двучлен»] at ha
            subst va
            have hp : (p ++ t).startsWith p = true := by
              rw [String.startsWith_string_iff, String.toList_append]
              exact List.prefix_append _ _
            simp [«форма», hp] at hw
            exact hw.symm
          | _ => simp [«двучлен», «беда»] at ha
        | _ => simp [«двучлен», «беда»] at ha
    · cases h

def «сохраненоНачало?» (s : «ПутьД») : «Терм» → Bool
  | .«рез» k =>
    match «запись?» k s.«формы» with
    | some (false, "начинается с", [a, b]) => «началоТерма?» a b
    | _ => false
  | _ => false

theorem «сохранено-начало-верно» {P : «Программа»} {M : Nat} {σ : «Среда»} {res : «Итоги»} {s : «ПутьД»}
    (hF : «ВерныФормы» P M σ res s.«формы») {t : «Терм»} (h : «сохраненоНачало?» s t = true) :
    «значТерм» σ res t = .ok (.«признак» true) := by
  cases t with
  | «рез» k =>
    simp only [«сохраненоНачало?»] at h
    split at h
    · rename_i a b hk
      obtain ⟨vs, w, hvs, hw, hf⟩ := hF k false "начинается с" [a, b] («запись-член» hk)
      obtain ⟨va, vb, rfl, ha, hb⟩ := «значВсех-два» σ res a b vs hvs
      rw [«начало-терма-верно» σ res a b va vb w h ha hb hf] at hw
      simp only [«значТерм», hw]
    · cases h
  | _ => simp [«сохраненоНачало?»] at h

/-- Only facts from this branch may discharge an implication. Binding a new
    result invalidates any evidence that referred to its old slot. -/
def «допустить» (s : «ПутьД») (c : «Терм») (b : Bool) : «ПутьД» :=
  ⟨{ s.«п» with «факты» := (c, b) :: s.«п».«факты» }, s.«формы»⟩

def «наПутиФормы» : «ПутьД» → «Дерево» → Bool
  | s, .«лист» t => «решено» s.«п».«факты» t == some true || «однаДлина?» s t || «сохраненоНачало?» s t
  | s, .«если» c a b =>
    («решено» s.«п».«факты» c == some false || «наПутиФормы» («допустить» s c true) a) &&
    («решено» s.«п».«факты» c == some true || «наПутиФормы» («допустить» s c false) b)
  | s, .«форма» f ts k rest =>
    «наПутиФормы» ⟨«сдвинуть» k s.«п», «записать» k false f ts («сдвинутьФ» k s.«формы»)⟩ rest
  | s, .«свёртка» _ _ _ k rest =>
    «наПутиФормы» ⟨«сдвинуть» k s.«п», «сдвинутьФ» k s.«формы»⟩ rest
  | _, _ => false

theorem «на-пути-формы-верно» (P : «Программа») (M : Nat) (σ : «Среда») :
    ∀ (d : «Дерево») (s : «ПутьД») (res : «Итоги») (u : «Зн»),
      «ВерныйПуть» P M σ res s.«п» → «ВерныФормы» P M σ res s.«формы» →
      «наПутиФормы» s d = true → «значДерева» P M σ res d = .ok u → u = .«признак» true
  | .«лист» t, s, res, u, hs, hF, h, hv => by
    simp only [«значДерева»] at hv
    simp only [«наПутиФормы», Bool.or_eq_true, beq_iff_eq] at h
    have hc : «значТерм» σ res t = .ok (.«признак» true) := by
      rcases h with (h | h) | h
      · exact «решено-верно» hs.1 h
      · exact «одна-длина-верно» hF h
      · exact «сохранено-начало-верно» hF h
    rw [hv] at hc
    exact Except.ok.inj hc
  | .«если» c a b, s, res, u, hs, hF, h, hv => by
    simp only [«наПутиФормы», Bool.and_eq_true, Bool.or_eq_true, beq_iff_eq] at h
    simp only [«значДерева»] at hv
    cases hc : «значТерм» σ res c with
    | error e => rw [hc] at hv; cases hv
    | ok v =>
      rw [hc] at hv
      simp only [bind, Except.bind] at hv
      cases v with
      | «признак» t =>
        cases t with
        | true =>
          rcases h.1 with h | h
          · have := «решено-верно» hs.1 h; rw [hc] at this; cases this
          · exact «на-пути-формы-верно» P M σ a («допустить» s c true) res u
              ⟨«верны-добавить» hs.1 hc, hs.2⟩ hF h hv
        | false =>
          rcases h.2 with h | h
          · have := «решено-верно» hs.1 h; rw [hc] at this; cases this
          · exact «на-пути-формы-верно» P M σ b («допустить» s c false) res u
              ⟨«верны-добавить» hs.1 hc, hs.2⟩ hF h hv
      | _ => simp [«беда»] at hv
  | .«форма» f ts k rest, s, res, u, hs, hF, h, hv => by
    simp only [«значДерева»] at hv
    cases hvs : «значВсех» σ res ts with
    | error e => rw [hvs] at hv; cases hv
    | ok vs =>
      rw [hvs] at hv
      simp only [bind, Except.bind] at hv
      cases hw : «форма» f vs with
      | error e => rw [hw] at hv; cases hv
      | ok w =>
        rw [hw] at hv
        simp only [«наПутиФормы»] at h
        exact «на-пути-формы-верно» P M σ rest _ ((k, w) :: res) u («сдвинуть-верно» hs k w)
          («записать-верно» («сдвинутьФ-верно» hF k w) false f ts vs hvs hw) h hv
  | .«свёртка» l i step k rest, s, res, u, hs, hF, h, hv => by
    simp only [«значДерева»] at hv
    cases hl : «значТерм» σ res l with
    | error e => rw [hl] at hv; cases hv
    | ok lv =>
      rw [hl] at hv
      simp only [bind, Except.bind] at hv
      cases hi : «значТерм» σ res i with
      | error e => rw [hi] at hv; cases hv
      | ok iv =>
        rw [hi] at hv
        cases lv with
        | «список» xs =>
          simp only at hv
          cases hw : «свернутьДерево» P M σ res step k xs iv with
          | error e => rw [hw] at hv; cases hv
          | ok w =>
            rw [hw] at hv
            simp only [«наПутиФормы»] at h
            exact «на-пути-формы-верно» P M σ rest _ ((k, w) :: res) u («сдвинуть-верно» hs k w)
              («сдвинутьФ-верно» hF k w) h hv
        | _ => simp [«беда»] at hv
  | .«вызов» .., _, _, _, _, _, h, _ => by simp [«наПутиФормы»] at h
  | .«отказ» .., _, _, _, _, _, h, _ => by simp [«наПутиФормы»] at h
  | .«отбор» .., _, _, _, _, _, h, _ => by simp [«наПутиФормы»] at h
  | .«отображение» .., _, _, _, _, _, h, _ => by simp [«наПутиФормы»] at h

def «цельСФормой?» (g : «Функция») (q : «Постусловие») : Bool :=
  match «деревоЦели» g q with
  | none => false
  | some d => «наПутиФормы» «путьДПуст» d

theorem «цель-с-формой-верна» (P : «Программа») (g : «Функция») (q : «Постусловие»)
    (h : «цельСФормой?» g q = true) (vs : List «Зн») (hl : g.«параметры».length = vs.length)
    (m m' : Nat) (v w : «Зн»)
    (hb : «выч» P m («привязать» g.«параметры» vs) g.«тело» = .ok v)
    (hq : «выч» P m' ((q.«связка», v) :: «привязать» g.«параметры» vs) q.«выражение» = .ok w) :
    w = .«признак» true := by
  let σ := «привязать» g.«параметры» vs
  unfold «цельСФормой?» at h
  split at h
  · cases h
  · rename_i d hd
    refine «на-пути-формы-верно» P (max m m') σ d «путьДПуст» [] w («путьПуст-верен» P _ σ []) ?_ h ?_
    · intro k c f ts hm
      simp [«путьДПуст»] at hm
    · refine «деревоЦели-значение» P g q vs hl m m' v w hb hq _ ?_ ?_ d hd
      · intro t n1 d' res' hd' _ _ _ d0 hd0 hv0
        rw [hd'] at hd0
        cases hd0
        exact hv0
      · intro t n1 d' hd'
        exact ⟨d', hd'⟩

/-- Prove every clause of the function, using the name and line from the
    checked record. A claim about another function cannot supply evidence. -/
def «принятьФормуНаПути» (P : «Программа») («строки» : List String) (f «имя» : String) («строка» : Nat) : Bool :=
  match «функцияПрограммы» P f with
  | none => false
  | some g =>
    decide («хозяинСтроки» «строки» «строка» = some f) &&
      («строкаИсходника» «строки» «строка»).trimAscii.toString.startsWith ("обеспечивает «" ++ «имя» ++ "» ") &&
      !g.«постусловия».isEmpty && g.«постусловия».all («цельСФормой?» g)

theorem «форма-на-пути-верна» (P : «Программа») («строки» : List String) (f «имя» : String) («строка» : Nat)
    (h : «принятьФормуНаПути» P «строки» f «имя» «строка» = true) :
    ∃ g, «функцияПрограммы» P f = some g ∧ «хозяинСтроки» «строки» «строка» = some f ∧
      («строкаИсходника» «строки» «строка»).trimAscii.toString.startsWith ("обеспечивает «" ++ «имя» ++ "» ") = true ∧
      g.«постусловия» ≠ [] ∧
      ∀ q ∈ g.«постусловия», ∀ vs, g.«параметры».length = vs.length → ∀ m m' v w,
        «выч» P m («привязать» g.«параметры» vs) g.«тело» = .ok v →
        «выч» P m' ((q.«связка», v) :: «привязать» g.«параметры» vs) q.«выражение» = .ok w →
        w = .«признак» true := by
  unfold «принятьФормуНаПути» at h
  split at h
  · cases h
  · rename_i g hg
    simp only [Bool.and_eq_true, decide_eq_true_eq, List.all_eq_true, Bool.not_eq_true', List.isEmpty_eq_false_iff] at h
    obtain ⟨⟨⟨hown, hline⟩, hne⟩, hall⟩ := h
    exact ⟨g, hg, hown, hline, hne, fun q hq => «цель-с-формой-верна» P g q (hall q hq)⟩

namespace «ПробыФормыНаПути»

def «длина» (x : String) : «Выр» := .«форма» "длина" [.«имя» x]
def «условие» : «Выр» := .«имя» "положителен"
def «цель» (x : String) : «Постусловие» :=
  { «связка» := "результат", «код» := "FLANG_PROPERTY",
    «выражение» := .«если» «условие» (.«двучлен» "eq" (.«имя» "результат") («длина» x)) (.«лит» (.«признак» true)) }

def «пример» (x : String) : «Функция» :=
  { «имя» := "Размер", «параметры» := ["положителен", "а", "б"],
    «тело» := .«если» «условие» («длина» "а") (.«лит» (.«число» («изЦелого» 0))),
    «постусловия» := [«цель» x] }

def «строки» := ["тотальная функция «Размер»", "  обеспечивает «проверка» если положителен"]

#guard «цельСФормой?» («пример» "а") («цель» "а")
#guard !«цельСФормой?» («пример» "а") («цель» "б")
#guard «принятьФормуНаПути» [«пример» "а"] «строки» "Размер" "проверка" 2
#guard !«принятьФормуНаПути» [«пример» "б"] «строки» "Размер" "проверка" 2
#guard !«принятьФормуНаПути» [«пример» "а"] «строки» "Размер" "другая" 2
#guard !«принятьФормуНаПути» [«пример» "а"] «строки» "Размер" "проверка" 1
#guard !«принятьФормуНаПути» [«пример» "а"] «строки» "Другая" "проверка" 2


def «приставка» (x : String) : «Постусловие» :=
  { «связка» := "результат", «код» := "FLANG_PROPERTY",
    «выражение» := .«форма» "начинается с" [.«имя» "результат", .«имя» x] }

def «текст» (x : String) : «Функция» :=
  { «имя» := "Текст", «параметры» := ["а", "б", "условие"],
    «тело» := .«если» (.«имя» "условие") (.«двучлен» "concat" (.«имя» "а") (.«имя» "б"))
      (.«двучлен» "concat" (.«имя» x) (.«имя» "б")), «постусловия» := [«приставка» "а"] }

#guard «цельСФормой?» («текст» "а") («приставка» "а")
#guard !«цельСФормой?» («текст» "б") («приставка» "а")
#guard !«цельСФормой?» («текст» "а") («приставка» "б")
#guard !«цельСФормой?» («текст» "а") («приставка» "результат")
#guard «цельСФормой?» («текст» "б")
  { «приставка» "а" with «выражение» := .«форма» "начинается с" [.«имя» "результат", .«лит» (.«строка» "")] }
#guard !«цельСФормой?» («текст» "б")
  { «приставка» "а" with «выражение» := .«форма» "начинается с" [.«имя» "результат", .«лит» (.«строка» "я")] }

-- The previous use of slot 0 must not survive the second binding.
#guard !«наПутиФормы» «путьДПуст» (.«форма» "длина" [.«имя» "а"] 0
  (.«форма» "длина" [.«имя» "б"] 0 (.«форма» "длина" [.«имя» "а"] 1
    (.«лист» (.«двучлен» "eq" (.«рез» 0) (.«рез» 1))))))

end «ПробыФормыНаПути»
end «Эталон»
