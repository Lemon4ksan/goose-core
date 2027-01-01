// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// Safe buffer helpers and zero-allocation decimal/hex integer codecs.
namespace goose_core;

import std;
import core.bits;
import core.ct;
import core.case;
import core.split;

// ---- Safe Fixed-Capacity and Growable Buffer Helpers -----------------------

// Fallibly pushes one byte onto a fixed-capacity buffer without panicking.
checkfree fn buf_push<B>(out: B&, b: u8) -> bool {
    guard out.len >= 0 && out.len < out.cap else { return false; }
    out.push(b);
    return true;
}

// Pushes one byte onto a growable buffer.
fn buf_push(out: u8[>..]&, b: u8) -> bool {
    out.push(b);
    return true;
}

// Fallibly appends a byte slice onto a fixed-capacity buffer without overflow.
checkfree fn buf_append<B>(out: B&, s: const u8[:]) -> bool {
    guard out.len >= 0 && out.len <= out.cap && s.len >= 0 && s.len <= out.cap - out.len else {
        return false;
    }
    out.append(s);
    return true;
}

// Appends a byte slice onto a growable buffer.
fn buf_append(out: u8[>..]&, s: const u8[:]) -> bool {
    out.append(s);
    return true;
}

// Replaces contents of a fixed-capacity buffer with s if it fits.
checkfree fn buf_set<B>(out: B&, s: const u8[:]) -> bool {
    guard s.len >= 0 && s.len <= out.cap else { return false; }
    out.clear();
    out.append(s);
    return true;
}

// Replaces contents of a growable buffer with s.
fn buf_set(out: u8[>..]&, s: const u8[:]) -> bool {
    out.clear();
    out.append(s);
    return true;
}

// Grows a fixed-capacity buffer by extra zero bytes if capacity permits.
checkfree fn buf_grow_zero<B>(out: B&, extra: i64) -> bool {
    guard extra >= 0 && out.len >= 0 && out.len <= out.cap && extra <= out.cap - out.len else {
        return false;
    }
    out.resize(out.len + extra, 0);
    return true;
}

// Grows a growable buffer by extra zero bytes.
fn buf_grow_zero(out: u8[>..]&, extra: i64) -> bool {
    guard extra >= 0 else { return false; }
    out.resize(out.len + extra, 0);
    return true;
}

// Shifts unconsumed bytes in arr[consumed..arr.len] to index 0..rem_len in-place.
checkfree fn compact_wire_buffer<B>(arr: B&, consumed: i64) {
    guard consumed > 0 else { return; }
    if consumed >= arr.len {
        arr.clear();
        return;
    }
    let rem_len = arr.len - consumed;
    for idx in rem_len {
        let src = consumed + idx;
        guard idx < src && src < arr.len else { break; }
        arr[idx] = arr[src];
    }
    arr.resize(rem_len);
}

// ---- Hexadecimal Lookup Tables and Helpers ---------------------------------

const HEX_VAL_LUT: const i8[256] = [
    -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    0, 1, 2, 3, 4, 5, 6, 7, 8, 9, -1, -1, -1, -1, -1, -1,
    -1, 10, 11, 12, 13, 14, 15, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    -1, 10, 11, 12, 13, 14, 15, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
];

const HEX_DIGITS_CASE: const u8[16][2] = [
    ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9', 'a', 'b', 'c', 'd', 'e', 'f'],
    ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9', 'A', 'B', 'C', 'D', 'E', 'F'],
];

