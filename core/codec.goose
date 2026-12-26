// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// Safe buffer helpers, ASCII predicates, and zero-allocation decimal/hex integer codecs.
namespace goose_core;

import std;
import core.bits;
import core.ct;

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

// ---- ASCII Predicates and Case Folding -------------------------------------

checkfree inline fn ascii_to_lower(c: u8) -> u8 {
    if c >= 'A' && c <= 'Z' { return c + 32; }
    return c;
}

checkfree inline fn ascii_to_upper(c: u8) -> u8 {
    if c >= 'a' && c <= 'z' { return c - 32; }
    return c;
}

checkfree inline fn is_ascii_lower(b: u8) -> bool {
    return b >= 'a' && b <= 'z';
}

checkfree inline fn is_ascii_upper(b: u8) -> bool {
    return b >= 'A' && b <= 'Z';
}

checkfree inline fn is_ascii_alpha(b: u8) -> bool {
    return (b >= 'a' && b <= 'z') || (b >= 'A' && b <= 'Z');
}

checkfree inline fn is_ascii_digit(b: u8) -> bool {
    return b >= '0' && b <= '9';
}

checkfree inline fn is_ascii_alphanumeric(b: u8) -> bool {
    return is_ascii_alpha(b) || is_ascii_digit(b);
}

checkfree inline fn is_ascii_hexdigit(b: u8) -> bool {
    return (b >= '0' && b <= '9') || (b >= 'a' && b <= 'f') || (b >= 'A' && b <= 'F');
}

checkfree inline fn is_ascii_printable(b: u8) -> bool {
    return b >= 0x20 && b <= 0x7E;
}

// Compares two byte slices for case-insensitive ASCII equality using 64-bit SWAR.
checkfree fn eq_ascii_fold(str_a: const u8[:], str_b: const u8[:]) -> bool {
    guard str_a.len == str_b.len else { return false; }
    if str_a.len == 0 { return true; }
    var i: i64 = 0;
    while i + 8 <= str_a.len {
        let wa = swar_to_lower_64(read_le_u64(str_a, i));
        let wb = swar_to_lower_64(read_le_u64(str_b, i));
        if wa != wb { return false; }
        i += 8;
    }
    guard i >= 0 && i <= str_a.len else { return false; }
    let ra = str_a[i..];
    let rb = str_b[i..];
    guard ra.len == rb.len else { return false; }
    for k in ra.len {
        if ascii_to_lower(ra[k]) != ascii_to_lower(rb[k]) {
            return false;
        }
    }
    return true;
}

// Strips ASCII case-insensitive prefix from s, returning (remainder, true) if matched.
checkfree fn strip_prefix_fold(s: const u8[:], prefix: const u8[:]) -> const u8[:], bool {
    guard s.len >= prefix.len else { return s, false; }
    guard eq_ascii_fold(s[..prefix.len], prefix) else { return s, false; }
    return s[prefix.len..], true;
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

// Encodes raw bytes as hexadecimal ASCII into out, rolling back on overflow.
fn encode_hex<B>(src: const u8[:], out: B&, uppercase: bool = false) -> bool {
    let mark = out.len;
    var committed = false;
    defer if !committed { out.resize(mark); };
    let hex_chars = HEX_DIGITS_CASE[if uppercase { 1 } else { 0 }];
    for b in src {
        let pair: u8[2] = [hex_chars[(b >> 4) & 0x0F], hex_chars[b & 0x0F]];
        guard buf_append(out, pair[..]) else { return false; }
    }
    committed = true;
    return true;
}

// Decodes an even-length hexadecimal ASCII slice into out, rolling back on error or overflow.
fn decode_hex<B>(src: const u8[:], out: B&) -> bool {
    guard (src.len & 1) == 0 else { return false; }
    let mark = out.len;
    var committed = false;
    defer if !committed { out.resize(mark); };
    var i: i64 = 0;
    while i + 2 <= src.len {
        let pair = src[i..i + 2];
        let hi = hex_digit_to_val(pair[0]);
        let lo = hex_digit_to_val(pair[1]);
        guard (hi | lo) >= 0 else { return false; }
        guard buf_push(out, (((hi as! u32) << 4) | (lo as! u32)) as! u8) else { return false; }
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
    let count = 24 - start;
    guard start >= 0 && start <= 24 && count > 0 && count <= dst.len else { return 0; }
    dst[..count].copy_from(digits[start..24]);
    return count;
}
