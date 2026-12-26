import Semantics.Requirement
namespace «Эталон»
open «Д64»
namespace «Образ»

/- Plain values are supplied in declared parameter order. Each rule checks both
   the function body and the exact postcondition. The fuel offset covers nested
   tests. valid_at_any_fuel extends the conclusion to any successful runs. -/

/-- Compare the expression forms handled by the proofs. An unsupported node
    cannot produce a positive match even if both trees use that node. -/
def matchesExpr : «Выр» → «Выр» → Bool
  | .«имя» a, .«имя» b => decide (a = b)
  | .«лит» (.«число» x), .«лит» (.«число» y) => decide (x = y)
  | .«лит» (.«строка» x), .«лит» (.«строка» y) => decide (x = y)
  | .«лит» (.«признак» x), .«лит» (.«признак» y) => decide (x = y)
  | .«двучлен» p a b, .«двучлен» q x y => decide (p = q) && matchesExpr a x && matchesExpr b y
  | .«если» a b c, .«если» x y z => matchesExpr a x && matchesExpr b y && matchesExpr c z
  | .«форма» p [a], .«форма» q [x] => decide (p = q) && matchesExpr a x
  | .«форма» p [a,b], .«форма» q [x,y] => decide (p = q) && matchesExpr a x && matchesExpr b y
  | .«список» [], .«список» [] => true
  | .«список» [a,b], .«список» [x,y] => matchesExpr a x && matchesExpr b y
  | .«свёртка» a b n m c, .«свёртка» x y u v z =>
    decide (n = u ∧ m = v) && matchesExpr a x && matchesExpr b y && matchesExpr c z
  | .«применить» a [b], .«применить» x [y] => matchesExpr a x && matchesExpr b y
  | _, _ => false

theorem same {a b : «Выр»} (h : matchesExpr a b = true) : a = b := by
  fun_induction matchesExpr a b
  all_goals try simp only [Bool.and_eq_true, decide_eq_true_eq] at h
  all_goals grind

def num (n : Nat) : «Выр» := .«лит» (.«число» («изЦелого» n))
def flag (b : Bool) : «Выр» := .«лит» (.«признак» b)
def square (x : String) : «Выр» := .«двучлен» "mul" (.«имя» x) (.«имя» x)
def guarded (x r : String) : «Выр» :=
  .«если» (.«если» (.«двучлен» "eq" (.«двучлен» "sub" (.«имя» x) (.«имя» x)) (num 0))
             (flag false) (flag true)) (flag true) (.«двучлен» "gte" (.«имя» r) (num 0))

theorem nonnegative (d : «Д64») :
    «неБольше64» («изЦелого» 0) («безМинусНуля» («умножить64» d d)) = true ∨
    «равен64» («минус64» d d) («изЦелого» 0) = false := by
  have hz : «изЦелого» 0 = .«кон» false 0 := by simpa using «изЦелого-нат» 0 (by decide)
  rw [hz]
  cases d with
  | «нечисло» => exact .inr (by decide)
  | «беск» s => left; simp [«умножить64», «безМинусНуля», «неБольше64»]
  | «кон» s v =>
    left
    simp only [«умножить64», «округлить»]
    split
    · simp [«безМинусНуля», «неБольше64», «вЕдиницах»]
    · split
      · simp [«безМинусНуля», «неБольше64»]
      · generalize «окрЕд» _ _ = n
        cases n <;> simp [«безМинусНуля», «неБольше64», «вЕдиницах»] <;> omega

private theorem eval (P : «Программа») (m : Nat) (ρ : «Среда») (e : «Выр») :
    «выч» P (m+1) ρ e = «шаг» P («выч» P m) ρ e := rfl


def valid (P : «Программа») (ρ : «Среда») (r : String) (b goal : «Выр») : Prop :=
  ∀ (k : Nat) (v : «Зн»), «выч» P (k+6) ρ b = .ok v →
    «выч» P (k+6) ((r,v) :: ρ) goal = .ok (.«признак» true)

