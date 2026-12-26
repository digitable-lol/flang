import Semantics.Json
import Semantics.Lengths

namespace «Эталон».Carrier
open «Д64»

/-- The segment with base width one and step one starts at zero.
    Its closure is computed with the same binary64 addition as the evaluator. -/
inductive UnitSegment : «Д64» → Prop
  | base : UnitSegment («изЦелого» 0)
  | step {n} : UnitSegment n → UnitSegment («плюс64» n («изЦелого» 1))

theorem nonnegative (n : «Д64») (h : UnitSegment n) : «неБольше64» (.«кон» false 0) n = true := by
  have hz : «изЦелого» 0 = .«кон» false 0 := by simpa using «изЦелого-нат» 0 (by decide)
  induction h with
  | base => rw [hz]; rfl
  | step ha ih =>
    have h1 := «целые-моно» (Nat.zero_le 1)
    exact «нн-плюс» ih (by rw [← hz]; exact h1)

theorem misses_negative_one : ¬UnitSegment (.«кон» true _root_.«шаг») := by
  intro h
  have hn := nonnegative _ h
  have hneg : «неБольше64» (.«кон» false 0) (.«кон» true _root_.«шаг») = false := by
    have := _root_.«шаг-полож»
    simp [«неБольше64», «вЕдиницах»]; omega
  rw [hneg] at hn
  cases hn

/-- Only built-in numbers and a single transparent alias of that type.
    A named range, an unresolved alias or a precondition is not eligible. -/
def plainNumber (j : Lean.Json) (t : Lean.Json) (label : String) : Bool :=
  if «строка?» t "kind" = "number" then decide (label = "число")
  else
    decide («строка?» t "kind" = "named" ∧ «строка?» t "name" = label) &&
    match («массив» j "types").filter (fun a => «строка?» a "name" = label) with
    | [a] => decide («строка?» a "kind" = "alias" ∧ «строка?» ((«поле?» a "of").getD .null) "kind" = "number")
    | _ => false

def unbounded (j : Lean.Json) (name label param : String) : Bool :=
  match («массив» j "functions").filter (fun g => «строка?» g "name" = name) with
  | [g] => («поле?» g "preconditions").isNone &&
    match «массив» g "params" with
    | [p] => decide («строка?» p "name" = param) && plainNumber j ((«поле?» p "type").getD .null) label
    | _ => false
  | _ => false

def reject (j : Lean.Json) (name label param principle : String) : Bool :=
  decide (principle = "принцип тип «" ++ label ++ "» по «" ++ param ++ "» носитель segment база 1 шаг 1") &&
    unbounded j name label param

/-- An induction rule on this parameter must reach every numeric input
    allowed by its declared type. We only use this test for an unrestricted
    number parameter without preconditions. -/
def covers (j : Lean.Json) (name label param : String) : Prop :=
  unbounded j name label param = true → ∀ n : «Д64», UnitSegment n

theorem rejected (j : Lean.Json) (name label param principle : String)
    (h : reject j name label param principle = true) :
    principle = "принцип тип «" ++ label ++ "» по «" ++ param ++ "» носитель segment база 1 шаг 1" ∧
    unbounded j name label param = true ∧ ¬covers j name label param := by
  simp only [reject, Bool.and_eq_true, decide_eq_true_eq] at h
  exact ⟨h.1,h.2,fun hall => misses_negative_one (hall h.2 _)⟩

private def test (kind : String) (extra : List (String × Lean.Json)) : Lean.Json :=
  let ty := Lean.Json.mkObj [("kind",.str kind)]
  let arg := Lean.Json.mkObj [("name",.str "n"),("type",ty)]
  Lean.Json.mkObj [("functions",.arr #[Lean.Json.mkObj ([("name",.str "f"),("params",.arr #[arg])] ++ extra)])]

private def segment := "принцип тип «число» по «n» носитель segment база 1 шаг 1"
#guard reject (test "number" []) "f" "число" "n" segment
#guard !reject (test "nat" []) "f" "число" "n" segment
#guard !reject (test "number" [("preconditions",.arr #[])]) "f" "число" "n" segment
#guard !reject (test "number" []) "f" "число" "x" segment
#guard !reject (test "number" []) "f" "число" "n" (segment ++ "0")

end «Эталон».Carrier
