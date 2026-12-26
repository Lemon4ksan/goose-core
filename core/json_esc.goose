// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// Zero-allocation RFC 8259 JSON string escaping, SWAR fast-skip, escape decoding, and bounded reader bridge.
namespace goose_core;

import std;
import json;
import core.ct;
import core.bits;
import core.math;
import core.codec;
import core.utf8;

// 64-bit SWAR mask setting bit 7 on any byte < 0x20, >= 0x80, '"', or '\\'.
checkfree inline fn swar_json_special_mask(w: u64) -> u64 {
    let high = w & 0x8080808080808080;
    let lo = w & 0x7F7F7F7F7F7F7F7F;
    let lt20 = (lo - 0x2020202020202020) & (~lo) & 0x8080808080808080;
    return high | lt20
        | swar_eq_mask_spread(w, 0x2222222222222222)
        | swar_eq_mask_spread(w, 0x5C5C5C5C5C5C5C5C);
}

// Advances from start over clean ASCII bytes (>= 0x20, < 0x80, != '"', != '\\') using 64-bit SWAR.
checkfree fn swar_skip_json_clean(s: const u8[:], start: i64) -> i64 {
    let n = s.len;
    var i = start;
    while i >= 0 && i <= n - 8 {
        let m = swar_json_special_mask(read_le_u64(s, i));
        if m != 0 {
            return i + (ctz(m) >> 3);
        }
        i += 8;
    }
    while i >= 0 && i < n {
        let c = s[i];
        if c < 0x20 || c >= 0x80 || c == '"' || c == '\\' { return i; }
        i += 1;
    }
    return i;
}

// Returns true if s contains no characters requiring RFC 8259 Section 7 escaping.
checkfree fn is_json_plain_string(s: const u8[:]) -> bool {
    let n = s.len;
    var i: i64 = 0;
    while i >= 0 && i < n {
        i = swar_skip_json_clean(s, i);
        guard i >= 0 && i < n else { return true; }
        let c = s[i];
        if c < 0x20 || c == '"' || c == '\\' { return false; }
        i += 1;
    }
    return true;
}

// Returns the 2-byte RFC 8259 Section 7 short escape sequence for b, or empty if none applies.
checkfree inline fn json_short_escape_seq(b: u8) -> const u8[:] {
    if b == '"' { return "\\\""; }
    if b == '\\' { return "\\\\"; }
    if b == '\r' { return "\\r"; }
    if b == '\n' { return "\\n"; }
    if b == '\t' { return "\\t"; }
    if b == 8 { return "\\b"; }
    if b == 12 { return "\\f"; }
    return "";
}

inline fn append_json_escaped_byte<B>(b: u8, out: B&) {
    let seq = json_short_escape_seq(b);
    if seq.len > 0 {
        out.append(seq);
        return;
    }
    let hex_chars = HEX_DIGITS_CASE[0];
    let esc: u8[6] = ['\\', 'u', '0', '0', hex_chars[(b >> 4) & 0x0F], hex_chars[b & 0x0F]];
    out.append(esc[..]);
}

// Appends s to out with RFC 8259 Section 7 escape sequences (without surrounding quotes).
// Uses 64-bit SWAR fast-skip to bulk-copy clean ASCII spans.
fn escape_json_string<B>(s: const u8[:], out: B&) {
    let n = s.len;
    var run_start: i64 = 0;
    var i:         i64 = 0;
    while i >= 0 && i < n {
        i = swar_skip_json_clean(s, i);
        guard i >= 0 && i < n else { break; }
        let b = s[i];
        if b >= 0x80 {
            i += 1;
            continue;
        }
        if i > run_start && run_start >= 0 && i <= n {
            out.append(s[run_start..i]);
        }
        append_json_escaped_byte(b, out);
        i += 1;
        run_start = i;
    }
    if run_start >= 0 && run_start < n {
        out.append(s[run_start..n]);
    }
}

inline fn format_json_quoted_with<B>(out: B&, s: const u8[:], suffix: const u8[:]) {
    out.push('"');
    escape_json_string(s, out);
    out.append(suffix);
}

// Formats s as a double-quoted RFC 8259 Section 7 JSON string into out.
fn format_json_string<B>(out: B&, s: const u8[:]) {
    format_json_quoted_with(out, s, "\"");
}

