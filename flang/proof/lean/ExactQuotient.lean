import Std
import Semantics.Lengths
import Semantics.Json
import Lean.Elab.Command

/- A model of «Частное точных целых» in flang/stdlib/bignum.flang.
   Inputs denote natural numbers. The executable rejects a zero divisor
   before its recursive call. This model covers the positive domain. -/
namespace Flang.ExactQuotient

def quotient (a d : Nat) (hd : 0 < d) : Nat :=
  if a < d then 0
  else
    let low := a % (d + d)
    let high := quotient a (d + d) (by omega)
    let doubled := high + high
    if low < d then doubled else doubled + 1
termination_by a + 1 - d
decreasing_by omega

-- The remainder modulo twice the divisor fixes the least significant bit.
private theorem step (a d q : Nat) (hd : 0 < d)
    (ih : q * (d + d) + a % (d + d) = a) :
    (if a % (d + d) < d then q + q else q + q + 1) * d + a % d = a := by
  have two := Nat.mod_lt a (show 0 < d + d by omega)
  have reduce := Nat.mod_mod_of_dvd a (Nat.dvd_add (Nat.dvd_refl d) (Nat.dvd_refl d))
  rw [Nat.mul_add] at ih
  split
  · next h =>
      rw [Nat.mod_eq_of_lt h] at reduce
      rw [Nat.add_mul]
      omega
  · next h =>
      rw [Nat.mod_eq_sub_mod (Nat.le_of_not_gt h),
        Nat.mod_eq_of_lt (by omega)] at reduce
      rw [Nat.add_mul, Nat.add_mul, Nat.one_mul]
      omega

theorem restore (a d : Nat) (hd : 0 < d) :
    quotient a d hd * d + a % d = a := by
  rw [quotient]
  split
  · next h => rw [Nat.zero_mul, Nat.zero_add, Nat.mod_eq_of_lt h]
  · exact step a d _ hd (restore a (d + d) (by omega))
termination_by a + 1 - d
decreasing_by omega

theorem correct (a d : Nat) (hd : 0 < d) :
    quotient a d hd = a / d := by
  have h := restore a d hd
  have r := Nat.mod_lt a hd
  symm
  apply Nat.div_eq_of_lt_le
  · omega
  · rw [Nat.add_mul, Nat.one_mul]
    omega

/- One description of the executable body, printed as flang and evaluated
   over natural numbers. The source check detects drift. The represented evaluator below uses the same body to build the
   reference AST. This does not verify the parser or generated native code. -/
namespace Source

private structure Ops (α : Type) where
  zero : α
  one : α
  add : α → α → α
  rem : α → α → α
  call : α → α → α
  bind : String → α → (α → α) → α
  branch : Bool → α → α → α → (Unit → α) → α

private def body {α : Type} (o : Ops α) (a d : α) : α :=
  o.branch false a d o.zero fun _ =>
    o.bind "шаг" (o.add d d) fun step =>
    o.bind "низ" (o.rem a step) fun low =>
    o.bind "старшие" (o.call a step) fun high =>
    o.bind "удвоенное" (o.add high high) fun twice =>
    o.branch true low d twice (fun _ => o.add twice o.one)

private def printOps : Ops String where
  zero := "[]"
  one := "«Единица точного частного»"
  add x y := x ++ " плюс " ++ y
  rem x y := x ++ " остаток от " ++ y
  call x y := "«Частное точных целых» от " ++ x ++ " и " ++ y
  bind n rhs k := "пусть " ++ n ++ " равно " ++ rhs ++ "\n      " ++ k n
  branch compact x y t f :=
    let f := f ()
    "если " ++ x ++ " меньше " ++ y ++
    (if compact then " то " ++ t ++ " иначе " ++ f else "\n    то " ++ t ++ "\n    иначе\n      " ++ f)

