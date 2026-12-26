// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// RFC 3629 UTF-8 validation, Hoehrmann streaming DFA, scalar decoding/encoding, and SWAR ASCII scan.
namespace goose_core;

import std;
import core.bits;
import core.codec;

// Returns true if the slice contains only 7-bit ASCII bytes (0x00..0x7F).
checkfree fn is_pure_ascii(data: const u8[:]) -> bool {
    let n = data.len;
    guard n > 0 else { return true; }
    var i: i64 = 0;
    while i + 16 <= n {
        let w1 = read_le_u64(data, i);
        let w2 = read_le_u64(data, i + 8);
        if ((w1 | w2) & 0x8080808080808080) != 0 {
            return false;
        }
        i += 16;
    }
    if i + 8 <= n {
        if (read_le_u64(data, i) & 0x8080808080808080) != 0 {
            return false;
        }
        i += 8;
    }
    guard i >= 0 && i <= n else { return true; }
    for b in data[i..] {
        if b >= 0x80 {
            return false;
        }
    }
    return true;
}

// Scans for CRLF (\r\n) in wire byte streams using 64-bit SWAR.
// Returns byte offset of '\r' if found, or -1 if absent.
checkfree fn find_crlf(data: const u8[:]) -> i64 {
    let n = data.len;
    guard n >= 2 else { return -1; }
    var i: i64 = 0;
    while i + 8 <= n {
        var hit = swar_eq_mask(read_le_u64(data, i), '\r');
        while hit != 0 {
            let pos = i + (ctz(hit) >> 3);
            let next = pos + 1;
            if pos >= 0 && next > pos && next < data.len && data[next] == '\n' {
                return pos;
            }
            hit &= hit - 1;
        }
        i += 8;
    }
    guard i >= 0 && i < n else { return -1; }
    let limit = n - 1;
    var k = i;
    while k < limit {
        if data[k] == '\r' && data[k + 1] == '\n' {
            return k;
        }
        k += 1;
    }
    return -1;
}

// Bjoern Hoehrmann's 364-byte UTF-8 DFA table (UTF8_DFA_ACCEPT = 0, UTF8_DFA_REJECT = 12).
// Bytes 0..255 map input bytes to character classes (0..11).
// Bytes 256..363 map (state + char_class) to the next automaton state.
const UTF8_DFA_ACCEPT: u8 = 0;
const UTF8_DFA_REJECT: u8 = 12;

const UTF8_DFA_TABLE: const u8[364] = [
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1,
    9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9,
    7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7,
    7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7,
    8, 8, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2,
    2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2,
    10, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 4, 3, 3,
    11, 6, 6, 6, 5, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8,
    0, 12, 24, 36, 60, 96, 84, 12, 12, 12, 48, 72,
    12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12,
    12, 0, 12, 12, 12, 12, 12, 0, 12, 0, 12, 12,
    12, 24, 12, 12, 12, 12, 12, 24, 12, 24, 12, 12,
    12, 12, 12, 12, 12, 12, 12, 24, 12, 12, 12, 12,
    12, 24, 12, 12, 12, 12, 12, 12, 12, 24, 12, 12,
    12, 12, 12, 12, 12, 12, 12, 36, 12, 36, 12, 12,
    12, 36, 12, 12, 12, 12, 12, 36, 12, 36, 12, 12,
    12, 36, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12,
];

checkfree inline fn skip_utf8_ascii_run(data: const u8[:], n: i64, start_i: i64) -> i64 {
    var i = start_i;
    while i >= 0 && i <= n - 16 {
        let w1 = read_le_u64(data, i);
        let w2 = read_le_u64(data, i + 8);
        if ((w1 | w2) & 0x8080808080808080) != 0 {
            break;
        }
        i += 16;
    }
    if i >= 0 && i <= n - 8 {
        if (read_le_u64(data, i) & 0x8080808080808080) == 0 {
            i += 8;
        }
    }
    return i;
}

checkfree inline fn step_utf8_dfa_byte(s: u8, b: u8) -> u8 {
    let char_cls = UTF8_DFA_TABLE[b as i64];
    let trans_idx = 256 + (s as i64) + char_cls;
    guard trans_idx >= 256 && trans_idx < 364 else { return UTF8_DFA_REJECT; }
    return UTF8_DFA_TABLE[trans_idx];
}

// Validates a streaming UTF-8 chunk in-place across split codepoint boundaries (RFC 3629).
// Uses a 16-byte SWAR ASCII fast-path whenever state == UTF8_DFA_ACCEPT.
checkfree fn validate_utf8_dfa_chunk(data: const u8[:], state: u8&, is_fin: bool) -> bool {
    let n = data.len;
    var s = state;
    guard s != UTF8_DFA_REJECT else { return false; }

    var i: i64 = 0;
    while i >= 0 && i < n {
        if s == UTF8_DFA_ACCEPT {
            i = skip_utf8_ascii_run(data, n, i);
            if i < 0 || i >= n {
                break;
            }
        }
        s = step_utf8_dfa_byte(s, data[i]);
        guard s != UTF8_DFA_REJECT else {
            state = UTF8_DFA_REJECT;
            return false;
        }
        i += 1;
    }

    state = s;
    return !is_fin || s == UTF8_DFA_ACCEPT;
}

// Returns true if the slice contains valid RFC 3629 UTF-8.
checkfree fn validate_utf8(data: const u8[:]) -> bool {
    var st = UTF8_DFA_ACCEPT;
    return validate_utf8_dfa_chunk(data, st, true);
}

checkfree inline fn is_invalid_utf8_second_byte(lead: i64, b: i64) -> bool {
    if lead == 0xE0 { return b < 0xA0; }
    if lead == 0xED { return b > 0x9F; }
    if lead == 0xF0 { return b < 0x90; }
    if lead == 0xF4 { return b > 0x8F; }
    return false;
}