def contains (x r : String) : «Выр» := .«форма» "содержит" [.«имя» r, .«имя» x]
def pair (x y : String) : «Выр» := .«список» [.«имя» x, .«имя» y]
def ordered (x y : String) : «Выр» :=
  .«если» (.«двучлен» "lt" (.«имя» x) (.«имя» y)) (pair x y) (pair y x)
def implies (x y : String) : «Выр» := .«если» (.«имя» x) (.«имя» y) (flag true)
def byOr (x y r : String) : «Выр» :=
  .«двучлен» "eq" (.«имя» r) (.«если» (.«если» (.«имя» x) (flag false) (flag true)) (flag true) (.«имя» y))
def size (x : String) : «Выр» := .«форма» "длина" [.«имя» x]
def positive (x : String) : «Выр» := .«двучлен» "gt" (size x) (num 0)
def impliesTrue (q : «Выр») (r : String) : «Выр» := .«если» q (.«имя» r) (flag true)

theorem square_ok (P : «Программа») (x r : String) (d : «Д64») (hx : r ≠ x) :
    valid P [(x,.«число» d)] r (square x) (guarded x r) := by
  intro k v hb
  simp [hx, square, guarded, flag, num, eval, «шаг», «найти»,
        bind, Except.bind, «двучлен», «дробь?», «точно?», «разряды?», «счёт64», «порядок64», «равны»] at hb ⊢
  subst v
  rcases nonnegative d with h | h
  · cases e : «равен64» («минус64» d d) («изЦелого» 0) <;> simp [h]
  · simp [h]

theorem pair_ok (P : «Программа») (x y r : String) (a b : «Д64») (hx : r ≠ x) (hy : x ≠ y) :
    valid P [(x,.«число» a),(y,.«число» b)] r (pair x y) (contains x r) := by
  intro k v hb
  simp [hx, hy, pair, contains, eval, «шаг», «найти»,
        bind, Except.bind, pure, Except.pure, «форма», «вычВсе»] at hb ⊢
  subst v
  simp [«равны», «равен64»]

theorem ordered_ok (P : «Программа») (x y r : String) (a b : «Д64») (hx : r ≠ x) (hy : x ≠ y) :
    valid P [(x,.«число» a),(y,.«число» b)] r (ordered x y) (contains x r) := by
  intro k v hb
  simp [hx, hy, pair, contains, ordered, eval, «шаг», «найти»,
        bind, Except.bind, pure, Except.pure, «двучлен»,
        «дробь?», «точно?», «разряды?», «порядок64», «форма», «вычВсе»] at hb ⊢
  cases hc : «меньше64» a b <;> simp [hc] at hb <;> subst v <;> simp [«равны», «равен64»]

theorem implies_ok (P : «Программа») (x y r : String) (a b : Bool) (hx : r ≠ x) (hy : r ≠ y) (hxy : x ≠ y) :
    valid P [(x,.«признак» a),(y,.«признак» b)] r (implies x y) (byOr x y r) := by
  intro k v hb
  simp [hx, hy, hxy, implies, byOr, flag, eval, «шаг», «найти», bind, Except.bind, «двучлен»] at hb ⊢
  cases a <;> simp at hb <;> subst v <;> simp [«равны»]

theorem positive_ok (P : «Программа») (x r : String) (s : String) (hx : r ≠ x) :
    valid P [(x,.«строка» s)] r (positive x) (impliesTrue (positive x) r) := by
  intro k v hb
  have hs : ∃ n, «форма» "длина" [.«строка» s] = .ok (.«число» n) := ⟨_,rfl⟩
  obtain ⟨n,hs⟩ := hs
  simp [hx, impliesTrue, positive, flag, size, num, eval, «шаг», «найти»,
        bind, Except.bind, pure, Except.pure, «двучлен», «дробь?», «точно?», «разряды?», «порядок64», hs, «вычВсе»] at hb ⊢
  subst v
  generalize «меньше64» _ _ = yes
  cases yes <;> rfl

def trueIf (c : «Выр») (r x : String) : «Выр» :=
  .«если» c (.«двучлен» "eq" (.«имя» r) (.«имя» x)) (flag true)