-- Check the two declarations, ignoring their test cases only.
private def matchesSource (src : String) : Bool :=
  let lines := (src.splitOn "\n").filter fun l =>
    !(l.startsWith "  пример «" || l.startsWith "    дано " || l.startsWith "    ожидается ")
  let expected := String.intercalate "\n" [
    "тотальная функция «Единица точного частного»",
    "  возвращает точное целое",
    "  [1]", "",
    "функция «Частное точных целых»",
    "  принимает делимое: точное целое, делитель: точное целое",
    "  возвращает точное целое",
    "  обеспечивает «восстановление делимого» ((результат умножить на делитель) плюс",
    "       (делимое остаток от делитель)) равен делимое",
    "  " ++ body printOps "делимое" "делитель", ""]
  ((String.intercalate "\n" lines) ++ "\n").contains ("\n" ++ expected ++ "\n")

-- run.fscript invokes Lean with the bare file name in this directory.
run_cmd do
  let path := System.FilePath.mk (← readThe Lean.Elab.Command.Context).fileName
  let source ← IO.FS.readFile (path.parent.getD "." / "../../stdlib/bignum.flang")
  unless matchesSource source do
    throwError "ExactQuotient no longer matches «Частное точных целых» in Bignum"

private def evalOps (recur : Nat → Nat → Option Nat) : Ops (Option Nat) where
  zero := some 0
  one := some 1
  add x y := do return (← x) + (← y)
  rem x y := do
    let a ← x
    let d ← y
    if d = 0 then none else some (a % d)
  call x y := do recur (← x) (← y)
  bind _ x k := x.bind fun n => k (some n)
  branch _ x y t f := do if (← x) < (← y) then t else f ()

def run : Nat → Nat → Nat → Option Nat
  | 0, _, _ => none
  | fuel + 1, a, d => body (evalOps (run fuel)) (some a) (some d)

theorem zeroDivisor (fuel a : Nat) : run fuel a 0 = none := by
  cases fuel <;> simp [run, body, evalOps]

private theorem agrees (fuel a d : Nat) (hd : 0 < d) (enough : a + 1 - d < fuel) :
    run fuel a d = some (quotient a d hd) := by
  induction fuel generalizing d with
  | zero => omega
  | succ n ih =>
    rw [quotient]
    by_cases h : a < d
    · simp [run, body, evalOps, h]
    · have hstep := Nat.ne_of_gt hd
      have recCall := ih (d + d) (by omega) (by omega)
      simp [run, body, evalOps, h, hstep, recCall]
      split <;> rfl

-- Supply a provably sufficient recursion budget, including the base case.
theorem verified (a d : Nat) (hd : 0 < d) :
    ∃ q, run (a + 1 - d + 1) a d = some q ∧ q * d + a % d = a ∧ q = a / d :=
  ⟨quotient a d hd, agrees _ a d hd (Nat.lt_succ_self _), restore a d hd, correct a d hd⟩

namespace Represented

open «Эталон» «Д64»

/-- Little-endian base 2²² digits in the reference evaluator. -/
def encode (n : Nat) : «Зн» := .«список» («числоВРазряды» n)

theorem readDigit (n : Nat) (h : n < «основание») :
    «целое64?» («изЦелого» n) = some (n : Int) := by
  rw [«изЦелого-нат» n (by unfold «основание» at h; omega)]
  simp [«целое64?», «вЕдиницах», Nat.mul_div_cancel _ _root_.«шаг-полож»]

private theorem readCons {v : «Д64»} {n m : Nat} {xs : List «Зн»} {ds}
    (hn : «целое64?» v = some (n : Int)) (hx : «числа?» xs = some ds) (hd : «разрядыВЧисло» ds = some m) :
    ∃ ys, «числа?» (.«число» v :: xs) = some ys ∧
      «разрядыВЧисло» ys = some (n + «основание» * m) := by
  refine ⟨v :: ds, ?_, ?_⟩
  · simp only [«числа?», hx, Option.map_some]
  · simp only [«разрядыВЧисло», hn, hd]
    simp only [Int.natCast_nonneg, ite_true, Int.toNat_natCast]

