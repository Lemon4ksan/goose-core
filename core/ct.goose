// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// Constant-time branchless arithmetic, bit masking, bounds clamping, and slice equality.
namespace goose_core;

import std;

// Fundamental integer boundary constants.
const U32_MAX: u32 = 0xFFFFFFFF;
const U64_MAX: u64 = 0xFFFFFFFFFFFFFFFF;
const I32_MIN: i32 = -2147483647 - 1;
const I32_MAX: i32 = 2147483647;
const I64_MIN: i64 = -9223372036854775807 - 1;
const I64_MAX: i64 = 9223372036854775807;

// Returns 1 if x == 0, 0 otherwise (branchless 32-bit).
checkfree inline fn ct_is_zero_u32(x: u32) -> u32 {
    return 1 ^ (((x | (0 - x)) >> 31) & 1);
}

// Returns 1 if x == 0, 0 otherwise (branchless 64-bit).
checkfree inline fn ct_is_zero_u64(x: u64) -> u64 {
    return 1 ^ (((x | (0 - x)) >> 63) & 1);
}

// Returns 1 if a == b, 0 otherwise (branchless 32-bit).
checkfree inline fn ct_eq_u32(a: u32, b: u32) -> u32 {
    let diff = a ^ b;
    return 1 ^ (((diff | (0 - diff)) >> 31) & 1);
}

// Returns 1 if a == b, 0 otherwise (branchless 64-bit).
checkfree inline fn ct_eq_u64(a: u64, b: u64) -> u64 {
    let diff = a ^ b;
    return 1 ^ (((diff | (0 - diff)) >> 63) & 1);
}

// Returns 1 if a < b, 0 otherwise (branchless unsigned 32-bit comparison).
checkfree inline fn ct_lt_u32(a: u32, b: u32) -> u32 {
    let diff = a - b;
    let bit = ((~a & b) | ((~a ^ b) & diff)) >> 31;
    return bit & 1;
}

// Returns 1 if a < b, 0 otherwise (branchless unsigned 64-bit comparison).
checkfree inline fn ct_lt_u64(a: u64, b: u64) -> u64 {
    let diff = a - b;
    let bit = ((~a & b) | ((~a ^ b) & diff)) >> 63;
    return bit & 1;
}

// Creates an all-ones mask (0xFFFFFFFF) if bit == 1, or 0 if bit == 0.
checkfree inline fn ct_mask_u32(bit: u32) -> u32 {
    return 0 - (bit & 1);
}

// Creates an all-ones mask (0xFFFFFFFFFFFFFFFF) if bit == 1, or 0 if bit == 0.
checkfree inline fn ct_mask_u64(bit: u64) -> u64 {
    return 0 - (bit & 1);
}

// Branchless multiplexer: returns if_true when mask is ~0, if_false when mask is 0.
checkfree inline fn ct_select_u32(mask: u32, if_true: u32, if_false: u32) -> u32 {
    return (if_false & (~mask)) | (if_true & mask);
}

// Branchless multiplexer: returns if_true when mask is ~0, if_false when mask is 0.
checkfree inline fn ct_select_u64(mask: u64, if_true: u64, if_false: u64) -> u64 {
    return (if_false & (~mask)) | (if_true & mask);
}

// Branchless unsigned minimum (64-bit).
checkfree inline fn ct_min_u64(a: u64, b: u64) -> u64 {
    let mask = ct_mask_u64(ct_lt_u64(a, b));
    return ct_select_u64(mask, a, b);
}

// Branchless unsigned maximum (64-bit).
checkfree inline fn ct_max_u64(a: u64, b: u64) -> u64 {
    let mask = ct_mask_u64(ct_lt_u64(b, a));
    return ct_select_u64(mask, a, b);
}

// Branchless signed minimum (64-bit).
// Subtracts in wrapping u64 and folds (a ^ b) into the sign bit so extreme pairs
// such as I64_MIN and 1 do not trigger signed overflow aborts.
checkfree inline fn ct_min_i64(a: i64, b: i64) -> i64 {
    let ua = a as! u64;
    let ub = b as! u64;
    let diff = (ua - ub) as! i64;
    let s = ((diff ^ ((a ^ b) & (diff ^ a))) >> 63) & 1;
    let mask = ct_mask_u64(s as! u64);
    return ct_select_u64(mask, ua, ub) as! i64;
}

// Branchless signed maximum (64-bit).
// Subtracts in wrapping u64 and folds (a ^ b) into the sign bit so extreme pairs
// such as I64_MIN and 1 do not trigger signed overflow aborts.
checkfree inline fn ct_max_i64(a: i64, b: i64) -> i64 {
    let ua = a as! u64;
    let ub = b as! u64;
    let diff = (ub - ua) as! i64;
    let s = ((diff ^ ((a ^ b) & (diff ^ b))) >> 63) & 1;
    let mask = ct_mask_u64(s as! u64);
    return ct_select_u64(mask, ua, ub) as! i64;
}

// Branchless absolute value for i64 in wrapping u64 so I64_MIN does not abort.
checkfree inline fn ct_abs_i64(x: i64) -> i64 {
    let mask = x >> 63;
    let ux = x as! u64;
    let umask = mask as! u64;
    return ((ux ^ umask) - umask) as! i64;
}

// Clamps signed 64-bit value into [low, high] without branches.
checkfree inline fn clamp_i64(val: i64, low: i64, high: i64) -> i64 {
    return ct_min_i64(ct_max_i64(val, low), high);
}

// Clamps unsigned 64-bit value into [low, high] without branches.
checkfree inline fn clamp_u64(val: u64, low: u64, high: u64) -> u64 {
    return ct_min_u64(ct_max_u64(val, low), high);
}

// Best-effort pure-Goose byte slice equality check without short-circuit returns.
// SECURITY NOTE: Pure Goose has no compiler optimization barrier (`ct_barrier`), so
// optimizing backends may still rewrite this loop; do NOT use `ct_eq_bytes` for
// cryptographic MAC, HMAC, AEAD tag, or secret digest verification. Use a
// barrier-hardened cryptographic comparison primitive instead.
checkfree fn ct_eq_bytes(a: const u8[:], b: const u8[:]) -> bool {
    guard a.len == b.len else { return false; }
    var diff: u8 = 0;
    for i in a.len {
        diff = diff | (a[i] ^ b[i]);
    }
    return diff == 0;
}