def guardExpr (x : String) (strong : Bool) : «Выр» :=
  if strong then .«двучлен» "lte" (num 1) (.«имя» x) else .«двучлен» "gt" (.«имя» x) (num 0)

theorem trueIf_ok (P : «Программа») (x r : String) (d : «Д64») (hx : r ≠ x)
    (strong : Bool) (other : «Выр») :
    valid P [(x,.«число» d)] r (.«если» (guardExpr x strong) (.«имя» x) other)
      (trueIf (guardExpr x strong) r x) := by
  intro k v hb
  have hc : ∃ b, «выч» P (k+5) [(x,.«число» d)] (guardExpr x strong) = .ok (.«признак» b) ∧
       «выч» P (k+5) [(r,v),(x,.«число» d)] (guardExpr x strong) = .ok (.«признак» b) := by
    cases strong <;> simp [guardExpr, num, hx, eval, «шаг», «найти», bind, Except.bind, «двучлен»,
      «дробь?», «точно?», «разряды?», «порядок64»]
  obtain ⟨b,he,hf⟩ := hc
  rw [eval, «шаг», he] at hb
  rw [trueIf, eval, «шаг», hf]
  cases b
  · rfl
  · simp [eval, «шаг», «найти», bind, Except.bind] at hb
    subst v
    simp [hx, eval, «шаг», «найти», bind, Except.bind, «двучлен», «равны», «равен64»]

def atLeastZero (x : «Выр») : «Выр» := .«двучлен» "gte" x (num 0)

def exactlyLength (x r : String) : «Выр» :=
  .«если» (atLeastZero (.«имя» r)) (.«двучлен» "eq" (.«имя» r) (size x)) (flag false)

theorem length_ok (P : «Программа») (x r : String) (xs : List «Зн») (hx : r ≠ x) :
    valid P [(x,.«список» xs)] r (size x) (exactlyLength x r) ∧
    valid P [(x,.«список» xs)] r (atLeastZero (size x)) (.«имя» r) := by
  have hs : ∃ n, «форма» "длина" [.«список» xs] = .ok (.«число» n) ∧
      «неБольше64» («изЦелого» 0) n = true := ⟨_,rfl,«целые-моно» (Nat.zero_le xs.length)⟩
  obtain ⟨n,hs,nn⟩ := hs
  constructor <;> intro k v hb <;>
    simp [hs, size, eval, «шаг», «найти», bind, Except.bind, pure, Except.pure,
      atLeastZero, num, «двучлен», «дробь?», «точно?», «разряды?», «порядок64», nn, «вычВсе»] at hb <;>
    subst v <;>
    simp [hx, hs, size, eval, «шаг», «найти», bind, Except.bind, pure, Except.pure,
      atLeastZero, exactlyLength, num, «двучлен», «дробь?», «точно?», «разряды?», «порядок64»,
      nn, «вычВсе», «равны», «равен64»]

def orExpr (a b : «Выр») : «Выр» := .«если» a (flag true) b
def eqName (r x : String) : «Выр» := .«двучлен» "eq" (.«имя» r) (.«имя» x)
def eitherName (r x y : String) : «Выр» := orExpr (eqName r x) (eqName r y)
def minimum (x y : String) : «Выр» :=
  .«если» (.«двучлен» "lt" (.«имя» x) (.«имя» y)) (.«имя» x) (.«имя» y)

theorem minimum_ok (P : «Программа») (x y r : String) (a b : «Д64»)
    (hx : r ≠ x) (hy : r ≠ y) (hxy : x ≠ y) :
    valid P [(x,.«число» a),(y,.«число» b)] r (minimum x y) (eitherName r x y) := by
  intro k v hb
  simp [minimum, hxy, eval, «шаг», «найти», bind, Except.bind, «двучлен»,
        «дробь?», «точно?», «разряды?», «порядок64»] at hb
  cases hc : «меньше64» a b <;> simp [hc] at hb <;> subst v <;>
    simp [hx,hy,hxy,orExpr,eqName,eitherName,flag,eval,«шаг»,«найти»,bind,Except.bind,
      «двучлен»,«равны»,«равен64»] <;> split <;> simp_all