// Decodes one Unicode scalar, returning (codepoint, consumed_bytes, valid).
// Invalid input yields U+FFFD and consumes one maximal subpart (RFC 3629 / Unicode Standard).
// Empty input yields (U+FFFD, 0, false).
checkfree fn decode_utf8(s: const u8[:]) -> i64, i64, bool {
    guard s.len > 0 else { return 0xFFFD, 0, false; }
    let lead = s[0] as i64;
    if lead < 0x80 { return lead, 1, true; }
    if lead < 0xC2 || lead > 0xF4 { return 0xFFFD, 1, false; }
    let width: i64 = if lead < 0xE0 { 2 } else if lead < 0xF0 { 3 } else { 4 };
    var cp = lead & (0x7F >> width);
    var i: i64 = 1;
    while i < width {
        guard i < s.len else { return 0xFFFD, i, false; }
        let b = s[i] as i64;
        if b < 0x80 || b > 0xBF { return 0xFFFD, i, false; }
        if i == 1 && is_invalid_utf8_second_byte(lead, b) {
            return 0xFFFD, 1, false;
        }
        cp = (cp << 6) | (b & 0x3F);
        i += 1;
    }
    return cp, width, true;
}

// Decodes the final Unicode scalar, returning (codepoint, consumed_bytes, valid).
checkfree fn decode_last_utf8(s: const u8[:]) -> i64, i64, bool {
    let slen = s.len;
    guard slen > 0 else { return 0xFFFD, 0, false; }
    var start = slen - 1;
    let limit = max(0, slen - 4);
    while start > limit && start >= 0 && start < slen && s[start] >= 0x80 && s[start] <= 0xBF {
        start -= 1;
    }
    guard start >= 0 && start < slen else { return 0xFFFD, 1, false; }
    let cp, size, valid = decode_utf8(s[start..]);
    if start + size != slen { return 0xFFFD, 1, false; }
    return cp, size, valid;
}

// Decodes one Unicode scalar from the start, replacing malformed subparts with U+FFFD.
checkfree fn decode_utf8_lossy(s: const u8[:]) -> i64, i64 {
    let cp, size, _ = decode_utf8(s);
    return cp, size;
}

// Decodes one Unicode scalar from the end, replacing malformed subparts with U+FFFD.
checkfree fn decode_last_utf8_lossy(s: const u8[:]) -> i64, i64 {
    let cp, size, _ = decode_last_utf8(s);
    return cp, size;
}

// Invokes F(start, end, codepoint) for each decoded scalar or malformed maximal subpart.
fn char_indices<F>(s: const u8[:]) {
    var i: i64 = 0;
    let n = s.len;
    while i >= 0 && i < n {
        let cp, size, _ = decode_utf8(s[i..]);
        guard size > 0 else { break; }
        F(i, i + size, cp);
        i += size;
    }
}

// Encodes a Unicode scalar cp into 1..4 UTF-8 bytes without branches.
checkfree fn encode_utf8_scalar_bytes(cp: u32) -> u8, u8, u8, u8 {
    let b1 = (0xC0 | ((cp >> 6) & 0x1F)) as! u8;
    let b2_lead = (0xE0 | ((cp >> 12) & 0x0F)) as! u8;
    let b4_lead = (0xF0 | ((cp >> 18) & 0x07)) as! u8;
    let c1 = (0x80 | ((cp >> 12) & 0x3F)) as! u8;
    let c2 = (0x80 | ((cp >> 6) & 0x3F)) as! u8;
    let c3 = (0x80 | (cp & 0x3F)) as! u8;
    let lead = if cp < 0x80 {
        cp as! u8
    } else if cp < 0x800 {
        b1
    } else if cp < 0x10000 {
        b2_lead
    } else {
        b4_lead
    };
    let out1 = if cp < 0x800 { c3 } else if cp < 0x10000 { c2 } else { c1 };
    let out2 = if cp < 0x10000 { c3 } else { c2 };
    return lead, out1, out2, c3;
}

// Returns the UTF-8 byte width (1..4) for Unicode scalar cp (replacing surrogates/>U+10FFFF with U+FFFD).
checkfree inline fn utf8_encoded_len(cp: u32) -> i64 {
    let c = if cp > 0x10FFFF || (cp >= 0xD800 && cp <= 0xDFFF) { 0xFFFD as u32 } else { cp };
    if c < 0x80 { return 1; }
    if c < 0x800 { return 2; }
    if c < 0x10000 { return 3; }
    return 4;
}

// Appends UTF-8 bytes of Unicode scalar cp into dst, replacing invalid surrogates/>U+10FFFF with U+FFFD.
fn try_push_utf8_codepoint<B>(dst: B&, cp: u32) -> bool {
    let c = if cp > 0x10FFFF || (cp >= 0xD800 && cp <= 0xDFFF) { 0xFFFD as u32 } else { cp };
    let b0, b1, b2, b3 = encode_utf8_scalar_bytes(c);
    let needed = utf8_encoded_len(c);
    var tmp: u8[4] = [b0, b1, b2, b3];
    return buf_append(dst, tmp[..needed]);
}

// Clamps byte length max_bytes backward to a valid UTF-8 codepoint boundary in s.
checkfree fn clamp_utf8_prefix_len(s: const u8[:], max_bytes: i64) -> i64 {
    let slen = s.len;
    guard max_bytes > 0 else { return 0; }
    if slen <= max_bytes { return slen; }
    var cut = max_bytes;
    while cut > 0 && cut < slen && (s[cut] & 0xC0) == 0x80 {
        cut -= 1;
    }
    return cut;
}
