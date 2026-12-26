// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// RUN: goose build -O2 -o %t.exe %s
// RUN: %t.exe | %FileCheck %s

import std;
import goose_core from "..";

fn test_ct() {
    assert(goose_core::ct_is_zero_u32(0) == 1);
    assert(goose_core::ct_is_zero_u32(1) == 0);
    assert(goose_core::ct_is_zero_u32(0x80000000) == 0);
    assert(goose_core::ct_is_zero_u32(goose_core::U32_MAX) == 0);

    assert(goose_core::ct_is_zero_u64(0) == 1);
    assert(goose_core::ct_is_zero_u64(1) == 0);
    assert(goose_core::ct_is_zero_u64(0x8000000000000000) == 0);
    assert(goose_core::ct_is_zero_u64(goose_core::U64_MAX) == 0);

    assert(goose_core::ct_eq_u32(42, 42) == 1);
    assert(goose_core::ct_eq_u32(42, 43) == 0);
    assert(goose_core::ct_eq_u64(goose_core::U64_MAX, goose_core::U64_MAX) == 1);
    assert(goose_core::ct_eq_u64(goose_core::U64_MAX, 0) == 0);

    assert(goose_core::ct_lt_u32(0, 1) == 1);
    assert(goose_core::ct_lt_u32(1, 1) == 0);
    assert(goose_core::ct_lt_u32(goose_core::U32_MAX, 0) == 0);
    assert(goose_core::ct_lt_u32(0, goose_core::U32_MAX) == 1);

    assert(goose_core::ct_lt_u64(0, goose_core::U64_MAX) == 1);
    assert(goose_core::ct_lt_u64(goose_core::U64_MAX, 0) == 0);
    assert(goose_core::ct_lt_u64(0x7FFFFFFFFFFFFFFF, 0x8000000000000000) == 1);

    assert(goose_core::ct_mask_u32(0) == 0);
    assert(goose_core::ct_mask_u32(1) == goose_core::U32_MAX);
    assert(goose_core::ct_mask_u64(0) == 0);
    assert(goose_core::ct_mask_u64(1) == goose_core::U64_MAX);

    assert(goose_core::ct_select_u32(goose_core::ct_mask_u32(1), 0x1111, 0x2222) == 0x1111);
    assert(goose_core::ct_select_u32(goose_core::ct_mask_u32(0), 0x1111, 0x2222) == 0x2222);
    assert(goose_core::ct_select_u64(goose_core::ct_mask_u64(1), 10, 20) == 10);
    assert(goose_core::ct_select_u64(goose_core::ct_mask_u64(0), 10, 20) == 20);

    assert(goose_core::ct_min_u64(5, 9) == 5);
    assert(goose_core::ct_max_u64(5, 9) == 9);
    assert(goose_core::ct_min_i64(goose_core::I64_MIN, 1) == goose_core::I64_MIN);
    assert(goose_core::ct_max_i64(goose_core::I64_MIN, goose_core::I64_MAX) == goose_core::I64_MAX);
    assert(goose_core::ct_min_i64(goose_core::I64_MAX, -1) == -1);
    assert(goose_core::ct_abs_i64(-12345) == 12345);
    assert(goose_core::ct_abs_i64(0) == 0);
    assert(goose_core::ct_abs_i64(goose_core::I64_MIN) == goose_core::I64_MIN);

    assert(goose_core::clamp_i64(-100, -10, 10) == -10);
    assert(goose_core::clamp_i64(100, -10, 10) == 10);
    assert(goose_core::clamp_i64(3, -10, 10) == 3);
    assert(goose_core::clamp_u64(50, 10, 40) == 40);
    assert(goose_core::clamp_u64(5, 10, 40) == 10);

    assert(goose_core::ct_eq_bytes("secret-token", "secret-token"));
    assert(!goose_core::ct_eq_bytes("secret-token", "secret-tokeN"));
    assert(!goose_core::ct_eq_bytes("abc", "abcd"));
    assert(goose_core::ct_eq_bytes("", ""));
}

