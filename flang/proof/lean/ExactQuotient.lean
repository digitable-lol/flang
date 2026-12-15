import Std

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

end Flang.ExactQuotient
