/-!
Два закона функтора списков. Функции `f` и `g` могут менять тип элемента.
В контрпримере совпадают числа и различается порядок записей в журнале.
-/
namespace MapFusion

universe u v w
variable {A : Type u} {B : Type v} {C : Type w}

theorem mapId : List.map (@id A) = id := by
  funext xs
  induction xs with
  | nil => rfl
  | cons x xs ih => exact congrArg (List.cons x) ih

theorem mapComposition (f : A → B) (g : B → C) :
    List.map g ∘ List.map f = List.map (g ∘ f) := by
  funext xs
  induction xs with
  | nil => rfl
  | cons x xs ih => exact congrArg (List.cons (g (f x))) ih

-- Математическая модель расчёта без ограничения разрядности.
theorem labels (xs : List Nat) :
    (xs.map (fun x => x + 1)).map (fun y => y * 2) =
      xs.map (fun x => (x + 1) * 2) :=
  congrFun (mapComposition (fun x : Nat => x + 1) (fun y => y * 2)) xs

inductive Event where
  | spare (boxes : Nat)
  | printPairs (places : Nat)
  deriving Repr

open Event
abbrev Log := List Event

def reserve (x : Nat) : StateM Log Nat := do
  modify (fun log => log ++ [spare x])
  return x + 1

def printLabels (y : Nat) : StateM Log Nat := do
  modify (fun log => log ++ [printPairs y])
  return y * 2

def twoPasses (xs : List Nat) : StateM Log (List Nat) := do
  let ys ← xs.mapM reserve
  ys.mapM printLabels

def onePass (xs : List Nat) : StateM Log (List Nat) :=
  xs.mapM (fun x => do printLabels (← reserve x))

theorem logTwo :
    (twoPasses [2, 0]).run [] = ([6, 2], [spare 2, spare 0, printPairs 3, printPairs 1]) := rfl

theorem logOne :
    (onePass [2, 0]).run [] = ([6, 2], [spare 2, printPairs 3, spare 0, printPairs 1]) := rfl

theorem effectOrder : (twoPasses [2, 0]).run [] ≠ (onePass [2, 0]).run [] := by
  intro h
  cases h

#eval (twoPasses [2, 0]).run []
#eval (onePass [2, 0]).run []

end MapFusion
