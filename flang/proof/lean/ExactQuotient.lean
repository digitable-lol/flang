import Std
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
   over natural numbers. The source check detects drift. It does not check
   the flang parser, the digit representation or the runtime primitives. -/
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

end Source

end Flang.ExactQuotient