const DIGITS_LUT: const u8[200] = [
    '0', '0', '0', '1', '0', '2', '0', '3', '0', '4', '0', '5', '0', '6', '0', '7', '0', '8', '0', '9',
    '1', '0', '1', '1', '1', '2', '1', '3', '1', '4', '1', '5', '1', '6', '1', '7', '1', '8', '1', '9',
    '2', '0', '2', '1', '2', '2', '2', '3', '2', '4', '2', '5', '2', '6', '2', '7', '2', '8', '2', '9',
    '3', '0', '3', '1', '3', '2', '3', '3', '3', '4', '3', '5', '3', '6', '3', '7', '3', '8', '3', '9',
    '4', '0', '4', '1', '4', '2', '4', '3', '4', '4', '4', '5', '4', '6', '4', '7', '4', '8', '4', '9',
    '5', '0', '5', '1', '5', '2', '5', '3', '5', '4', '5', '5', '5', '6', '5', '7', '5', '8', '5', '9',
    '6', '0', '6', '1', '6', '2', '6', '3', '6', '4', '6', '5', '6', '6', '6', '7', '6', '8', '6', '9',
    '7', '0', '7', '1', '7', '2', '7', '3', '7', '4', '7', '5', '7', '6', '7', '7', '7', '8', '7', '9',
    '8', '0', '8', '1', '8', '2', '8', '3', '8', '4', '8', '5', '8', '6', '8', '7', '8', '8', '8', '9',
    '9', '0', '9', '1', '9', '2', '9', '3', '9', '4', '9', '5', '9', '6', '9', '7', '9', '8', '9', '9',
];

// Converts an ASCII hexadecimal digit to 0..15, or -1 if invalid.
checkfree inline fn hex_digit_to_val(b: u8) -> i32 {
    return HEX_VAL_LUT[b];
}

// Converts an ASCII hexadecimal digit to (0..15, true), or (0, false) if invalid.
checkfree fn hex_nibble(c: u8) -> u8, bool {
    let v = HEX_VAL_LUT[c];
    guard v >= 0 else { return 0, false; }
    return v as! u8, true;
}

// Returns the lowercase ASCII hex digit ('0'..'9', 'a'..'f') for the low 4 bits of n.
checkfree inline fn nibble_hex_lower(n: u8) -> u8 {
    let v = n & 0x0F;
    return if v < 10 { '0' + v } else { 'a' + (v - 10) };
}

// Returns the uppercase ASCII hex digit ('0'..'9', 'A'..'F') for the low 4 bits of n.
checkfree inline fn nibble_hex_upper(n: u8) -> u8 {
    let v = n & 0x0F;
    return if v < 10 { '0' + v } else { 'A' + (v - 10) };
}

// Branchless 16-byte -> 32-char SIMD hex encoder.
// `alpha_off` is 39 for lowercase ('a' - '0' - 10) or 7 for uppercase ('A' - '0' - 10).
checkfree simd fn encode_hex_16_simd(src: const u8[:], dst: u8[:], alpha_off: u8) {
    guard src.len >= 16 && dst.len >= 32 else { return; }
    var hi_n: u8[16] = [0; 16];
    var lo_n: u8[16] = [0; 16];
    for j in 16 {
        let b = src[j];
        hi_n[j] = b >> 4;
        lo_n[j] = b & 0x0F;
    }
    for j in 16 {
        let h = hi_n[j];
        let l = lo_n[j];
        let h_ge10: u8 = 0 - ((9 - h) >> 7);
        let l_ge10: u8 = 0 - ((9 - l) >> 7);
        let o = j * 2;
        let o1 = o + 1;
        guard o >= 0 && o < dst.len && o1 >= 0 && o1 < dst.len else { break; }
        dst[o] = h + '0' + (h_ge10 & alpha_off);
        dst[o1] = l + '0' + (l_ge10 & alpha_off);
    }
}

// Branchless 32-char -> 16-byte SIMD hex decoder with full lane validation.
checkfree simd fn decode_hex_32_simd(src: const u8[:], dst: u8[:]) -> bool {
    guard src.len >= 32 && dst.len >= 16 else { return false; }
    var vals:  u8[32] = [0; 32];
    var bad_v: u8[32] = [0; 32];
    for j in 32 {
        let c = src[j];
        let d_dig = c - '0';
        let m_dig: u8 = 0 - (((d_dig - 10) & (~d_dig)) >> 7);
        let d_alp = (c | 0x20) - 'a';
        let m_alp: u8 = 0 - (((d_alp - 6) & (~d_alp)) >> 7);
        bad_v[j] = ~(m_dig | m_alp);
        vals[j] = (d_dig & m_dig) | ((d_alp + 10) & m_alp);
    }
    var bad_or: u8 = 0;
    for j in 32 { bad_or |= bad_v[j]; }
    if bad_or != 0 { return false; }
    for j in 16 {
        let k = j * 2;
        let k1 = k + 1;
        guard k >= 0 && k < vals.len && k1 >= 0 && k1 < vals.len else { break; }
        dst[j] = (vals[k] << 4) | vals[k1];
    }
    return true;
}