// Formats key as a double-quoted JSON object member name followed by ':' into out.
fn format_json_key<B>(out: B&, key: const u8[:]) {
    format_json_quoted_with(out, key, "\":");
}

inline fn try_escape_json_byte<B>(b: u8, out: B&) -> bool {
    let seq = json_short_escape_seq(b);
    if seq.len > 0 {
        return buf_append(out, seq);
    }
    let hex_chars = HEX_DIGITS_CASE[0];
    let esc: u8[6] = ['\\', 'u', '0', '0', hex_chars[(b >> 4) & 0x0F], hex_chars[b & 0x0F]];
    return buf_append(out, esc[..]);
}

inline fn try_flush_json_run<B>(s: const u8[:], run_start: i64, end: i64, out: B&) -> bool {
    if end <= run_start { return true; }
    guard run_start >= 0 && end <= s.len else { return false; }
    return buf_append(out, s[run_start..end]);
}

// Fallibly appends s to out with RFC 8259 Section 7 escapes, rolling back on overflow.
// Uses 64-bit SWAR fast-skip to bulk-copy clean ASCII spans.
fn try_escape_json_string<B>(s: const u8[:], out: B&) -> bool {
    let saved_len = out.len;
    var committed = false;
    defer if !committed { out.resize(saved_len); };
    let n = s.len;
    var run_start: i64 = 0;
    var i:         i64 = 0;
    while i >= 0 && i < n {
        i = swar_skip_json_clean(s, i);
        guard i >= 0 && i < n else { break; }
        let b = s[i];
        if b >= 0x80 {
            i += 1;
            continue;
        }
        guard try_flush_json_run(s, run_start, i, out)
            && try_escape_json_byte(b, out) else {
            return false;
        }
        i += 1;
        run_start = i;
    }
    guard try_flush_json_run(s, run_start, n, out) else { return false; }
    committed = true;
    return true;
}

inline fn try_format_json_quoted_with<B>(out: B&, s: const u8[:], suffix: const u8[:]) -> bool {
    let saved_len = out.len;
    var committed = false;
    defer if !committed { out.resize(saved_len); };
    guard buf_push(out, '"' as u8) else { return false; }
    guard try_escape_json_string(s, out) else { return false; }
    guard buf_append(out, suffix) else { return false; }
    committed = true;
    return true;
}

// Fallibly formats s as a double-quoted RFC 8259 Section 7 JSON string into out.
fn try_format_json_string<B>(out: B&, s: const u8[:]) -> bool {
    return try_format_json_quoted_with(out, s, "\"");
}

// Fallibly formats key as a double-quoted JSON object member name followed by ':' into out.
fn try_format_json_key<B>(out: B&, key: const u8[:]) -> bool {
    return try_format_json_quoted_with(out, key, "\":");
}

// Packs four 4-bit hex digit values into a 16-bit code unit.
checkfree inline fn pack_hex4_u32(d0: i32, d1: i32, d2: i32, d3: i32) -> u32 {
    return ((d0 as! u32) << 12) | ((d1 as! u32) << 8) | ((d2 as! u32) << 4) | (d3 as! u32);
}

// Combines a UTF-16 high surrogate (0xD800..0xDBFF) and low surrogate (0xDC00..0xDFFF) into a scalar.
checkfree inline fn combine_utf16_surrogates(hi: u32, lo: u32) -> u32 {
    return 0x10000 + ((hi - 0xD800) << 10) + (lo - 0xDC00);
}

// Parses 4 hexadecimal digits from text[pos..pos + 4] into a 16-bit code unit.
checkfree fn parse_json_hex4(text: const u8[:], pos: i64, end: i64) -> u32, bool {
    guard pos >= 0 && end >= pos && end <= text.len else { return 0, false; }
    let w = text[pos..end];
    guard w.len >= 4 else { return 0, false; }
    let d0 = hex_digit_to_val(w[0]);
    let d1 = hex_digit_to_val(w[1]);
    let d2 = hex_digit_to_val(w[2]);
    let d3 = hex_digit_to_val(w[3]);
    guard (d0 | d1 | d2 | d3) >= 0 else { return 0, false; }
    return pack_hex4_u32(d0, d1, d2, d3), true;
}