def oneOf (a b : String) (r : String) : «Выр» :=
  .«форма» "содержит" [.«список» [.«лит» (.«строка» a), .«лит» (.«строка» b)], .«имя» r]

theorem oneOf_ok (P : «Программа») (r a b : String) (ρ : «Среда») (c : «Выр») :
    valid P ρ r (.«если» c (.«лит» (.«строка» a)) (.«лит» (.«строка» b))) (oneOf a b r) := by
  intro k v hb
  rw [eval, «шаг»] at hb
  cases hc : «выч» P (k+5) ρ c with
  | error e => rw [hc] at hb; cases hb
  | ok d =>
    rw [hc] at hb
    cases d with
    | «признак» t =>
      cases t <;> cases hb <;>
        simp [oneOf,eval,«шаг»,«найти»,bind,Except.bind,pure,Except.pure,«вычВсе»,«форма»,«равны»]
    | _ => cases hb

def clamp (x y z : String) : «Выр» :=
  .«если» (.«двучлен» "lt" (.«имя» x) (.«имя» y)) (.«имя» y)
    (.«если» (.«двучлен» "gt" (.«имя» x) (.«имя» z)) (.«имя» z) (.«имя» x))

theorem clamp_ok (P : «Программа») (x y z r : String) (a b c : «Д64»)
    (hx : r ≠ x) (hy : r ≠ y) (hz : r ≠ z) (hxy : x ≠ y) (hxz : x ≠ z) (hyz : y ≠ z) :
    valid P [(x,.«число» a),(y,.«число» b),(z,.«число» c)] r (clamp x y z)
      (orExpr (eitherName r x y) (eqName r z)) := by
  intro k v hb
  simp [clamp, hxy, hxz, hyz, eval, «шаг», «найти», bind, Except.bind, «двучлен»,
        «дробь?», «точно?», «разряды?», «порядок64»] at hb
  cases h : «меньше64» a b <;> cases j : «меньше64» c a <;>
    simp [h,j] at hb <;> subst v <;>
    simp [hx,hy,hz,hxy,hxz,hyz,orExpr,eqName,eitherName,flag,eval,«шаг»,«найти»,bind,Except.bind,
      «двучлен»,«равны»]
  all_goals
    cases «равен64» b a <;> cases «равен64» c a <;>
      cases «равен64» c b <;> simp [«равен64»]

def headChar (x : String) : «Выр» := .«форма» "символ" [num 1,.«имя» x]
def emptyText : «Выр» := .«лит» (.«строка» "")
def charGoal (x r : String) : «Выр» :=
  .«если» (positive x) (.«двучлен» "eq" (.«имя» r) (headChar x))
    (.«двучлен» "eq" (.«имя» r) emptyText)

theorem char_ok (P : «Программа») (x r : String) (s : String) (hx : r ≠ x) :
    valid P [(x,.«строка» s)] r (.«если» (positive x) (headChar x) emptyText) (charGoal x r) := by
  intro k v hb
  have hs : ∃ n, «форма» "длина" [.«строка» s] = .ok (.«число» n) := ⟨_,rfl⟩
  obtain ⟨n,hs⟩ := hs
  have hc : ∀ v, «форма» "символ" [.«число» («изЦелого» 1), .«строка» s] = .ok v →
      «равны» v v = true := by
    intro w hw
    simp [«форма», show «индекс?» (.«число» («изЦелого» 1)) = some 1 from «индекс-целого» 1 (by decide)] at hw
    split at hw
    · cases hw; simp [«равны»]
    · cases hw
  simp [hx, charGoal, positive, headChar, emptyText, size, num, eval, «шаг», «найти», bind, Except.bind,
        pure, Except.pure, «двучлен», «дробь?», «точно?», «разряды?», «порядок64», hs, «вычВсе»] at hb ⊢
  cases h : «меньше64» («изЦелого» 0) n
  · simp [h] at hb
    subst v
    simp [«равны»]
  · simp [h] at hb
    simp [hb, hc v hb]

inductive Context
  | scalar (x : String)
  | two (x y : String)
  | three (x y z : String)
  | flags (x y : String)
  | text (x : String)
  | items (x : String)

