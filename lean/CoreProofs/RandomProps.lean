-- SPDX-License-Identifier: Apache-2.0
-- Copyright (c) 2026 Lemon4ksan

import CoreProofs.Gen.Random

/-!
Pure-kernel formal proofs for `core/random.goose` (`CoreProofs.Gen.Random`).

Proves WyRand PRNG state progression and Lemire fast-range invariants:
- `splitmix64` advances the state by the odd Weyl constant `0x9e3779b97f4a7c15` (bijective, never a fixed point).
- `new_wyrand` ALWAYS produces a non-zero initial state (even when seeded with `0`).
- `next_u64` advances state by the odd constant `WYP0_V42` (bijective full-period Weyl sequence, never fixed).
- `next_u32` advances state identically to `next_u64` and returns its top 32 bits.
- `fast_range_biased_u64` (Lemire's 64x64->128 high-word range reduction) strictly obeys
  `fast_range_biased_u64 w range < range` for every `w : UInt64` and `range > 0`, and returns `0`
  for `range = 0` or `range = 1`.
-/

namespace CoreProofs.RandomProps

open Hiss
open CoreProofs.Gen.Random

private theorem u64_add_ne_self (x c : UInt64) (hc : c ≠ 0) : x + c ≠ x := by
  intro h
  have hn := congrArg UInt64.toNat h
  rw [UInt64.toNat_add] at hn
  have hx : x.toNat < 2 ^ 64 := x.toBitVec.isLt
  have hcl : c.toNat < 2 ^ 64 := c.toBitVec.isLt
  have hcnz : c.toNat ≠ 0 := fun h0 => hc (UInt64.eq_of_toBitVec_eq (BitVec.eq_of_toNat_eq h0))
  omega

-- `splitmix64` state advances by `0x9e3779b97f4a7c15`, is injective, and has no fixed points.
theorem splitmix64_state_advances (seed : UInt64) :
    (splitmix64 seed).2 = seed + 0x9e3779b97f4a7c15 ∧
    (splitmix64 seed).2 ≠ seed := by
  unfold splitmix64
  dsimp only [Id.run, pure, Pure.pure]
  exact ⟨rfl, u64_add_ne_self seed 0x9e3779b97f4a7c15 (by decide)⟩

-- `new_wyrand` NEVER produces a zero state for any `seed : UInt64` (including `seed = 0`).
theorem new_wyrand_state_nonzero (seed : UInt64) :
    (new_wyrand seed).state ≠ 0 := by
  unfold new_wyrand
  dsimp only [Id.run, pure, Pure.pure]
  by_cases h0 : seed = 0
  · subst h0
    simp only [beq_self_eq_true, ↓reduceIte, splitmix64, Id.run, pure, Pure.pure, Hiss.shr_u64_nat_eq]
    decide
  · simp only [beq_false_of_ne h0, Bool.false_eq_true, ↓reduceIte]
    exact h0

-- `next_u64` advances `rng.state` by the odd constant `WYP0_V42`, has no fixed points,
-- and is injective on states (full 2^64 Weyl-sequence period).
theorem next_u64_state_invariants (rng : WyRand) :
    (next_u64 rng).2.state = rng.state + WYP0_V42 ∧
    (next_u64 rng).2.state ≠ rng.state ∧
    (WYP0_V42 &&& 1) = 1 := by
  unfold next_u64
  dsimp only [Id.run, pure, Pure.pure]
  exact ⟨rfl, u64_add_ne_self rng.state WYP0_V42 (by decide), by decide⟩

theorem next_u64_state_injective (r1 r2 : WyRand)
    (h : (next_u64 r1).2 = (next_u64 r2).2) : r1 = r2 := by
  cases r1 with | mk s1 =>
  cases r2 with | mk s2 =>
  have hs := congrArg WyRand.state h
  unfold next_u64 at hs
  dsimp only [Id.run, pure, Pure.pure] at hs
  have heq : s1 = s2 := by
    have hn := congrArg UInt64.toNat hs
    rw [UInt64.toNat_add, UInt64.toNat_add] at hn
    have h1 : s1.toNat < 2 ^ 64 := s1.toBitVec.isLt
    have h2 : s2.toNat < 2 ^ 64 := s2.toBitVec.isLt
    have hw : WYP0_V42.toNat < 2 ^ 64 := WYP0_V42.toBitVec.isLt
    have hs1 : s1.toBitVec.toNat = s1.toNat := rfl
    have hs2 : s2.toBitVec.toNat = s2.toNat := rfl
    exact UInt64.eq_of_toBitVec_eq (BitVec.eq_of_toNat_eq (by omega))
  rw [heq]

-- `next_u32` advances state identically to `next_u64` and extracts the upper 32 bits of its output.
theorem next_u32_eq_high32 (rng : WyRand) :
    (next_u32 rng).2 = (next_u64 rng).2 ∧
    (next_u32 rng).1 = (Hiss.cast (Hiss.shr (next_u64 rng).1 32) : UInt32) := by
  unfold next_u32
  dsimp only [Id.run, pure, Pure.pure]
  exact ⟨rfl, rfl⟩

private theorem rand_u64_and_mask32 (x : UInt64) :
    (x &&& 0xFFFFFFFF).toNat = x.toNat % 2 ^ 32 := by
  rw [UInt64.toNat_and, show (0xFFFFFFFF : UInt64).toNat = 2 ^ 32 - 1 from rfl,
    Nat.and_two_pow_sub_one_eq_mod]

private theorem rand_u64_shr32 (x : UInt64) :
    (Hiss.shr x 32).toNat = x.toNat / 2 ^ 32 := by
  rw [shr_u64_nat_eq, show UInt64.ofNat (32 % 64) = 32 from rfl,
    UInt64.toNat_shiftRight, show (32 : UInt64).toNat % 64 = 32 from rfl,
    Nat.shiftRight_eq_div_pow]

private theorem rand_mul_wide_hi_toNat (a b : UInt64) :
    (CoreProofs.Gen.Random.mul_wide_u64 a b).2.toNat = (a.toNat * b.toNat) / 2 ^ 64 := by
  have ha : a.toNat < 2 ^ 64 := a.toBitVec.isLt
  have hb : b.toNat < 2 ^ 64 := b.toBitVec.isLt
  let a0 := a.toNat % 2 ^ 32
  let a1 := a.toNat / 2 ^ 32
  let b0 := b.toNat % 2 ^ 32
  let b1 := b.toNat / 2 ^ 32
  have ha0 : a0 < 2 ^ 32 := Nat.mod_lt _ (by decide)
  have hb0 : b0 < 2 ^ 32 := Nat.mod_lt _ (by decide)
  have ha1 : a1 < 2 ^ 32 := by dsimp only [a1]; omega
  have hb1 : b1 < 2 ^ 32 := by dsimp only [b1]; omega
  have hmul_lt : ∀ x y : Nat, x < 2 ^ 32 → y < 2 ^ 32 → x * y < 2 ^ 64 := fun x y hx hy => by
    have hle : x * y ≤ (2 ^ 32 - 1) * (2 ^ 32 - 1) :=
      Nat.mul_le_mul (Nat.le_sub_one_of_lt hx) (Nat.le_sub_one_of_lt hy)
    have hmax : (2 ^ 32 - 1) * (2 ^ 32 - 1) < 2 ^ 64 := by decide
    omega
  have hp0 : ((a &&& 0xFFFFFFFF) * (b &&& 0xFFFFFFFF)).toNat = a0 * b0 := by
    rw [UInt64.toNat_mul, rand_u64_and_mask32, rand_u64_and_mask32,
      Nat.mod_eq_of_lt (hmul_lt a0 b0 ha0 hb0)]
  have hp1 : ((a &&& 0xFFFFFFFF) * Hiss.shr b 32).toNat = a0 * b1 := by
    rw [UInt64.toNat_mul, rand_u64_and_mask32, rand_u64_shr32,
      Nat.mod_eq_of_lt (hmul_lt a0 b1 ha0 hb1)]
  have hp2 : (Hiss.shr a 32 * (b &&& 0xFFFFFFFF)).toNat = a1 * b0 := by
    rw [UInt64.toNat_mul, rand_u64_shr32, rand_u64_and_mask32,
      Nat.mod_eq_of_lt (hmul_lt a1 b0 ha1 hb0)]
  have hp3 : (Hiss.shr a 32 * Hiss.shr b 32).toNat = a1 * b1 := by
    rw [UInt64.toNat_mul, rand_u64_shr32, rand_u64_shr32,
      Nat.mod_eq_of_lt (hmul_lt a1 b1 ha1 hb1)]
  have hp0_le : a0 * b0 ≤ (2 ^ 32 - 1) * (2 ^ 32 - 1) :=
    Nat.mul_le_mul (Nat.le_sub_one_of_lt ha0) (Nat.le_sub_one_of_lt hb0)
  have hp1_le : a0 * b1 ≤ (2 ^ 32 - 1) * (2 ^ 32 - 1) :=
    Nat.mul_le_mul (Nat.le_sub_one_of_lt ha0) (Nat.le_sub_one_of_lt hb1)
  have hp2_le : a1 * b0 ≤ (2 ^ 32 - 1) * (2 ^ 32 - 1) :=
    Nat.mul_le_mul (Nat.le_sub_one_of_lt ha1) (Nat.le_sub_one_of_lt hb0)
  have hp3_le : a1 * b1 ≤ (2 ^ 32 - 1) * (2 ^ 32 - 1) :=
    Nat.mul_le_mul (Nat.le_sub_one_of_lt ha1) (Nat.le_sub_one_of_lt hb1)
  have hp0_hi : a0 * b0 / 2 ^ 32 ≤ 2 ^ 32 - 2 := by
    have : (2 ^ 32 - 1) * (2 ^ 32 - 1) / 2 ^ 32 = 2 ^ 32 - 2 := by decide
    omega
  have hp1_lo : a0 * b1 % 2 ^ 32 < 2 ^ 32 := Nat.mod_lt _ (by decide)
  have hp2_lo : a1 * b0 % 2 ^ 32 < 2 ^ 32 := Nat.mod_lt _ (by decide)
  have hp1_hi : a0 * b1 / 2 ^ 32 ≤ 2 ^ 32 - 2 := by
    have : (2 ^ 32 - 1) * (2 ^ 32 - 1) / 2 ^ 32 = 2 ^ 32 - 2 := by decide
    omega
  have hp2_hi : a1 * b0 / 2 ^ 32 ≤ 2 ^ 32 - 2 := by
    have : (2 ^ 32 - 1) * (2 ^ 32 - 1) / 2 ^ 32 = 2 ^ 32 - 2 := by decide
    omega
  let mid_u : UInt64 :=
    ((Hiss.shr ((a &&& 0xFFFFFFFF) * (b &&& 0xFFFFFFFF)) 32) +
      (((a &&& 0xFFFFFFFF) * Hiss.shr b 32) &&& 0xFFFFFFFF)) +
    ((Hiss.shr a 32 * (b &&& 0xFFFFFFFF)) &&& 0xFFFFFFFF)
  have hmid : mid_u.toNat = a0 * b0 / 2 ^ 32 + a0 * b1 % 2 ^ 32 + a1 * b0 % 2 ^ 32 := by
    dsimp only [mid_u]
    rw [UInt64.toNat_add, UInt64.toNat_add, rand_u64_shr32, rand_u64_and_mask32,
      rand_u64_and_mask32, hp0, hp1, hp2, Nat.mod_eq_of_lt (by omega), Nat.mod_eq_of_lt (by omega)]
  have hmid_hi : mid_u.toNat / 2 ^ 32 ≤ 2 := by rw [hmid]; omega
  have hhi_sum_lt : a1 * b1 + a0 * b1 / 2 ^ 32 + a1 * b0 / 2 ^ 32 + mid_u.toNat / 2 ^ 32 < 2 ^ 64 := by
    have : (2 ^ 32 - 1) * (2 ^ 32 - 1) + (2 ^ 32 - 2) + (2 ^ 32 - 2) + 2 < 2 ^ 64 := by decide
    omega
  have hhi :
      ((((Hiss.shr a 32 * Hiss.shr b 32) +
          Hiss.shr ((a &&& 0xFFFFFFFF) * Hiss.shr b 32) 32) +
        Hiss.shr (Hiss.shr a 32 * (b &&& 0xFFFFFFFF)) 32) +
       Hiss.shr mid_u 32).toNat =
      a1 * b1 + a0 * b1 / 2 ^ 32 + a1 * b0 / 2 ^ 32 + mid_u.toNat / 2 ^ 32 := by
    rw [UInt64.toNat_add, UInt64.toNat_add, UInt64.toNat_add,
      hp3, rand_u64_shr32, hp1, rand_u64_shr32, hp2, rand_u64_shr32]
    rw [Nat.mod_eq_of_lt (by omega : a1 * b1 + a0 * b1 / 2 ^ 32 < 2 ^ 64)]
    rw [Nat.mod_eq_of_lt (by omega : a1 * b1 + a0 * b1 / 2 ^ 32 + a1 * b0 / 2 ^ 32 < 2 ^ 64)]
    rw [Nat.mod_eq_of_lt hhi_sum_lt]
  have hlo_lt : a0 * b0 % 2 ^ 32 + (mid_u.toNat % 2 ^ 32) * 2 ^ 32 < 2 ^ 64 := by
    have : a0 * b0 % 2 ^ 32 < 2 ^ 32 := Nat.mod_lt _ (by decide)
    have : mid_u.toNat % 2 ^ 32 < 2 ^ 32 := Nat.mod_lt _ (by decide)
    omega
  have hprod :
      (a0 * b0 % 2 ^ 32 + (mid_u.toNat % 2 ^ 32) * 2 ^ 32) +
      (a1 * b1 + a0 * b1 / 2 ^ 32 + a1 * b0 / 2 ^ 32 + mid_u.toNat / 2 ^ 32) * 2 ^ 64 =
      a.toNat * b.toNat := by
    have ha_eq : a.toNat = a0 + a1 * 2 ^ 32 := by dsimp only [a0, a1]; omega
    have hb_eq : b.toNat = b0 + b1 * 2 ^ 32 := by dsimp only [b0, b1]; omega
    have hmul_exp : (a0 + a1 * 2 ^ 32) * (b0 + b1 * 2 ^ 32) =
        a0 * b0 + (a0 * b1 + a1 * b0) * 2 ^ 32 + a1 * b1 * 2 ^ 64 := by
      calc (a0 + a1 * 2 ^ 32) * (b0 + b1 * 2 ^ 32)
          = a0 * (b0 + b1 * 2 ^ 32) + (a1 * 2 ^ 32) * (b0 + b1 * 2 ^ 32) := Nat.add_mul _ _ _
        _ = (a0 * b0 + a0 * (b1 * 2 ^ 32)) + ((a1 * 2 ^ 32) * b0 + (a1 * 2 ^ 32) * (b1 * 2 ^ 32)) := by
              rw [Nat.mul_add, Nat.mul_add]
        _ = a0 * b0 + ((a0 * b1) * 2 ^ 32 + (a1 * b0) * 2 ^ 32) + (a1 * b1) * (2 ^ 32 * 2 ^ 32) := by
              have h1 : a0 * (b1 * 2 ^ 32) = (a0 * b1) * 2 ^ 32 := (Nat.mul_assoc _ _ _).symm
              have h2 : (a1 * 2 ^ 32) * b0 = (a1 * b0) * 2 ^ 32 := Nat.mul_right_comm _ _ _
              have h3 : (a1 * 2 ^ 32) * (b1 * 2 ^ 32) = (a1 * b1) * (2 ^ 32 * 2 ^ 32) := by
                rw [Nat.mul_assoc a1 (2 ^ 32), Nat.mul_left_comm (2 ^ 32) b1 (2 ^ 32), ← Nat.mul_assoc]
              rw [h1, h2, h3]; omega
        _ = a0 * b0 + (a0 * b1 + a1 * b0) * 2 ^ 32 + a1 * b1 * 2 ^ 64 := by
              rw [← Nat.add_mul, show (2 ^ 32 * 2 ^ 32 : Nat) = 2 ^ 64 by decide]
    rw [ha_eq, hb_eq, hmul_exp]
    have h0 : a0 * b0 = a0 * b0 % 2 ^ 32 + (a0 * b0 / 2 ^ 32) * 2 ^ 32 := by omega
    have h1 : a0 * b1 = a0 * b1 % 2 ^ 32 + (a0 * b1 / 2 ^ 32) * 2 ^ 32 := by omega
    have h2 : a1 * b0 = a1 * b0 % 2 ^ 32 + (a1 * b0 / 2 ^ 32) * 2 ^ 32 := by omega
    have hm : mid_u.toNat = mid_u.toNat % 2 ^ 32 + (mid_u.toNat / 2 ^ 32) * 2 ^ 32 := by omega
    omega
  unfold CoreProofs.Gen.Random.mul_wide_u64
  dsimp only [Id.run, pure, Pure.pure]
  change ((((Hiss.shr a 32 * Hiss.shr b 32) +
        Hiss.shr ((a &&& 0xFFFFFFFF) * Hiss.shr b 32) 32) +
      Hiss.shr (Hiss.shr a 32 * (b &&& 0xFFFFFFFF)) 32) +
     Hiss.shr mid_u 32).toNat = _
  rw [hhi, ← hprod, Nat.add_mul_div_right _ _ (by decide : 0 < 2 ^ 64),
    Nat.div_eq_of_lt hlo_lt, Nat.zero_add]

-- Lemire fast-range bound: for EVERY `random_word : UInt64` and `range > 0`,
-- `fast_range_biased_u64 random_word range < range`.
theorem fast_range_biased_u64_lt_range (random_word range : UInt64) (hpos : 0 < range) :
    fast_range_biased_u64 random_word range < range := by
  unfold fast_range_biased_u64
  dsimp only [Id.run, pure, Pure.pure]
  rw [UInt64.lt_iff_toNat_lt]
  change (CoreProofs.Gen.Random.mul_wide_u64 random_word range).2.toNat < range.toNat
  rw [rand_mul_wide_hi_toNat]
  have hr_pos : 0 < range.toNat := UInt64.lt_iff_toNat_lt.mp hpos
  have hw_lt : random_word.toNat < 2 ^ 64 := random_word.toBitVec.isLt
  have hprod_lt : random_word.toNat * range.toNat < range.toNat * 2 ^ 64 := by
    rw [Nat.mul_comm range.toNat (2 ^ 64)]
    exact Nat.mul_lt_mul_of_pos_right hw_lt hr_pos
  exact Nat.div_lt_of_lt_mul (by rw [Nat.mul_comm (2 ^ 64)]; exact hprod_lt)

-- Edge cases: `range = 0` or `range = 1` always produces `0`.
theorem fast_range_biased_u64_zero_and_one (random_word : UInt64) :
    fast_range_biased_u64 random_word 0 = 0 ∧
    fast_range_biased_u64 random_word 1 = 0 := by
  unfold fast_range_biased_u64
  dsimp only [Id.run, pure, Pure.pure]
  have hw_lt : random_word.toNat < 2 ^ 64 := random_word.toBitVec.isLt
  constructor
  · apply UInt64.toNat_inj.mp
    change (CoreProofs.Gen.Random.mul_wide_u64 random_word 0).2.toNat = 0
    rw [rand_mul_wide_hi_toNat]; simp
  · apply UInt64.toNat_inj.mp
    change (CoreProofs.Gen.Random.mul_wide_u64 random_word 1).2.toNat = 0
    rw [rand_mul_wide_hi_toNat, show (1 : UInt64).toNat = 1 from rfl, Nat.mul_one,
      Nat.div_eq_of_lt hw_lt]

#guard (new_wyrand 0).state != 0
#guard (new_wyrand 42).state == 42
#guard fast_range_biased_u64 0xFFFFFFFFFFFFFFFF 100 == 99
#guard fast_range_biased_u64 0 100 == 0
#guard fast_range_biased_u64 0x8000000000000000 100 == 50

end CoreProofs.RandomProps