// Encodes raw bytes as hexadecimal ASCII into out, rolling back on overflow.
fn encode_hex<B>(src: const u8[:], out: B&, uppercase: bool = false) -> bool {
    let n = src.len;
    if n == 0 { return true; }
    let mark = out.len;
    var committed = false;
    defer if !committed { out.resize(mark); };
    let out_len = n * 2;
    guard out_len >= n && buf_grow_zero(out, out_len) else { return false; }
    let end = mark + out_len;
    guard mark >= 0 && end >= mark && end <= out.len else { return false; }
    let dst = out[mark..end];
    let alpha_off: u8 = if uppercase { 7 } else { 39 };
    let hex_chars = HEX_DIGITS_CASE[if uppercase { 1 } else { 0 }];
    var i: i64 = 0;
    while i >= 0 && i <= n - 16 && i * 2 <= dst.len - 32 {
        encode_hex_16_simd(src[i..i + 16], dst[i * 2..i * 2 + 32], alpha_off);
        i += 16;
    }
    while i >= 0 && i < n && i * 2 + 1 < dst.len {
        let b = src[i];
        dst[i * 2] = hex_chars[(b >> 4) & 0x0F];
        dst[i * 2 + 1] = hex_chars[b & 0x0F];
        i += 1;
    }
    committed = true;
    return true;
}

// Decodes an even-length hexadecimal ASCII slice into out, rolling back on error or overflow.
fn decode_hex<B>(src: const u8[:], out: B&) -> bool {
    let n = src.len;
    guard (n & 1) == 0 else { return false; }
    if n == 0 { return true; }
    let mark = out.len;
    var committed = false;
    defer if !committed { out.resize(mark); };
    let out_len = n >> 1;
    guard buf_grow_zero(out, out_len) else { return false; }
    let end = mark + out_len;
    guard mark >= 0 && end >= mark && end <= out.len else { return false; }
    let dst = out[mark..end];
    var i: i64 = 0;
    while i >= 0 && i <= n - 32 && (i >> 1) <= dst.len - 16 {
        guard decode_hex_32_simd(src[i..i + 32], dst[(i >> 1)..(i >> 1) + 16]) else { return false; }
        i += 32;
    }
    while i >= 0 && i + 2 <= n && (i >> 1) < dst.len {
        let hi = hex_digit_to_val(src[i]);
        let lo = hex_digit_to_val(src[i + 1]);
        guard (hi | lo) >= 0 else { return false; }
        dst[i >> 1] = (((hi as! u32) << 4) | (lo as! u32)) as! u8;
        i += 2;
    }
    committed = true;
    return true;
}

// ---- Strict Integer Parsing ------------------------------------------------

// Parses base-10 digits in s up to max_digits significant digits and max_div10 * 10 + max_last.
checkfree fn parse_dec_bounded(
    s:          const u8[:],
    max_digits: i64,
    max_div10:  u64,
    max_last:   u64,
) -> u64, bool {
    guard s.len > 0 else { return 0, false; }
    var num = 0 as u64;
    var digits: i64 = 0;
    for b in s {
        guard b >= '0' && b <= '9' else { return 0, false; }
        let d = (b - '0') as! u64;
        if digits == 0 && d == 0 { continue; }
        digits += 1;
        guard digits <= max_digits else { return 0, false; }
        if digits == max_digits && (num > max_div10 || (num == max_div10 && d > max_last)) {
            return 0, false;
        }
        num = num * 10 + d;
    }
    return num, true;
}

// Parses an unsigned 64-bit decimal integer from ASCII byte slice s.
checkfree fn parse_u64_dec(s: const u8[:]) -> u64, bool {
    return parse_dec_bounded(s, 20, 1844674407370955161, 5);
}