fn test_bits() {
    assert(goose_core::rotl32(0x12345678, 8) == 0x34567812);
    assert(goose_core::rotr32(0x34567812, 8) == 0x12345678);
    assert(goose_core::rotl32(0xDEADBEEF, 0) == 0xDEADBEEF);
    assert(goose_core::rotr32(0xDEADBEEF, 32) == 0xDEADBEEF);

    assert(goose_core::rotl64(0x0123456789ABCDEF, 16) == 0x456789ABCDEF0123);
    assert(goose_core::rotr64(0x456789ABCDEF0123, 16) == 0x0123456789ABCDEF);
    assert(goose_core::rotl64(0x0123456789ABCDEF, 64) == 0x0123456789ABCDEF);

    assert(!goose_core::is_pow2_u64(0));
    assert(goose_core::is_pow2_u64(1));
    assert(goose_core::is_pow2_u64(1024));
    assert(!goose_core::is_pow2_u64(1023));
    assert(goose_core::is_pow2_u64(0x8000000000000000));

    assert(goose_core::next_pow2_u64(0) == 1);
    assert(goose_core::next_pow2_u64(1) == 1);
    assert(goose_core::next_pow2_u64(2) == 2);
    assert(goose_core::next_pow2_u64(3) == 4);
    assert(goose_core::next_pow2_u64(1000) == 1024);
    assert(goose_core::next_pow2_u64(0x8000000000000000) == 0x8000000000000000);
    assert(goose_core::next_pow2_u64(0x8000000000000001) == 0x8000000000000000);
    assert(goose_core::next_pow2_u64(goose_core::U64_MAX) == 0x8000000000000000);

    var buf: u8[16] = [0; 16];
    goose_core::write_le_u16_at(buf[..], 0, 0x1234);
    goose_core::write_le_u32_at(buf[..], 2, 0x89ABCDEF);
    goose_core::write_le_u64_at(buf[..], 6, 0x0102030405060708);
    assert(goose_core::read_le_u16(buf[..], 0) == 0x1234);
    assert(goose_core::read_le_u24(buf[..], 2) == 0xABCDEF);
    assert(goose_core::read_le_u32(buf[..], 2) == 0x89ABCDEF);
    assert(goose_core::read_le_u64(buf[..], 6) == 0x0102030405060708);
    assert(goose_core::read_le_u64(buf[..], 9) == 0);
    assert(goose_core::read_le_u16(buf[..], -1) == 0);

    goose_core::write_be_u16_at(buf[..], 0, 0x1234);
    goose_core::write_be_u32_at(buf[..], 2, 0x89ABCDEF);
    goose_core::write_be_u64_at(buf[..], 6, 0x0102030405060708);
    assert(goose_core::read_be_u16(buf[..], 0) == 0x1234);
    assert(goose_core::read_be_u24(buf[..], 2) == 0x89ABCD);
    assert(goose_core::read_be_u32(buf[..], 2) == 0x89ABCDEF);
    assert(goose_core::read_be_u64(buf[..], 6) == 0x0102030405060708);

    var out: u8[..32] = [];
    goose_core::write_le_u16(out, 0xCAFE);
    goose_core::write_le_u32(out, 0x11223344);
    goose_core::write_le_u64(out, 0x0102030405060708);
    goose_core::write_be_u16(out, 0xBEEF);
    goose_core::write_be_u32(out, 0x55667788);
    goose_core::write_be_u64(out, 0xA1A2A3A4A5A6A7A8);
    assert(out.len == 28);
    assert(goose_core::read_le_u16(out[..], 0) == 0xCAFE);
    assert(goose_core::read_le_u32(out[..], 2) == 0x11223344);
    assert(goose_core::read_le_u64(out[..], 6) == 0x0102030405060708);
    assert(goose_core::read_be_u16(out[..], 14) == 0xBEEF);
    assert(goose_core::read_be_u32(out[..], 16) == 0x55667788);
    assert(goose_core::read_be_u64(out[..], 20) == 0xA1A2A3A4A5A6A7A8);

    let word = goose_core::read_le_u64("AbCdEf01", 0);
    assert(!goose_core::swar_has_zero_byte(word));
    assert(goose_core::swar_has_byte(word, 'E'));
    assert(!goose_core::swar_has_byte(word, 'z'));
    assert(!goose_core::swar_has_ctl_or_del(word));
    assert(goose_core::swar_eq_mask(word, 'E') == (0x80 as u64) << 32);

    let lower_w = goose_core::swar_to_lower_64(word);
    assert(lower_w == goose_core::read_le_u64("abcdef01", 0));

    let ctl_w = goose_core::read_le_u64("abc\x00efgh", 0);
    assert(goose_core::swar_has_zero_byte(ctl_w));
    assert(goose_core::swar_has_ctl_or_del(ctl_w));
    let del_w = goose_core::read_le_u64("abcdefg\x7F", 0);
    assert(goose_core::swar_has_ctl_or_del(del_w));
}

