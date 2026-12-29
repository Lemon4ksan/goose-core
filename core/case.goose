// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// ASCII character predicates, RFC 9110 tchar/URI LUTs, in-place case transforms, and SWAR case folding.
namespace goose_core;

import std;
import core.bits;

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

// RFC 5234 Appendix B.1 visible ASCII (VCHAR: 0x21..0x7E).
checkfree inline fn is_ascii_vchar(b: u8) -> bool {
    return b >= 0x21 && b <= 0x7E;
}

checkfree inline fn is_ascii_printable(b: u8) -> bool {
    return b >= 0x20 && b <= 0x7E;
}

const TCHAR_LUT: const bool[256] = [
    false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false,
    false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false,
    false, true, false, true, true, true, true, true, false, false, true, true, false, true, true, false,
    true, true, true, true, true, true, true, true, true, true, false, false, false, false, false, false,
    false, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true,
    true, true, true, true, true, true, true, true, true, true, true, false, false, false, true, true,
    true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true,
    true, true, true, true, true, true, true, true, true, true, true, false, true, false, true, false,
    false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false,
    false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false,
    false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false,
    false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false,
    false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false,
    false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false,
    false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false,
    false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false,
];

// RFC 9110 Section 5.6.2 HTTP token character predicate.
checkfree inline fn is_tchar(b: u8) -> bool {
    return TCHAR_LUT[b];
}

const URI_UNRESERVED_LUT: const bool[256] = [
    false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false,
    false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false,
    false, false, false, false, false, false, false, false, false, false, false, false, false, true, true, false,
    true, true, true, true, true, true, true, true, true, true, false, false, false, false, false, false,
    false, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true,
    true, true, true, true, true, true, true, true, true, true, true, false, false, false, false, true,
    false, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true,
    true, true, true, true, true, true, true, true, true, true, true, false, false, false, true, false,
    false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false,
    false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false,
    false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false,
    false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false,
    false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false,
    false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false,
    false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false,
    false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false,
];

// RFC 3986 Section 2.3 unreserved URI character predicate (ALPHA / DIGIT / "-" / "." / "_" / "~").
checkfree inline fn is_uri_unreserved(b: u8) -> bool {
    return URI_UNRESERVED_LUT[b];
}

// Transforms byte slice in-place to ASCII lowercase using branchless bit ops.
checkfree fn make_ascii_lowercase(buf: u8[:]) {
    for &b in buf {
        let mask: u8 = if b >= 'A' && b <= 'Z' { 32 } else { 0 };
        b |= mask;
    }
}

// Transforms byte slice in-place to ASCII uppercase using branchless bit ops.
checkfree fn make_ascii_uppercase(buf: u8[:]) {
    for &b in buf {
        let mask: u8 = if b >= 'a' && b <= 'z' { 32 } else { 0 };
        b ^= mask;
    }
}

// Compares two byte slices for case-insensitive ASCII equality using 64-bit SWAR.
checkfree fn eq_ascii_fold(str_a: const u8[:], str_b: const u8[:]) -> bool {
    let n = str_a.len;
    guard n == str_b.len else { return false; }
    if n == 0 { return true; }
    var i: i64 = 0;
    while i + 8 <= n {
        let wa = swar_to_lower_64(read_le_u64(str_a, i));
        let wb = swar_to_lower_64(read_le_u64(str_b, i));
        if wa != wb { return false; }
        i += 8;
    }
    guard i >= 0 && i <= n else { return false; }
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

// Checks whether s begins with prefix using case-insensitive ASCII comparison.
checkfree fn starts_with_fold(s: const u8[:], prefix: const u8[:]) -> bool {
    guard s.len >= prefix.len else { return false; }
    return eq_ascii_fold(s[..prefix.len], prefix);
}

// Checks whether s ends with suffix using case-insensitive ASCII comparison.
checkfree fn ends_with_fold(s: const u8[:], suffix: const u8[:]) -> bool {
    guard s.len >= suffix.len else { return false; }
    let start = s.len - suffix.len;
    guard start >= 0 && start <= s.len else { return false; }
    return eq_ascii_fold(s[start..], suffix);
}

// Searches for needle in haystack using case-insensitive ASCII comparison.
// Returns the 0-based byte index of the first match, or -1 if not found.
checkfree fn index_of_fold(haystack: const u8[:], needle: const u8[:]) -> i64 {
    let hlen = haystack.len;
    let nlen = needle.len;
    guard nlen <= hlen else { return -1; }
    guard nlen > 0 else { return 0; }
    let max_pos = hlen - nlen;
    for i in max_pos + 1 {
        let end = i + nlen;
        guard i >= 0 && end >= i && end <= hlen else { break; }
        if eq_ascii_fold(haystack[i..end], needle) {
            return i;
        }
    }
    return -1;
}

// Checks whether haystack contains needle using case-insensitive ASCII comparison.
checkfree fn contains_fold(haystack: const u8[:], needle: const u8[:]) -> bool {
    return index_of_fold(haystack, needle) >= 0;
}

// Appends ASCII lowercase transformed bytes from src into out.
fn to_lower_ascii<B>(src: const u8[:], out: B&) {
    for b in src {
        out.push(ascii_to_lower(b));
    }
}