theorem roundtrip (n : Nat) :
    ∃ ds, «разряды?» (encode n) = some ds ∧ «разрядыВЧисло» ds = some n := by
  induction n using Nat.strongRecOn with
  | ind n ih =>
  unfold encode
  simp only [«разряды?»]
  rw [«числоВРазряды»]
  split
  · next h => subst n; exact ⟨[], rfl, rfl⟩
  · obtain ⟨ds, he, hd⟩ := ih (n / «основание») (Nat.div_lt_self (Nat.pos_of_ne_zero (by assumption)) (by decide))
    have claim := readCons (readDigit _ (Nat.mod_lt n (by decide : 0 < «основание»))) he hd
    rw [Nat.mod_add_div] at claim
    exact claim


theorem digitsOnly (n : Nat) : «дробь?» (encode n) = false := by
  unfold encode
  rw [«числоВРазряды»]
  split
  · rfl
  · generalize «числоВРазряды» (n / «основание») = xs
    cases xs with
    | nil => rfl
    | cons x xs => cases xs <;> rfl

theorem pair (a d : Nat) :
    «точно?» (encode a) (encode d) = some (some (a, d)) := by
  obtain ⟨xs, ha, hx⟩ := roundtrip a
  obtain ⟨ys, hd, hy⟩ := roundtrip d
  simp [«точно?», ha, hd, hx, hy]

theorem same (n : Nat) : «равны» (encode n) (encode n) = true := by
  induction n using Nat.strongRecOn with
  | ind n ih =>
  unfold encode
  rw [«числоВРазряды»]
  split
  · rfl
  · have ih := ih (n / «основание») (Nat.div_lt_self (Nat.pos_of_ne_zero (by assumption)) (by decide))
    simp only [encode, «равны»] at ih
    simp [«равны», «равныСписки», «равен64», ih]


theorem add (a d : Nat) :
    «двучлен» "add" (encode a) (encode d) = .ok (encode (a + d)) := by
  simp [«двучлен», digitsOnly, pair, «точныйСчёт»]
  rfl

theorem mul (a d : Nat) :
    «двучлен» "mul" (encode a) (encode d) = .ok (encode (a * d)) := by
  simp [«двучлен», digitsOnly, pair, «точныйСчёт»]
  rfl

theorem rem (a d : Nat) :
    «двучлен» "mod" (encode a) (encode d) =
      if d = 0 then «беда» "FLANG_PROPERTY" else .ok (encode (a % d)) := by
  simp [«двучлен», digitsOnly, pair, «точныйСчёт»]
  rfl

theorem lt (a d : Nat) :
    «двучлен» "lt" (encode a) (encode d) = .ok (.«признак» (decide (a < d))) := by
  simp [«двучлен», digitsOnly, pair, «порядокНат»]

def value : List Nat → Nat
  | [] => 0
  | d :: ds => d + «основание» * value ds

def canonical : List Nat → Prop
  | [] => True
  | d :: ds => d < «основание» ∧ (ds = [] → d ≠ 0) ∧ canonical ds

def digits (xs : List Nat) : «Зн» :=
  .«список» (xs.map (fun (d : Nat) => .«число» («изЦелого» d)))

theorem nonzero (d : Nat) (ds : List Nat) (h : canonical (d :: ds)) : value (d :: ds) ≠ 0 := by
  induction ds generalizing d with
  | nil =>
    simp [canonical] at h
    simpa [value] using h.2
  | cons e es ih =>
    have hv := ih e h.2.2
    rw [value]
    unfold «основание»
    omega