// Parses a signed 64-bit decimal integer from ASCII byte slice s with optional '+' or '-' sign.
checkfree fn parse_i64_dec(s: const u8[:]) -> i64, bool {
    guard s.len > 0 else { return 0, false; }
    var is_neg = false;
    var digits_slice = s;
    if s[0] == '-' {
        is_neg = true;
        digits_slice = s[1..];
    } else if s[0] == '+' {
        digits_slice = s[1..];
    }
    let max_last: u64 = if is_neg { 8 } else { 7 };
    let num, ok = parse_dec_bounded(digits_slice, 19, 922337203685477580, max_last);
    guard ok else { return 0, false; }
    if is_neg {
        if num == 9223372036854775808 {
            return I64_MIN, true;
        }
        return -(num as! i64), true;
    }
    return num as! i64, true;
}

// Parses an unsigned 32-bit decimal integer from ASCII byte slice s.
checkfree fn parse_u32_dec(s: const u8[:]) -> u32, bool {
    let val, ok = parse_u64_dec(s);
    guard ok && val <= 4294967295 else { return 0, false; }
    return val as! u32, true;
}

// Parses a signed 32-bit decimal integer from ASCII byte slice s.
checkfree fn parse_i32_dec(s: const u8[:]) -> i32, bool {
    let val, ok = parse_i64_dec(s);
    guard ok && val >= -2147483648 && val <= 2147483647 else { return 0, false; }
    return val as! i32, true;
}

// Parses an unsigned 64-bit hexadecimal integer with optional "0x" or "0X" prefix.
checkfree fn parse_u64_hex(s: const u8[:]) -> u64, bool {
    let raw, _ = strip_prefix_fold(s, "0x");
    guard raw.len > 0 else { return 0, false; }
    var val = 0 as u64;
    var digits: i64 = 0;
    for b in raw {
        let d = hex_digit_to_val(b);
        guard d >= 0 else { return 0, false; }
        if digits == 0 && d == 0 { continue; }
        digits += 1;
        guard digits <= 16 else { return 0, false; }
        val = (val << 4) | (d as! u64);
    }
    return val, true;
}

// Parses an unsigned 32-bit hexadecimal integer with optional "0x" or "0X" prefix.
checkfree fn parse_u32_hex(s: const u8[:]) -> u32, bool {
    let val, ok = parse_u64_hex(s);
    guard ok && val <= 0xFFFFFFFF else { return 0, false; }
    return val as! u32, true;
}

// Parses an unsigned 8-bit hexadecimal integer (1 or 2 digits, optional "0x"/"0X").
checkfree fn parse_u8_hex(s: const u8[:]) -> u8, bool {
    let val, ok = parse_u64_hex(s);
    guard ok && val <= 0xFF else { return 0, false; }
    return val as! u8, true;
}

// ---- Zero-Allocation Integer Formatting ------------------------------------

checkfree inline fn write_digit_pair_back(digits: u8[24]&, pos: i64&, r: i64) -> bool {
    let p = pos - 2;
    let p1 = p + 1;
    let l0 = r * 2;
    let l1 = l0 + 1;
    guard p >= 0 && p < 23 && p1 > 0 && p1 < 24 && r >= 0 && r < 100
        && l0 >= 0 && l0 < 199 && l1 > 0 && l1 < 200 else {
        return false;
    }
    digits[p] = DIGITS_LUT[l0];
    digits[p1] = DIGITS_LUT[l1];
    pos = p;
    return true;
}

checkfree inline fn u64_dec_digits_back(val: u64, digits: u8[24]&) -> i64 {
    var pos: i64 = 24;
    var v = val;
    while v >= 100 && pos >= 2 {
        let q = v / 100;
        let r = (v - q * 100) as i64;
        v = q;
        guard write_digit_pair_back(digits, pos, r) else { break; }
    }
    if v < 10 {
        guard pos >= 1 && pos <= 24 else { return 24; }
        pos -= 1;
        digits[pos] = '0' + (v as! u8);
        return pos;
    }
    guard write_digit_pair_back(digits, pos, v as i64) else { return 24; }
    return pos;
}