def context : List String → List String → Option Context
  | ["number"], [x] => some (.scalar x)
  | ["number", "number"], [x,y] => some (.two x y)
  | ["number", "number", "number"], [x,y,z] => some (.three x y z)
  | ["flag", "flag"], [x,y] => some (.flags x y)
  | ["string"], [x] => some (.text x)
  | ["list"], [x] => some (.items x)
  | _, _ => none

def certified (P : «Программа») (r : String) (b q : «Выр») : Context → Prop
  | .scalar x => ∀ a, valid P [(x,.«число» a)] r b q
  | .two x y => ∀ a d, valid P [(x,.«число» a),(y,.«число» d)] r b q
  | .three x y z => ∀ a d e, valid P [(x,.«число» a),(y,.«число» d),(z,.«число» e)] r b q
  | .flags x y => ∀ a d, valid P [(x,.«признак» a),(y,.«признак» d)] r b q
  | .text x => ∀ s, valid P [(x,.«строка» s)] r b q
  | .items x => ∀ l, valid P [(x,.«список» l)] r b q

def onCondition (x r : String) (b q : «Выр») : Bool :=
  match b with
  | .«если» c (.«имя» y) _ =>
      decide (x = y) &&
      ((matchesExpr c (guardExpr x false) && matchesExpr q (trueIf (guardExpr x false) r x)) ||
       (matchesExpr c (guardExpr x true) && matchesExpr q (trueIf (guardExpr x true) r x)))
  | .«если» _ (.«лит» (.«строка» s)) (.«лит» (.«строка» t)) => matchesExpr q (oneOf s t r)
  | _ => false

def accepts (r : String) (b q : «Выр») : Context → Bool
  | .scalar x => decide (r ≠ x) &&
     ((matchesExpr b (square x) && matchesExpr q (guarded x r)) || onCondition x r b q)
  | .two x y => decide (r ≠ x ∧ r ≠ y ∧ x ≠ y) &&
     (((matchesExpr b (pair x y) || matchesExpr b (ordered x y)) && matchesExpr q (contains x r)) ||
      (matchesExpr b (minimum x y) && matchesExpr q (eitherName r x y)))
  | .three x y z => decide (r ≠ x ∧ r ≠ y ∧ r ≠ z ∧ x ≠ y ∧ x ≠ z ∧ y ≠ z) &&
      matchesExpr b (clamp x y z) && matchesExpr q (orExpr (eitherName r x y) (eqName r z))
  | .flags x y => decide (r ≠ x ∧ r ≠ y ∧ x ≠ y) &&
      matchesExpr b (implies x y) && matchesExpr q (byOr x y r)
  | .text x => decide (r ≠ x) &&
     ((matchesExpr b (positive x) && matchesExpr q (impliesTrue (positive x) r)) ||
      (matchesExpr b (.«если» (positive x) (headChar x) emptyText) && matchesExpr q (charGoal x r)))
  | .items x => decide (r ≠ x) &&
     ((matchesExpr b (size x) && matchesExpr q (exactlyLength x r)) ||
      (matchesExpr b (atLeastZero (size x)) && matchesExpr q (.«имя» r)))