theorem canonicalDigits (xs : List Nat) (h : canonical xs) : encode (value xs) = digits xs := by
  unfold encode digits
  induction xs with
  | nil => simp [value, «числоВРазряды»]
  | cons d ds ih =>
    have hv := nonzero d ds h
    have hm : value (d :: ds) % «основание» = d := by
      rw [value, Nat.add_mul_mod_self_left, Nat.mod_eq_of_lt h.1]
    have hd : value (d :: ds) / «основание» = value ds := by
      rw [value, Nat.add_mul_div_left _ _ (by decide : 0 < «основание»), Nat.div_eq_of_lt h.1, Nat.zero_add]
    simp only [«Зн».«список».injEq] at ih
    rw [«числоВРазряды», dite_eq_right hv, hm, hd, ih h.2.2]
    rfl

private def syntaxOps : Ops «Выр» where
  zero := .«список» []
  one := .«вызов» "Единица точного частного" []
  add x y := .«двучлен» "add" x y
  rem x y := .«двучлен» "mod" x y
  call x y := .«вызов» "Частное точных целых" [x,y]
  bind n rhs k := .«пусть» n rhs (k (.«имя» n))
  branch _ x y t f := .«если» (.«двучлен» "lt" x y) t (f ())

def unitFunction : «Функция» :=
  ⟨"Единица точного частного", [], .«список» [.«лит» (.«число» («изЦелого» 1))], []⟩

def post : «Постусловие» :=
  ⟨"результат", "FLANG_PROPERTY",
   .«двучлен» "eq"
    (.«двучлен» "add" (.«двучлен» "mul" (.«имя» "результат") (.«имя» "делитель"))
      (.«двучлен» "mod" (.«имя» "делимое") (.«имя» "делитель"))) (.«имя» "делимое")⟩

def division : «Функция» :=
  ⟨"Частное точных целых", ["делимое", "делитель"],
    body syntaxOps (.«имя» "делимое") (.«имя» "делитель"), [post]⟩

def args (a d : «Зн») : «Среда» := [("делимое", a), ("делитель", d)]

def execute (P : «Программа») (fuel : Nat) (a d : «Зн») : «Исход» :=
  «вызватьТело» («выч» P fuel) division (args a d)

def Implements (P : «Программа») : Prop :=
  «функцияПрограммы» P "Единица точного частного" = some unitFunction ∧
  «функцияПрограммы» P "Частное точных целых" = some division

theorem implements : Implements [unitFunction, division] := by
  constructor <;> rfl

private theorem zero : «Зн».«список» [] = encode 0 := by
  simp [encode, «числоВРазряды»]

private theorem one : «Зн».«список» [.«число» («изЦелого» 1)] = encode 1 := by
  unfold encode
  rw [«числоВРазряды»]
  simp [«основание», «числоВРазряды»]

private theorem unfoldAt (P : «Программа») (m : Nat) (ρ : «Среда») (e : «Выр») :
    «выч» P (m+1) ρ e = «Эталон».«шаг» P («выч» P m) ρ e := rfl

theorem check (P : «Программа») (k a d : Nat) (hd : 0 < d) :
    «проверитьПост» («выч» P (k + 4)) (args (encode a) (encode d))
      (encode (quotient a d hd)) [post] = .ok (encode (quotient a d hd)) := by
  simp [«проверитьПост», post, args, unfoldAt, «Эталон».«шаг», «найти», bind, Except.bind,
        mul, rem, add, Nat.ne_of_gt hd, restore]
  simp [«двучлен», same]