// Formats an unsigned 64-bit integer in decimal notation into out.
fn format_u64_dec<B>(val: u64, out: B&) {
    guard val > 0 else {
        out.push('0');
        return;
    }
    var digits: u8[24] = [0; 24];
    let start = u64_dec_digits_back(val, digits);
    guard start >= 0 && start < 24 else { return; }
    out.append(digits[start..24]);
}

// Formats a signed 64-bit integer in decimal notation into out.
fn format_i64_dec<B>(val: i64, out: B&) {
    if val < 0 {
        out.push('-');
        if val == I64_MIN {
            out.append("9223372036854775808");
            return;
        }
        format_u64_dec((-val) as! u64, out);
        return;
    }
    format_u64_dec(val as! u64, out);
}

// Formats an unsigned 32-bit integer in decimal notation into out.
fn format_u32_dec<B>(val: u32, out: B&) {
    format_u64_dec(val as u64, out);
}

// Fallibly formats an unsigned 64-bit integer in decimal notation into out.
fn try_format_u64_dec<B>(val: u64, out: B&) -> bool {
    var tmp: u8[..24] = [];
    format_u64_dec(val, tmp);
    return buf_append(out, tmp[..]);
}

// Fallibly formats a signed 64-bit integer in decimal notation into out.
fn try_format_i64_dec<B>(val: i64, out: B&) -> bool {
    var tmp: u8[..24] = [];
    format_i64_dec(val, tmp);
    return buf_append(out, tmp[..]);
}

checkfree inline fn u64_hex_digits_back(val: u64, digits: u8[16]&, uppercase: bool) -> i64 {
    let hex_chars = HEX_DIGITS_CASE[if uppercase { 1 } else { 0 }];
    var pos: i64 = 16;
    var v = val;
    while v > 0 && pos > 0 {
        pos -= 1;
        digits[pos] = hex_chars[(v & 0x0F) as! u8];
        v = v >> 4;
    }
    return pos;
}

// Formats an unsigned 64-bit integer in hexadecimal notation into out.
fn format_u64_hex<B>(val: u64, out: B&, uppercase: bool = false) {
    guard val > 0 else {
        out.push('0');
        return;
    }
    var digits: u8[16] = [0; 16];
    let start = u64_hex_digits_back(val, digits, uppercase);
    guard start >= 0 && start < 16 else { return; }
    out.append(digits[start..16]);
}

// Formats an unsigned 32-bit integer in hexadecimal notation into out.
fn format_u32_hex<B>(val: u32, out: B&, uppercase: bool = false) {
    format_u64_hex(val as u64, out, uppercase);
}

// Formats an unsigned byte as two hexadecimal characters into out.
fn format_u8_hex<B>(val: u8, out: B&, uppercase: bool = false) {
    let hex_chars = HEX_DIGITS_CASE[if uppercase { 1 } else { 0 }];
    let pair: u8[2] = [hex_chars[(val >> 4) & 0x0F], hex_chars[val & 0x0F]];
    out.append(pair[..]);
}

// Formats an unsigned 64-bit integer with leading zero padding to fixed width.
fn format_u64_hex_fixed<B>(val: u64, width: i64, out: B&, uppercase: bool = false) {
    guard width > 0 else { return; }
    var digits: u8[16] = [0; 16];
    let start = u64_hex_digits_back(val, digits, uppercase);
    let count = 16 - start;
    let pad_count = max(0, width - count);
    for _ in pad_count {
        out.push('0');
    }
    let take = min(count, width);
    let from = 16 - take;
    guard from >= 0 && from <= 16 else { return; }
    out.append(digits[from..16]);
}

// Writes decimal ASCII digits of val into dst, returning bytes written or 0 if dst is too small.
checkfree fn fast_u64toa(val: u64, dst: u8[:]) -> i64 {
    guard dst.len >= 1 else { return 0; }
    if val == 0 {
        dst[0] = '0';
        return 1;
    }
    var digits: u8[24] = [0; 24];
    let start = u64_dec_digits_back(val, digits);
    guard start >= 0 && start <= 24 else { return 0; }
    let count = 24 - start;
    guard count > 0 && count <= dst.len else { return 0; }
    let src = digits[start..24];
    guard src.len == count && src.len <= dst.len else { return 0; }
    dst[..src.len].copy_from(src);
    return count;
}