fn test_math() {
    let lo0, hi0 = goose_core::mul_wide_u64(0, goose_core::U64_MAX);
    assert(lo0 == 0 && hi0 == 0);

    let lo1, hi1 = goose_core::mul_wide_u64(goose_core::U64_MAX, goose_core::U64_MAX);
    assert(lo1 == 1 && hi1 == goose_core::U64_MAX - 1);

    let lo2, hi2 = goose_core::mul_wide_u64(0x8000000000000000, 2);
    assert(lo2 == 0 && hi2 == 1);

    let lo3, hi3 = goose_core::mul_wide_u64(0x123456789ABCDEF0, 0xFEDCBA9876543210);
    assert(lo3 == 0x236D88FE5618CF00 && hi3 == 0x121FA00AD77D7422);
    assert(goose_core::mulhi_u64(0x123456789ABCDEF0, 0xFEDCBA9876543210) == hi3);
    assert(goose_core::wymum(0x123456789ABCDEF0, 0xFEDCBA9876543210) == (lo3 ^ hi3));

    assert(goose_core::add_sat_u32(goose_core::U32_MAX, 5) == goose_core::U32_MAX);
    assert(goose_core::add_sat_u32(10, 20) == 30);
    assert(goose_core::sub_sat_u32(5, 10) == 0);
    assert(goose_core::sub_sat_u32(10, 5) == 5);
    assert(goose_core::mul_sat_u32(0x10000, 0x10000) == goose_core::U32_MAX);
    assert(goose_core::mul_sat_u32(7, 9) == 63);

    assert(goose_core::add_sat_u64(goose_core::U64_MAX, 1) == goose_core::U64_MAX);
    assert(goose_core::sub_sat_u64(3, 10) == 0);
    assert(goose_core::mul_sat_u64(0x100000000, 0x100000000) == goose_core::U64_MAX);
    assert(goose_core::mul_sat_u64(1000, 2000) == 2000000);
    assert(goose_core::shl_sat_u64(0, 100) == 0);
    assert(goose_core::shl_sat_u64(1, 64) == goose_core::U64_MAX);
    assert(goose_core::shl_sat_u64(3, 63) == goose_core::U64_MAX);
    assert(goose_core::shl_sat_u64(1, 63) == 0x8000000000000000);

    assert(goose_core::add_sat_i64(goose_core::I64_MAX, 1) == goose_core::I64_MAX);
    assert(goose_core::add_sat_i64(goose_core::I64_MIN, -1) == goose_core::I64_MIN);
    assert(goose_core::sub_sat_i64(goose_core::I64_MIN, 1) == goose_core::I64_MIN);
    assert(goose_core::sub_sat_i64(goose_core::I64_MAX, -1) == goose_core::I64_MAX);

    let c1 = goose_core::add_checked_u64(goose_core::U64_MAX, 1);
    assert(c1.overflow);
    let c2 = goose_core::sub_checked_u64(1, 2);
    assert(c2.overflow);
    let c3 = goose_core::mul_checked_u64(0x100000000, 0x100000000);
    assert(c3.overflow);
    let c4 = goose_core::mul_checked_u64(12345, 67890);
    assert(!c4.overflow && c4.value == 838102050);

    let ca, oka = goose_core::checked_add_u64(100, 200);
    assert(oka && ca == 300);
    let _, oka_bad = goose_core::checked_add_u64(goose_core::U64_MAX, 1);
    assert(!oka_bad);
    let cs, oks = goose_core::checked_sub_u64(200, 50);
    assert(oks && cs == 150);
    let _, oks_bad = goose_core::checked_sub_u64(50, 200);
    assert(!oks_bad);
    let cm, okm = goose_core::checked_mul_u64(1000000, 1000000);
    assert(okm && cm == 1000000000000);
    let _, okm_bad = goose_core::checked_mul_u64(goose_core::U64_MAX, 2);
    assert(!okm_bad);
    let ci, oki = goose_core::checked_add_i64(goose_core::I64_MAX, 1);
    assert(!oki && ci == 0);

    let m1 = goose_core::mul_checked_i64(goose_core::I64_MIN, -1);
    assert(m1.overflow);
    let m2 = goose_core::mul_checked_i64(goose_core::I64_MIN, 1);
    assert(!m2.overflow && m2.value == goose_core::I64_MIN);
    let m3 = goose_core::mul_checked_i64(-2147483648, 4294967296);
    assert(!m3.overflow && m3.value == goose_core::I64_MIN);
    assert(goose_core::mul_sat_i64(goose_core::I64_MIN, -2) == goose_core::I64_MAX);
    assert(goose_core::mul_sat_i64(goose_core::I64_MAX, -2) == goose_core::I64_MIN);

    let q0, r0 = goose_core::div_rem_u64(42, 0);
    assert(q0 == 0 && r0 == 42);
    let q1, r1 = goose_core::div_rem_u64(43, 5);
    assert(q1 == 8 && r1 == 3);

    assert(goose_core::div_euclid_i64(-7, 3) == -3);
    assert(goose_core::rem_euclid_i64(-7, 3) == 2);
    assert(goose_core::div_euclid_i64(-7, -3) == 3);
    assert(goose_core::rem_euclid_i64(-7, -3) == 2);
    assert(goose_core::div_euclid_i64(7, -3) == -2);
    assert(goose_core::rem_euclid_i64(7, -3) == 1);
    assert(goose_core::div_euclid_i64(goose_core::I64_MIN, -1) == goose_core::I64_MAX);
    assert(goose_core::rem_euclid_i64(goose_core::I64_MIN, -1) == 0);
    assert(goose_core::div_euclid_i64(10, 0) == 0);
    assert(goose_core::rem_euclid_i64(10, 0) == 0);
}