// Maps single-character JSON escape e to its decoded byte.
checkfree fn map_json_short_escape(e: u8) -> u8, bool {
    if e == '"' || e == '\\' || e == '/' { return e, true; }
    if e == 'n' { return '\n', true; }
    if e == 't' { return '\t', true; }
    if e == 'r' { return '\r', true; }
    if e == 'b' { return 8, true; }
    if e == 'f' { return 12, true; }
    return 0, false;
}

// Decodes a \uXXXX escape (and optional UTF-16 low surrogate pair) starting at text[pos].
checkfree fn decode_json_unicode_escape(text: const u8[:], pos: i64, end: i64) -> u32, i64, bool {
    let hi, ok_hi = parse_json_hex4(text, pos, end);
    guard ok_hi else { return 0, pos, false; }
    let after_hi = add_sat_i64(pos, 4);
    if hi < 0xD800 || hi > 0xDFFF {
        return hi, after_hi, true;
    }
    guard hi < 0xDC00 && after_hi >= 0 && end >= after_hi && end <= text.len else {
        return 0, pos, false;
    }
    let tail = text[after_hi..end];
    guard tail.len >= 6 && tail[0] == '\\' && tail[1] == 'u' else {
        return 0, pos, false;
    }
    let lo_start = add_sat_i64(after_hi, 2);
    let lo, ok_lo = parse_json_hex4(text, lo_start, end);
    guard ok_lo && lo >= 0xDC00 && lo <= 0xDFFF else { return 0, pos, false; }
    return combine_utf16_surrogates(hi, lo), add_sat_i64(after_hi, 6), true;
}

inline fn scrub_and_clear_decoded<B>(dst: B&) {
    for i in dst.len {
        dst[i] = 0;
    }
    dst.clear();
}

// Decodes a \uXXXX escape at the front of rest and returns (cp, tail, ok).
checkfree fn advance_json_unicode(rest: const u8[:]) -> u32, const u8[:], bool {
    let cp, adv, ok = decode_json_unicode_escape(rest, 0, rest.len);
    guard ok && adv >= 0 && adv <= rest.len else { return 0, rest, false; }
    return cp, rest[adv..], true;
}

fn decode_json_escape_at<B>(body: const u8[:], pos: i64, dst: B&) -> i64, bool {
    let n = body.len;
    guard pos >= 0 && pos < n else { return pos, false; }
    let e = body[pos];
    let after_e = pos + 1;
    if e == 'u' {
        let cp, next_pos, ok_u = decode_json_unicode_escape(body, after_e, n);
        return next_pos, ok_u && try_push_utf8_codepoint(dst, cp);
    }
    let decoded_b, ok_short = map_json_short_escape(e);
    return after_e, ok_short && buf_push(dst, decoded_b);
}

fn decode_json_nonclean_at<B>(
    body:          const u8[:],
    pos:           i64,
    dst:           B&,
    saw_non_ascii: bool&,
) -> i64, bool {
    guard pos >= 0 && pos < body.len else { return pos, false; }
    let c = body[pos];
    if c == '\\' {
        return decode_json_escape_at(body, pos + 1, dst);
    }
    if c >= 0x80 {
        saw_non_ascii = true;
        return pos + 1, buf_push(dst, c);
    }
    return pos, false;
}

// Decodes an escaped JSON string body text[at..end] directly into dst.
// Uses 64-bit SWAR fast-skip over clean ASCII spans; scrubs and clears dst on error.
fn decode_json_string_into<B>(text: const u8[:], at: i64, end: i64, dst: B&) -> bool {
    dst.clear();
    guard at >= 0 && end >= at && end <= text.len else { return false; }
    let body = text[at..end];
    let n = body.len;
    var i:             i64  = 0;
    var saw_non_ascii: bool = false;
    while i >= 0 && i < n {
        let next = swar_skip_json_clean(body, i);
        guard try_flush_json_run(body, i, next, dst) else {
            scrub_and_clear_decoded(dst);
            return false;
        }
        guard next >= 0 && next < n else { break; }
        let after_pos, ok_step = decode_json_nonclean_at(body, next, dst, saw_non_ascii);
        guard ok_step else {
            scrub_and_clear_decoded(dst);
            return false;
        }
        i = after_pos;
    }
    if saw_non_ascii {
        guard validate_utf8(dst[..]) else { scrub_and_clear_decoded(dst); return false; }
    }
    return true;
}

