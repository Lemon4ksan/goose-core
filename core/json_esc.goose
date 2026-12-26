// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// Zero-allocation RFC 8259 JSON string escaping, formatting, escape decoding, and bounded reader bridge.
namespace goose_core;

import std;
import json;
import core.ct;
import core.math;
import core.codec;
import core.utf8;

// Returns true if s contains no characters requiring RFC 8259 Section 7 escaping.
checkfree inline fn is_json_plain_string(s: const u8[:]) -> bool {
    for c in s {
        if c < 0x20 || c == '"' || c == '\\' { return false; }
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

// Appends s to out with RFC 8259 Section 7 escape sequences (without surrounding quotes).
fn escape_json_string<B>(s: const u8[:], out: B&) {
    let hex_chars = HEX_DIGITS_CASE[0];
    for b in s {
        let seq = json_short_escape_seq(b);
        if seq.len > 0 {
            out.append(seq);
        } else if b < 0x20 {
            let esc: u8[6] = ['\\', 'u', '0', '0', hex_chars[(b >> 4) & 0x0F], hex_chars[b & 0x0F]];
            out.append(esc[..]);
        } else {
            out.push(b);
        }
    }
}

inline fn format_json_quoted_with<B>(out: B&, s: const u8[:], suffix: const u8[:]) {
    out.push('"');
    if is_json_plain_string(s) {
        out.append(s);
    } else {
        escape_json_string(s, out);
    }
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
    if b < 0x20 {
        let hex_chars = HEX_DIGITS_CASE[0];
        let esc: u8[6] = ['\\', 'u', '0', '0', hex_chars[(b >> 4) & 0x0F], hex_chars[b & 0x0F]];
        return buf_append(out, esc[..]);
    }
    return buf_push(out, b);
}

// Fallibly appends s to out with RFC 8259 Section 7 escapes, rolling back on overflow.
fn try_escape_json_string<B>(s: const u8[:], out: B&) -> bool {
    let saved_len = out.len;
    var committed = false;
    defer if !committed { out.resize(saved_len); };
    for b in s {
        guard try_escape_json_byte(b, out) else { return false; }
    }
    committed = true;
    return true;
}

inline fn try_format_json_quoted_with<B>(out: B&, s: const u8[:], suffix: const u8[:]) -> bool {
    let saved_len = out.len;
    var committed = false;
    defer if !committed { out.resize(saved_len); };
    guard buf_push(out, '"' as u8) else { return false; }
    if is_json_plain_string(s) {
        guard buf_append(out, s) else { return false; }
    } else {
        guard try_escape_json_string(s, out) else { return false; }
    }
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

fn decode_json_escape_step<B>(rest: const u8[:], dst: B&) -> const u8[:], bool {
    guard rest.len > 0 else { return rest, false; }
    let e = rest[0];
    let after_e = rest[1..];
    if e == 'u' {
        let cp, tail, ok_u = advance_json_unicode(after_e);
        return tail, ok_u && try_push_utf8_codepoint(dst, cp);
    }
    let decoded_b, ok_short = map_json_short_escape(e);
    return after_e, ok_short && buf_push(dst, decoded_b);
}

// Decodes an escaped JSON string body text[at..end] directly into dst.
// Scrubs and clears dst on invalid escapes, invalid UTF-8, or destination overflow.
fn decode_json_string_into<B>(text: const u8[:], at: i64, end: i64, dst: B&) -> bool {
    dst.clear();
    guard at >= 0 && end >= at && end <= text.len else { return false; }
    var rest = text[at..end];
    while rest.len > 0 {
        let c = rest[0];
        rest = rest[1..];
        if c != '\\' {
            guard c >= 0x20 && c != '"' && buf_push(dst, c) else {
                scrub_and_clear_decoded(dst);
                return false;
            }
            continue;
        }
        let next_rest, ok_esc = decode_json_escape_step(rest, dst);
        rest = next_rest;
        guard ok_esc else {
            scrub_and_clear_decoded(dst);
            return false;
        }
    }
    guard validate_utf8(dst[..]) else { scrub_and_clear_decoded(dst); return false; }
    return true;
}

// Validates an escaped or raw JSON string body text[at..end] for strict UTF-8 and valid surrogates.
checkfree fn validate_json_string_body(text: const u8[:], at: i64, end: i64) -> bool {
    guard at >= 0 && end >= at && end <= text.len else { return false; }
    var rest = text[at..end];
    while rest.len > 0 {
        let c = rest[0];
        if c == '\\' {
            rest = rest[1..];
            guard rest.len > 0 else { return false; }
            let e = rest[0];
            rest = rest[1..];
            if e == 'u' {
                let _, tail, ok_u = advance_json_unicode(rest);
                rest = tail;
                guard ok_u else { return false; }
            } else {
                let _, ok_short = map_json_short_escape(e);
                guard ok_short else { return false; }
            }
            continue;
        }
        let cp, sz, ok_cp = decode_utf8(rest);
        guard ok_cp && sz > 0 && sz <= rest.len && cp >= 0x20 && cp != '"' else { return false; }
        rest = rest[sz..];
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