fn test_random() {
    var s1: u64 = 0;
    var s2: u64 = 0;
    let a = goose_core::splitmix64(s1);
    let b = goose_core::splitmix64(s2);
    assert(a == b && a != 0);

    var r1 = goose_core::new_wyrand(123456);
    var r2 = goose_core::new_wyrand(123456);
    for _ in 32 {
        assert(goose_core::next_u64(r1) == goose_core::next_u64(r2));
    }

    var r0 = goose_core::new_wyrand(0);
    assert(r0.state != 0);
    let w = goose_core::next_u64(r0);
    assert(goose_core::fast_range_biased_u64(w, 100) < 100);
    assert(goose_core::fast_range_biased_u64(goose_core::U64_MAX, 100) == 99);

    assert(goose_core::fast_range_unbiased_u32(r0, 0) == 0);
    assert(goose_core::fast_range_unbiased_u32(r0, 1) == 0);
    assert(goose_core::fast_range_unbiased_u64(r0, 0) == 0);
    assert(goose_core::fast_range_unbiased_u64(r0, 1) == 0);
    for _ in 200 {
        assert(goose_core::fast_range_unbiased_u32(r0, 13) < 13);
        assert(goose_core::fast_range_unbiased_u64(r0, 97) < 97);
    }
}

fn main() {
    test_ct();
    test_bits();
    test_math();
    test_random();
    // CHECK: math_bits_ok=true
    print("math_bits_ok=true\n");
}