private theorem executeStep (P : «Программа») (hP : Implements P) (k a d : Nat) (hd : 0 < d)
    (ih : d ≤ a → execute P (k + 7) (encode a) (encode (d + d)) =
      .ok (encode (quotient a (d + d) (by omega)))) :
    execute P (k + 12) (encode a) (encode d) = .ok (encode (quotient a d hd)) := by
  have hbase := check P (k + 8) a d hd
  unfold execute «вызватьТело»
  suffices hh : «выч» P (k+12) (args (encode a) (encode d)) division.«тело» =
      .ok (encode (quotient a d hd)) by
    rw [hh]
    exact hbase
  change «выч» P (k+12) (args (encode a) (encode d))
    (body syntaxOps (.«имя» "делимое") (.«имя» "делитель")) = _
  rw [quotient]
  by_cases h : a < d
  · simp [unfoldAt, «Эталон».«шаг», args, body, syntaxOps, «найти», lt, h, «вычВсе», zero, bind, Except.bind, pure, Except.pure]
  · have hi := ih (by omega)
    unfold execute args at hi
    have hu : «вызватьТело» («выч» P (k + 4)) unitFunction [] = .ok (encode 1) := by
      simp [«вызватьТело», unitFunction, unfoldAt, «Эталон».«шаг», «вычВсе», «проверитьПост», one, bind, Except.bind, pure, Except.pure]
    have hh : d ≠ 0 := by omega
    have hp : division.«параметры» = ["делимое", "делитель"] := rfl
    have hp' : unitFunction.«параметры» = [] := rfl
    simp [unfoldAt, «Эталон».«шаг», args, body, syntaxOps, «найти», lt, add, rem, hh, h, «вычВсе», hP.1, hP.2,
          hp, hp', «привязать», bind, Except.bind, pure, Except.pure, hi, hu]
    by_cases hlt : a % (d + d) < d <;> simp [hlt]

theorem verified (P : «Программа») (hP : Implements P) (a d fuel : Nat)
    (hd : 0 < d) (enough : 5 * (a + 1 - d) + 12 ≤ fuel) :
    execute P fuel (encode a) (encode d) = .ok (encode (a / d)) := by
  rw [← correct a d hd]
  obtain ⟨k, rfl⟩ : ∃ k, fuel = k + 12 := ⟨fuel - 12, by omega⟩
  apply executeStep P hP k a d hd
  intro h
  rw [correct]
  exact verified P hP a (d + d) (k + 7) (by omega) (by omega)
termination_by a + 1 - d
decreasing_by omega

theorem verifiedDigits (P : «Программа») (hP : Implements P) (xs ys : List Nat)
    (hx : canonical xs) (hy : canonical ys) (hd : 0 < value ys) :
    execute P (5 * (value xs + 1 - value ys) + 12) (digits xs) (digits ys) =
      .ok (encode (value xs / value ys)) := by
  rw [← canonicalDigits xs hx, ← canonicalDigits ys hy]
  exact verified P hP _ _ _ hd (Nat.le_refl _)

theorem zeroDivisor (P : «Программа») (k a : Nat) :
    execute P (k + 5) (encode a) (encode 0) = «беда» "FLANG_PROPERTY" := by
  unfold execute «вызватьТело» division
  simp [unfoldAt, «Эталон».«шаг», args, body, syntaxOps, «найти», lt, add, rem, «беда», bind, Except.bind]

/-- A successful comparison carries a proof of equality. Unsupported syntax
    has no certificate. In particular, printed representations play no part. -/
private def atom {α : Type} [DecidableEq α] (x y : α) : Option (PLift (x = y)) :=
  if h : x = y then some ⟨h⟩ else none

private def expression : (x y : «Выр») → Option (PLift (x = y))
  | .«имя» x, .«имя» y => do
    let ⟨h⟩ ← atom x y
    return ⟨by rw [h]⟩
  | .«лит» (.«число» x), .«лит» (.«число» y) => do
    let ⟨h⟩ ← atom x y
    return ⟨by rw [h]⟩
  | .«список» [], .«список» [] => some ⟨rfl⟩
  | .«список» [x], .«список» [y] => do
    let ⟨h⟩ ← expression x y
    return ⟨by rw [h]⟩
  | .«вызов» f [], .«вызов» g [] => do
    let ⟨h⟩ ← atom f g
    return ⟨by rw [h]⟩
  | .«вызов» f [x,y], .«вызов» g [a,b] => do
    let ⟨hf⟩ ← atom f g
    let ⟨hx⟩ ← expression x a
    let ⟨hy⟩ ← expression y b
    return ⟨by rw [hf, hx, hy]⟩
  | .«двучлен» f x y, .«двучлен» g a b => do
    let ⟨hf⟩ ← atom f g
    let ⟨hx⟩ ← expression x a
    let ⟨hy⟩ ← expression y b
    return ⟨by rw [hf, hx, hy]⟩
  | .«пусть» f x y, .«пусть» g a b => do
    let ⟨hf⟩ ← atom f g
    let ⟨hx⟩ ← expression x a
    let ⟨hy⟩ ← expression y b
    return ⟨by rw [hf, hx, hy]⟩
  | .«если» c x y, .«если» d a b => do
    let ⟨hc⟩ ← expression c d
    let ⟨hx⟩ ← expression x a
    let ⟨hy⟩ ← expression y b
    return ⟨by rw [hc, hx, hy]⟩
  | _, _ => none
termination_by x _ => sizeOf x

private def contract : (x y : List «Постусловие») → Option (PLift (x = y))
  | [], [] => some ⟨rfl⟩
  | [⟨n,k,x⟩], [⟨m,l,y⟩] => do
    let ⟨hn⟩ ← atom n m
    let ⟨hk⟩ ← atom k l
    let ⟨hx⟩ ← expression x y
    return ⟨by rw [hn, hk, hx]⟩
  | _, _ => none

private def declaration : (x y : «Функция») → Option (PLift (x = y))
  | ⟨n,p,b,c⟩, ⟨m,q,d,e⟩ => do
    let ⟨hn⟩ ← atom n m
    let ⟨hp⟩ ← atom p q
    let ⟨hb⟩ ← expression b d
    let ⟨hc⟩ ← contract c e
    return ⟨by rw [hn, hp, hb, hc]⟩

private def lookup (P : «Программа») (g : «Функция») :
    Option (PLift («функцияПрограммы» P g.«имя» = some g)) :=
  match «функцияПрограммы» P g.«имя» with
  | none => none
  | some f => do
    let ⟨h⟩ ← declaration f g
    return ⟨congrArg some h⟩

/-- Check the signature before projection. The semantic AST drops types and
    preconditions. Reject duplicate declarations and unknown header fields. -/
private def signature (j : Lean.Json) (g : «Функция») (total : Bool) (contracts : List String) : Bool := Id.run do
  let [f] := («массив» j "functions").filter (fun x => «строка?» x "name" == g.«имя») | return false
  let .obj fields := f | return false
  let some (.arr ps) := «поле?» f "params" | return false
  let clauses := «массив» f "postconditions"
  if (clauses.map (fun x => «строка?» x "name")) != contracts then return false
  let keys := ["name", "params", "returns", "total", "postconditions", "examples", "span", "body"]
  let typ := Lean.Json.mkObj [("kind", .str "exactInt")]
  return «поле?» f "total" == some (.bool total) && fields.toList.all (fun e => keys.contains e.1) &&
    «поле?» f "returns" == some typ && ps.all (fun x => «поле?» x "type" == some typ)

/-- The certificate is indexed by the actual program returned by the AST
    reader. The parser, JSON reader and native runtime are outside the proof. -/
def certificate (j : Lean.Json) : Option (PLift (Implements («программаJson» j))) := do
  guard (signature j unitFunction true [] && signature j division false ["восстановление делимого"])
  let p := «программаJson» j
  let ⟨u⟩ ← lookup p unitFunction
  let ⟨d⟩ ← lookup p division
  return ⟨u, d⟩

/-- The recursive calls double the divisor. A number of calls bounded by
    the bit length of the dividend suffices for all positive divisors. -/
private theorem bounded (P : «Программа») (hP : Implements P) (n a d : Nat)
    (hd : 0 < d) (less : a < 2 ^ n * d) :
    execute P (5 * n + 12) (encode a) (encode d) = .ok (encode (quotient a d hd)) := by
  induction n generalizing d with
  | zero =>
    simp only [Nat.pow_zero, Nat.one_mul] at less
    exact executeStep P hP 0 a d hd (fun h => False.elim (Nat.not_le_of_lt less h))
  | succ n ih =>
    rw [show 5 * (n + 1) + 12 = 5 * n + 5 + 12 by omega]
    apply executeStep P hP
    intro _
    rw [show 5 * n + 5 + 7 = 5 * n + 12 by omega]
    rw [Nat.pow_succ, Nat.mul_assoc, Nat.two_mul] at less
    exact ih _ (by omega) less

def invoke (P : «Программа») (fuel : Nat) (a d : «Зн») : «Исход» :=
  «выч» P fuel [] (.«вызов» "Частное точных целых" [.«лит» a, .«лит» d])

private theorem enter (P : «Программа») (hP : Implements P) (k : Nat) (a d : «Зн») :
    invoke P (k + 2) a d = execute P (k + 1) a d := by
  have hp : division.«параметры» = ["делимое", "делитель"] := rfl
  simp [invoke, unfoldAt, «Эталон».«шаг», «вычВсе», hP.2, hp, «привязать»,
        bind, Except.bind, pure, Except.pure, execute, args]

def budget (a : Nat) : Nat := 5 * (a.log2 + 1) + 13

/-- A call by name in the program decoded from the compiler output. No
    separate assumption about function lookup or the postcondition is needed.
    The same call and fuel budget cover division by zero. -/
theorem compiledCall (j : Lean.Json) (accepted : (certificate j).isSome = true)
    (xs ys : List Nat) (hx : canonical xs) (hy : canonical ys) :
    invoke («программаJson» j) (budget (value xs)) (digits xs) (digits ys) =
      if value ys = 0 then «беда» "FLANG_PROPERTY" else .ok (encode (value xs / value ys)) := by
  have hp : Implements («программаJson» j) := ((certificate j).get accepted).down
  rw [← canonicalDigits xs hx, ← canonicalDigits ys hy, budget]
  let n := (value xs).log2 + 1
  rw [enter _ hp (5 * n + 11)]
  split
  · next h =>
    rw [h]
    exact zeroDivisor _ (5 * n + 7) _
  · next h =>
    have hd := Nat.pos_of_ne_zero h
    have lt : value xs < 2 ^ n * value ys :=
      Nat.lt_of_lt_of_le Nat.lt_log2_self (Nat.le_mul_of_pos_right _ hd)
    rw [← correct _ _ hd]
    exact bounded _ hp n _ _ hd lt

#guard (declaration division division).isSome
#guard (declaration unitFunction {unitFunction with «тело» := .«список» []}).isNone
#guard (declaration division {division with «параметры» := ["делитель", "делимое"]}).isNone
#guard (declaration division {division with «постусловия» := []}).isNone
#guard (declaration division {division with «постусловия» := [{post with «код» := ""}]}).isNone

def checkCompiledAST (path : System.FilePath) : IO Unit := do
  let .ok j := Lean.Json.parse (← IO.FS.readFile path) | throw (IO.userError "Malformed Bignum AST")
  unless (certificate j).isSome do
    throw (IO.userError "Bignum AST differs from the proof")
  let call := invoke («программаJson» j) (budget (2^63)) (digits [0, 0, 524288])
  let .ok q := call (digits [2]) | throw (IO.userError "Bignum call failed")
  unless «равны» q (digits [0, 0, 262144]) do
    throw (IO.userError "Expected 2^63 / 2 = 2^62")
  let .error (.«беда» "FLANG_PROPERTY") := call (digits [])
    | throw (IO.userError "Expected FLANG_PROPERTY for divisor zero")
  IO.println "BIGNUM_AST_OK"

example : value [0, 0, 524288] = 2 ^ 63 := by decide
example : canonical [0, 0, 524288] := by simp [canonical, «основание»]
example : ¬ canonical [1, 0] := by simp [canonical]
example : ¬ canonical [4194304] := by simp [canonical, «основание»]

end Represented

end Source

end Flang.ExactQuotient