theorem sound (P : «Программа») (r : String) (b q : «Выр») (t : Context)
    (h : accepts r b q t = true) : certified P r b q t := by
  cases t <;> simp only [accepts, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq] at h
  · rename_i x
    intro a
    rcases h with ⟨hx,⟨hb,hq⟩|h⟩
    · rw [same hb, same hq]
      exact square_ok P x r a hx
    · unfold onCondition at h
      split at h
      · simp only [Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq] at h
        rcases h with ⟨rfl,⟨hc,hq⟩|⟨hc,hq⟩⟩
        · rw [same hc, same hq]
          exact trueIf_ok P _ _ _ hx false _
        · rw [same hc, same hq]
          exact trueIf_ok P _ _ _ hx true _
      · rw [same h]
        exact oneOf_ok P _ _ _ _ _
      · cases h
  · rename_i x y
    intro a d
    rcases h with ⟨⟨hx,hy,hxy⟩,⟨hb|hb,hq⟩|⟨hb,hq⟩⟩ <;> rw [same hb, same hq]
    · exact pair_ok P x y r a d hx hxy
    · exact ordered_ok P x y r a d hx hxy
    · exact minimum_ok P x y r a d hx hy hxy
  · obtain ⟨⟨⟨hx,hy,hz,hxy,hxz,hyz⟩,hb⟩,hq⟩ := h
    intro a d e
    rw [same hb, same hq]
    exact clamp_ok P _ _ _ _ a d e hx hy hz hxy hxz hyz
  · obtain ⟨⟨⟨hx,hy,hxy⟩,hb⟩,hq⟩ := h
    intro a d
    rw [same hb, same hq]
    exact implies_ok P _ _ _ a d hx hy hxy
  · intro s
    rcases h with ⟨hx,⟨hb,hq⟩|⟨hb,hq⟩⟩ <;> rw [same hb, same hq]
    · exact positive_ok P _ _ s hx
    · exact char_ok P _ _ s hx
  · intro xs
    rcases h with ⟨hx,⟨hb,hq⟩|⟨hb,hq⟩⟩ <;> rw [same hb, same hq]
    · exact (length_ok P _ _ xs hx).1
    · exact (length_ok P _ _ xs hx).2

theorem valid_at_any_fuel {P : «Программа»} {ρ : «Среда»} {r : String} {b q : «Выр»}
    (h : valid P ρ r b q) (m n : Nat) (v w : «Зн»)
    (hb : «выч» P m ρ b = .ok v)
    (hq : «выч» P n ((r,v) :: ρ) q = .ok w) : w = .«признак» true := by
  let k := max m n
  have hh := h k v («топливо-моно» P (show m ≤ k+6 by unfold k; omega) ρ b hb (by simp))
  have hg := «топливо-моно» P (show n ≤ k+6 by unfold k; omega) _ _ hq (by simp)
  rw [hg] at hh
  exact Except.ok.inj hh

def applies (P : «Программа») (types : List String) (f : String) (i : Nat) : Bool :=
  match «функцияПрограммы» P f with
  | none => false
  | some g =>
    match g.«постусловия»[i]?, context types g.«параметры» with
    | some q, some t => accepts q.«связка» g.«тело» q.«выражение» t
    | _, _ => false

theorem checked (P : «Программа») (types : List String) (f : String) (i : Nat)
    (h : applies P types f i = true) :
    ∃ g q t, «функцияПрограммы» P f = some g ∧ g.«постусловия»[i]? = some q ∧
       context types g.«параметры» = some t ∧ certified P q.«связка» g.«тело» q.«выражение» t := by
  unfold applies at h
  split at h
  · cases h
  · rename_i g hg
    split at h
    · rename_i q t hq ht
      exact ⟨g,q,t,hg,hq,ht,sound P _ _ _ _ h⟩
    · cases h

#guard accepts "r" (square "x") (guarded "x" "r") (.scalar "x")
#guard !accepts "r" (square "x") (guarded "y" "r") (.scalar "x")
#guard !accepts "x" (square "x") (guarded "x" "x") (.scalar "x")
#guard accepts "r" (ordered "x" "y") (contains "x" "r") (.two "x" "y")
#guard !accepts "r" (pair "x" "x") (contains "x" "r") (.two "x" "y")
#guard !accepts "r" (minimum "x" "y") (orExpr (eqName "r" "x")
  (.«двучлен» "eq" (.«имя» "r") (num 0))) (.two "x" "y")
#guard !accepts "r" (clamp "x" "y" "z") (eitherName "r" "x" "y") (.three "x" "y" "z")
#guard accepts "r" (implies "x" "y") (byOr "x" "y" "r") (.flags "x" "y")
#guard !accepts "r" (implies "x" "y") (byOr "y" "x" "r") (.flags "x" "y")
#guard !accepts "r" (positive "x") (impliesTrue (positive "y") "r") (.text "x")
#guard !accepts "r" (size "x") (exactlyLength "y" "r") (.items "x")


end «Образ»
end «Эталон»