checkfree fn validate_json_escape_at(body: const u8[:], e_pos: i64) -> i64, bool {
    let n = body.len;
    guard e_pos >= 0 && e_pos < n else { return e_pos, false; }
    let e = body[e_pos];
    if e == 'u' {
        let _, next_pos, ok_u = decode_json_unicode_escape(body, e_pos + 1, n);
        return next_pos, ok_u;
    }
    let _, ok_short = map_json_short_escape(e);
    return e_pos + 1, ok_short;
}

// Validates an escaped or raw JSON string body text[at..end] for strict UTF-8 and valid surrogates.
checkfree fn validate_json_string_body(text: const u8[:], at: i64, end: i64) -> bool {
    guard at >= 0 && end >= at && end <= text.len else { return false; }
    let body = text[at..end];
    let n = body.len;
    var i: i64 = 0;
    while i >= 0 && i < n {
        i = swar_skip_json_clean(body, i);
        guard i >= 0 && i < n else { return true; }
        if body[i] == '\\' {
            let next_pos, ok_esc = validate_json_escape_at(body, i + 1);
            guard ok_esc else { return false; }
            i = next_pos;
            continue;
        }
        let cp, sz, ok_cp = decode_utf8(body[i..]);
        guard ok_cp && sz > 0 && sz <= n - i && cp >= 0x20 && cp != '"' else { return false; }
        i += sz;
    }
    return true;
}

// Scans a JSON string token starting at r.pos (skipping leading RFC 8259 whitespace),
// advancing r.pos past the closing quote.
fn scan_json_string_token(r: json::Reader&) -> i64, i64, bool, bool {
    var qpos = r.pos;
    let tlen = r.text.len;
    while qpos >= 0 && qpos < tlen {
        let c = r.text[qpos];
        if c == ' ' || c == '\t' || c == '\r' || c == '\n' {
            qpos += 1;
        } else {
            break;
        }
    }
    r.pos = qpos;
    guard qpos >= 0 && qpos < tlen && r.text[qpos] == '"' else {
        json::fail(r, "expected a string");
        return 0, 0, false, false;
    }
    let start = add_sat_i64(qpos, 1);
    let end, escaped = json::scan_string(r.text, start);
    guard start >= 0 && end >= start && end <= r.text.len else {
        json::fail(r, "bad string");
        return 0, 0, false, false;
    }
    r.pos = add_sat_i64(end, 1);
    if escaped {
        guard json::valid_escapes(r.text, start, end) else {
            r.pos = sub_sat_i64(start, 1);
            json::fail(r, "bad escape");
            return 0, 0, false, false;
        }
    }
    return start, end, escaped, true;
}

// Reads a JSON string token from r into growable dst with strict UTF-8 and surrogate checks.
fn read_json_string_growable(r: json::Reader&, dst: u8[>..]&) -> bool {
    dst.clear();
    let start, end, escaped, ok = scan_json_string_token(r);
    guard ok && start >= 0 && end >= start && end <= r.text.len else { return false; }
    if escaped {
        guard decode_json_string_into(r.text, start, end, dst) else {
            json::fail(r, "invalid utf-8 or escape");
            return false;
        }
        return true;
    }
    let raw = r.text[start..end];
    guard validate_utf8(raw) else {
        json::fail(r, "invalid utf-8");
        return false;
    }
    dst.append(raw);
    return true;
}

// Reads a JSON string token from r directly into bounded buffer dst without heap scratch allocation.
// Sets r.error on invalid UTF-8/escape; returns false without failing r on capacity overflow.
fn read_json_string_into<B>(r: json::Reader&, dst: B&) -> bool {
    dst.clear();
    let start, end, escaped, ok = scan_json_string_token(r);
    guard ok && start >= 0 && end >= start && end <= r.text.len else { return false; }
    if escaped {
        if decode_json_string_into(r.text, start, end, dst) {
            return true;
        }
        if !validate_json_string_body(r.text, start, end) {
            json::fail(r, "invalid utf-8 or escape");
        }
        return false;
    }
    let raw = r.text[start..end];
    guard validate_utf8(raw) else {
        json::fail(r, "invalid utf-8");
        return false;
    }
    return buf_append(dst, raw);
}
