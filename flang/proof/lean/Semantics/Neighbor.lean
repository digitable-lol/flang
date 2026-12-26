import Moves

namespace «Второй».Neighbor

/-- Only binary addition and multiplication have a pair of swappable
    neighbours. An operation inside a fold is not its root operation. -/
def invalid (l : String) : Bool :=
  let t := «т» («уголок» l 1)
  l.startsWith "ход " && decide ((«слово» l 2).toNat?.isSome = true ∧ «слово» l 3 = "соседи" ∧
    («сверху» t "плюс").length ≠ 2 ∧ («сверху» t "умножить на").length ≠ 2)

def message (l : String) := s!"соседи: «{«т» («уголок» l 1)}» не два соседа"

theorem malformed (l : String) (h : invalid l = true) (p : «Прогон») :
    «ходСоседей» p l = p.«беда» (message l) := by
  simp only [invalid,Bool.and_eq_true,decide_eq_true_eq] at h
  obtain ⟨_,_,_,ha,hm⟩ := h
  simp [«ходСоседей»,message,ha,hm]

/-- Every active occurrence of such a move fails, even when the starting
    goal is true. Invalid numbering and exhausted goals also cause failure. -/
theorem fails (l : String) (h : invalid l = true) (p : «Прогон») (o : «Обст»)
    (live : p.«идёт» = true) :
    («ходШага» p l o).«оборван» = true ∧ («ходШага» p l o).«беды» ≠ [] := by
  have hw : «слово» l 3 = "соседи" := by
    simp only [invalid,Bool.and_eq_true,decide_eq_true_eq] at h
    exact h.2.2.1
  simp [«ходШага»,live,hw,malformed l h]
  split <;> simp [«Прогон».«беда»]
  split <;> simp

def rejects (b : List String) : Bool :=
  b.contains "ход цель" && b.contains "ход конец" && b.any invalid

theorem rejected (b : List String) (h : rejects b = true) :
    ∃ l ∈ b, «слово» l 3 = "соседи" ∧ ∀ (p : «Прогон») (o : «Обст»), p.«идёт» = true →
      («ходШага» p l o).«оборван» = true ∧ («ходШага» p l o).«беды» ≠ [] := by
  simp only [rejects,Bool.and_eq_true,List.any_eq_true] at h
  obtain ⟨l,hl,hi⟩ := h.2
  refine ⟨l,hl,?_,fails l hi⟩
  simp only [invalid,Bool.and_eq_true,decide_eq_true_eq] at hi
  exact hi.2.2.1

#guard rejects ["ход цель","ход 2 соседи ⟨свёртка пустой список начиная с x как a и b → a плюс b⟩","ход конец"]
#guard !rejects ["ход цель","ход 1 соседи ⟨x плюс y⟩","ход конец"]
#guard !rejects ["ход цель","ход 1 соседи ⟨x умножить на y⟩","ход конец"]
#guard !rejects ["ход цель","ход 2 закрыть тождеством","ход конец"]
#guard !rejects ["ход 1 соседи ⟨x⟩"]

end «Второй».Neighbor
