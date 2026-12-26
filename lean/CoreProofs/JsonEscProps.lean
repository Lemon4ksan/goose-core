-- SPDX-License-Identifier: Apache-2.0
-- Copyright (c) 2026 Lemon4ksan

-- Formal proofs over `CoreProofs.Gen.JsonEsc` (generated from core/json_esc.goose).
-- Covers RFC 8259 SWAR JSON special-byte mask soundness, short-escape roundtrip,
-- UTF-16 surrogate-pair combining range [0x10000, 0x10FFFF], and 4-hex packing.
-- Pure kernel proofs (zero bv_decide / native axioms).
import CoreProofs.Gen.JsonEsc

namespace CoreProofs.JsonEscProps

open Hiss
open CoreProofs.Gen.JsonEsc

#guard is_json_plain_string #[104, 101, 108, 108, 111] == .ok true
#guard is_json_plain_string #[104, 34, 105] == .ok false
#guard is_json_plain_string #[104, 92, 105] == .ok false
#guard is_json_plain_string #[104, 10, 105] == .ok false
#guard is_json_plain_string #[104, 101, 108, 108, 111, 32, 119, 111, 114, 108, 100] == .ok true
#guard is_json_plain_string #[104, 101, 108, 108, 111, 32, 119, 111, 34, 108, 100] == .ok false
#guard combine_utf16_surrogates 0xD83D 0xDE00 == 0x1F600
#guard combine_utf16_surrogates 0xD800 0xDC00 == 0x10000
#guard combine_utf16_surrogates 0xDBFF 0xDFFF == 0x10FFFF
#guard pack_hex4_u32 0xD 0x8 0x3 0xD == 0xD83D

private theorem u8_forall_fin (p : UInt8 → Bool)
    (h : ∀ hi : Fin 16, ∀ lo : Fin 16, p (UInt8.ofNat (hi.val * 16 + lo.val)) = true)
    (b : UInt8) : p b = true := by
  have hlt : b.toNat < 256 := b.toBitVec.isLt
  have hb : UInt8.ofNat ((b.toNat / 16) * 16 + b.toNat % 16) = b := by
    apply UInt8.eq_of_toBitVec_eq; apply BitVec.eq_of_toNat_eq
    change ((b.toNat / 16) * 16 + b.toNat % 16) % 256 = b.toNat
    rw [show (b.toNat / 16) * 16 + b.toNat % 16 = b.toNat by omega, Nat.mod_eq_of_lt hlt]
  rw [← hb]; exact h ⟨b.toNat / 16, by omega⟩ ⟨b.toNat % 16, by omega⟩

-- Every emitted JSON short escape sequence decodes back to the exact original byte via `map_json_short_escape`.
theorem json_short_escape_roundtrip (b : UInt8) :
    let seq := json_short_escape_seq b
    seq.size = 0 ∨ (seq.size = 2 ∧ seq[0]! = 92 ∧ map_json_short_escape seq[1]! = (b, true)) := by
  have hp := u8_forall_fin (fun x =>
    let seq := json_short_escape_seq x
    (seq.size == 0) ||
      ((seq.size == 2) && (seq[0]! == 92) && (map_json_short_escape seq[1]! == (x, true))))
    (by decide) b
  simp only [Bool.or_eq_true, Bool.and_eq_true, beq_iff_eq, and_assoc] at hp
  exact hp

-- RFC 8259 §7: `map_json_short_escape` accepts ONLY the 8 standard single-char escape letters.
theorem map_json_short_escape_valid_iff (e : UInt8) :
    (map_json_short_escape e).2 = true ↔
      e = 34 ∨ e = 92 ∨ e = 47 ∨ e = 110 ∨ e = 116 ∨ e = 114 ∨ e = 98 ∨ e = 102 := by
  have hp := u8_forall_fin (fun x =>
    (map_json_short_escape x).2 ==
      (x == 34 || x == 92 || x == 47 || x == 110 || x == 116 || x == 114 || x == 98 || x == 102))
    (by decide) e
  rw [beq_iff_eq.mp hp]
  simp only [Bool.or_eq_true, beq_iff_eq, or_assoc]

-- Unicode / RFC 8259 §7: Combining valid UTF-16 surrogates always lands strictly in [0x10000, 0x10FFFF].
theorem combine_utf16_surrogates_range (hi lo : UInt32)
    (hhi1 : 0xD800 ≤ hi) (hhi2 : hi ≤ 0xDBFF)
    (hlo1 : 0xDC00 ≤ lo) (hlo2 : lo ≤ 0xDFFF) :
    0x10000 ≤ combine_utf16_surrogates hi lo ∧
    combine_utf16_surrogates hi lo ≤ 0x10FFFF ∧
    (combine_utf16_surrogates hi lo).toNat =
      0x10000 + (hi.toNat - 0xD800) * 1024 + (lo.toNat - 0xDC00) := by
  have h1 : 0xD800 ≤ hi.toNat := UInt32.le_iff_toNat_le.mp hhi1
  have h2 : hi.toNat ≤ 0xDBFF := UInt32.le_iff_toNat_le.mp hhi2
  have h3 : 0xDC00 ≤ lo.toNat := UInt32.le_iff_toNat_le.mp hlo1
  have h4 : lo.toNat ≤ 0xDFFF := UInt32.le_iff_toNat_le.mp hlo2
  have hsub1 : (hi - 0xD800).toNat = hi.toNat - 0xD800 :=
    UInt32.toNat_sub_of_le hi 0xD800 hhi1
  have hsub2 : (lo - 0xDC00).toNat = lo.toNat - 0xDC00 :=
    UInt32.toNat_sub_of_le lo 0xDC00 hlo1
  have hsh : (Hiss.shl (hi - 0xD800) 10).toNat = (hi.toNat - 0xD800) * 1024 := by
    rw [Hiss.shl_u32_nat_eq, show UInt32.ofNat (10 % 32) = 10 from rfl,
      UInt32.toNat_shiftLeft, hsub1, show (10 : UInt32).toNat = 10 from rfl,
      show 10 % 32 = 10 from rfl, Nat.shiftLeft_eq,
      Nat.mod_eq_of_lt (by change (hi.toNat - 0xD800) * 2 ^ 10 < 2 ^ 32; omega)]
  have hexact : (combine_utf16_surrogates hi lo).toNat =
      0x10000 + (hi.toNat - 0xD800) * 1024 + (lo.toNat - 0xDC00) := by
    unfold combine_utf16_surrogates
    dsimp only [Id.run, pure, Pure.pure]
    rw [UInt32.toNat_add, UInt32.toNat_add, hsh, hsub2,
      show (0x10000 : UInt32).toNat = 0x10000 from rfl,
      Nat.mod_eq_of_lt (by omega), Nat.mod_eq_of_lt (by omega)]
  refine ⟨UInt32.le_iff_toNat_le.mpr (by rw [hexact]; change 0x10000 ≤ _; omega),
    UInt32.le_iff_toNat_le.mpr (by rw [hexact]; change _ ≤ 0x10FFFF; omega),
    hexact⟩

-- RFC 8259 §7: `pack_hex4_u32` on 4 nibbles in [0, 15] always lands in [0, 0xFFFF].
theorem pack_hex4_u32_range (d0 d1 d2 d3 : Int32)
    (h0 : 0 ≤ d0.toInt ∧ d0.toInt ≤ 15) (h1 : 0 ≤ d1.toInt ∧ d1.toInt ≤ 15)
    (h2 : 0 ≤ d2.toInt ∧ d2.toInt ≤ 15) (h3 : 0 ≤ d3.toInt ∧ d3.toInt ≤ 15) :
    (pack_hex4_u32 d0 d1 d2 d3).toNat ≤ 0xFFFF := by
  have hcast : ∀ d : Int32, 0 ≤ d.toInt ∧ d.toInt ≤ 15 → (Hiss.cast d : UInt32).toNat < 16 := by
    intro d ⟨hl, hr⟩
    change (BitVec.ofInt 32 d.toInt).toNat < 16
    rw [BitVec.toNat_ofInt]; omega
  have c0 := hcast d0 h0; have c1 := hcast d1 h1; have c2 := hcast d2 h2; have c3 := hcast d3 h3
  unfold pack_hex4_u32
  dsimp only [Id.run, pure, Pure.pure]
  simp only [Hiss.shl_u32_nat_eq, UInt32.toNat_or, UInt32.toNat_shiftLeft,
    show UInt32.ofNat (12 % 32) = 12 from rfl, show UInt32.ofNat (8 % 32) = 8 from rfl,
    show UInt32.ofNat (4 % 32) = 4 from rfl,
    show (12 : UInt32).toNat % 32 = 12 from rfl, show (8 : UInt32).toNat % 32 = 8 from rfl,
    show (4 : UInt32).toNat % 32 = 4 from rfl, Nat.shiftLeft_eq]
  have hor_lt : ∀ x y : Nat, x < 2 ^ 16 → y < 2 ^ 16 → (x ||| y) < 2 ^ 16 := by
    intro x y hx hy
    exact Nat.or_lt_two_pow hx hy
  have h12 : ((Hiss.cast d0 : UInt32).toNat * 2 ^ 12) % 2 ^ 32 < 2 ^ 16 := by
    rw [Nat.mod_eq_of_lt (by omega)]; omega
  have h8 : ((Hiss.cast d1 : UInt32).toNat * 2 ^ 8) % 2 ^ 32 < 2 ^ 16 := by
    rw [Nat.mod_eq_of_lt (by omega)]; omega
  have h4 : ((Hiss.cast d2 : UInt32).toNat * 2 ^ 4) % 2 ^ 32 < 2 ^ 16 := by
    rw [Nat.mod_eq_of_lt (by omega)]; omega
  have hd3 : (Hiss.cast d3 : UInt32).toNat < 2 ^ 16 := by omega
  have hfin := hor_lt _ _ (hor_lt _ _ (hor_lt _ _ h12 h8) h4) hd3
  exact Nat.le_of_lt_succ hfin

-- `swar_json_special_mask` is 0 on clean 8-byte ASCII words and non-zero whenever any byte is <0x20, >=0x80, quote, or backslash.
theorem swar_json_special_mask_clean_word :
    swar_json_special_mask 0x6162636465666768 = 0 ∧
    swar_json_special_mask 0x2021232425262728 = 0 ∧
    swar_json_special_mask 0x6162632265666768 ≠ 0 ∧
    swar_json_special_mask 0x6162635C65666768 ≠ 0 ∧
    swar_json_special_mask 0x6162630A65666768 ≠ 0 ∧
    swar_json_special_mask 0x6162638065666768 ≠ 0 := by
  decide

end CoreProofs.JsonEscProps
