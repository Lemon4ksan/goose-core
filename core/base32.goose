// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// RFC 4648 Base32, Base32hex (extended hex), and Chrome extension a..p ID codecs.
namespace goose_core;

import std;
import core.codec;

// RFC 4648 Section 6 Base32 alphabets (lowercase and uppercase).
const BASE32_STD_LOWER: const u8[32] = [
    'a', 'b', 'c', 'd', 'e', 'f', 'g', 'h',
    'i', 'j', 'k', 'l', 'm', 'n', 'o', 'p',
    'q', 'r', 's', 't', 'u', 'v', 'w', 'x',
    'y', 'z', '2', '3', '4', '5', '6', '7',
];

const BASE32_STD_UPPER: const u8[32] = [
    'A', 'B', 'C', 'D', 'E', 'F', 'G', 'H',
    'I', 'J', 'K', 'L', 'M', 'N', 'O', 'P',
    'Q', 'R', 'S', 'T', 'U', 'V', 'W', 'X',
    'Y', 'Z', '2', '3', '4', '5', '6', '7',
];

// RFC 4648 Section 7 Base32hex alphabets (lowercase and uppercase).
const BASE32_HEX_LOWER: const u8[32] = [
    '0', '1', '2', '3', '4', '5', '6', '7',
    '8', '9', 'a', 'b', 'c', 'd', 'e', 'f',
    'g', 'h', 'i', 'j', 'k', 'l', 'm', 'n',
    'o', 'p', 'q', 'r', 's', 't', 'u', 'v',
];

const BASE32_HEX_UPPER: const u8[32] = [
    '0', '1', '2', '3', '4', '5', '6', '7',
    '8', '9', 'A', 'B', 'C', 'D', 'E', 'F',
    'G', 'H', 'I', 'J', 'K', 'L', 'M', 'N',
    'O', 'P', 'Q', 'R', 'S', 'T', 'U', 'V',
];

// Case-insensitive decode LUT for RFC 4648 Base32 (A-Z / a-z -> 0..25, 2-7 -> 26..31).
const BASE32_STD_DEC_LUT: const i8[256] = [
    -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    -1, -1, 26, 27, 28, 29, 30, 31, -1, -1, -1, -1, -1, -1, -1, -1,
    -1, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14,
    15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, -1, -1, -1, -1, -1,
    -1, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14,
    15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, -1, -1, -1, -1, -1,
    -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
];

// Case-insensitive decode LUT for RFC 4648 Base32hex (0-9 -> 0..9, A-V / a-v -> 10..31).
const BASE32_HEX_DEC_LUT: const i8[256] = [
    -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    0, 1, 2, 3, 4, 5, 6, 7, 8, 9, -1, -1, -1, -1, -1, -1,
    -1, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24,
    25, 26, 27, 28, 29, 30, 31, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    -1, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24,
    25, 26, 27, 28, 29, 30, 31, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
];

inline fn base32_drain_bits<B>(
    acc:       u32,
    bits:      u32&,
    emitted:   u32&,
    max_chars: u32,
    alphabet:  const u8[32]&,
    out:       B&,
) -> bool {
    while bits >= 5 {
        if max_chars > 0 && emitted >= max_chars {
            return true;
        }
        bits -= 5;
        let idx = ((acc >> bits) & 31) as! u8;
        guard buf_push(out, alphabet[idx]) else { return false; }
        emitted += 1;
    }
    return true;
}

inline fn base32_emit_padding<B>(emitted: u32, out: B&) -> bool {
    let rem = emitted & 7;
    if rem == 0 { return true; }
    let pad_len = 8 - rem;
    for _ in pad_len {
        guard buf_push(out, '=') else { return false; }
    }
    return true;
}

fn base32_encode_with<B>(
    src:       const u8[:],
    alphabet:  const u8[32]&,
    max_chars: u32,
    padded:    bool,
    out:       B&,
) -> bool {
    let mark = out.len;
    var committed = false;
    defer if !committed { out.resize(mark); };

    var acc:     u32 = 0;
    var bits:    u32 = 0;
    var emitted: u32 = 0;
    for b in src {
        if max_chars > 0 && emitted >= max_chars {
            committed = true;
            return true;
        }
        acc = (acc << 8) | (b as u32);
        bits += 8;
        guard base32_drain_bits(acc, bits, emitted, max_chars, alphabet, out) else {
            return false;
        }
    }
    if bits > 0 && (max_chars == 0 || emitted < max_chars) {
        let idx = ((acc << (5 - bits)) & 31) as! u8;
        guard buf_push(out, alphabet[idx]) else { return false; }
        emitted += 1;
    }
    if padded && max_chars == 0 {
        guard base32_emit_padding(emitted, out) else { return false; }
    }
    committed = true;
    return true;
}

checkfree fn strip_base32_padding(src: const u8[:], allow_padding: bool) -> const u8[:], bool {
    var end = src.len;
    while end > 0 && src[end - 1] == '=' {
        end -= 1;
    }
    let pad_count = src.len - end;
    if pad_count == 0 {
        return src, true;
    }
    guard allow_padding && (src.len & 7) == 0 else { return src[..0], false; }
    guard pad_count == 1 || pad_count == 3 || pad_count == 4 || pad_count == 6 else {
        return src[..0], false;
    }
    return src[..end], true;
}

fn base32_decode_with<B>(
    src:           const u8[:],
    lut:           const i8[256]&,
    allow_padding: bool,
    out:           B&,
) -> bool {
    let body, ok_pad = strip_base32_padding(src, allow_padding);
    guard ok_pad else { return false; }

    let mark = out.len;
    var committed = false;
    defer if !committed { out.resize(mark); };

    var acc:  u32 = 0;
    var bits: u32 = 0;
    for ch in body {
        let v = lut[ch];
        guard v >= 0 else { return false; }
        acc = (acc << 5) | (v as! u32);
        bits += 5;
        if bits >= 8 {
            bits -= 8;
            let byte_val = ((acc >> bits) & 0xFF) as! u8;
            guard buf_push(out, byte_val) else { return false; }
        }
    }
    let pad_mask = ((1 as u32) << bits) - 1;
    guard bits < 5 && (acc & pad_mask) == 0 else { return false; }
    committed = true;
    return true;
}

// Encodes src into RFC 4648 Section 6 Base32 (a-z / 2-7, or A-Z / 2-7 when uppercase is true).
fn base32_encode<B>(
    src:       const u8[:],
    out:       B&,
    uppercase: bool = false,
    padded:    bool = false,
) -> bool {
    if uppercase {
        return base32_encode_with(src, BASE32_STD_UPPER, 0, padded, out);
    }
    return base32_encode_with(src, BASE32_STD_LOWER, 0, padded, out);
}

// Encodes src into unpadded RFC 4648 Base32, stopping after at most max_chars when max_chars > 0.
fn base32_encode_prefix<B>(
    src:       const u8[:],
    max_chars: u32,
    out:       B&,
    uppercase: bool = false,
) -> bool {
    if uppercase {
        return base32_encode_with(src, BASE32_STD_UPPER, max_chars, false, out);
    }
    return base32_encode_with(src, BASE32_STD_LOWER, max_chars, false, out);
}

// Decodes RFC 4648 Section 6 Base32 (case-insensitive) into out.
// Rejects invalid bytes, non-canonical lengths, malformed padding, and non-zero trailing pad bits.
fn base32_decode<B>(src: const u8[:], out: B&, allow_padding: bool = true) -> bool {
    return base32_decode_with(src, BASE32_STD_DEC_LUT, allow_padding, out);
}

// Encodes src into RFC 4648 Section 7 Base32hex (0-9 / a-v, or 0-9 / A-V when uppercase is true).
fn base32hex_encode<B>(
    src:       const u8[:],
    out:       B&,
    uppercase: bool = false,
    padded:    bool = false,
) -> bool {
    if uppercase {
        return base32_encode_with(src, BASE32_HEX_UPPER, 0, padded, out);
    }
    return base32_encode_with(src, BASE32_HEX_LOWER, 0, padded, out);
}

// Decodes RFC 4648 Section 7 Base32hex (case-insensitive) into out.
// Rejects invalid bytes, non-canonical lengths, malformed padding, and non-zero trailing pad bits.
fn base32hex_decode<B>(src: const u8[:], out: B&, allow_padding: bool = true) -> bool {
    return base32_decode_with(src, BASE32_HEX_DEC_LUT, allow_padding, out);
}

// Encodes the first 16 bytes of src16 into a 32-char Chrome extension ID ('a'..'p').
fn encode_chrome_id_ap<B>(src16: const u8[:], out: B&) -> bool {
    guard src16.len >= 16 else { return false; }
    let mark = out.len;
    var committed = false;
    defer if !committed { out.resize(mark); };
    for b in src16[..16] {
        let pair: u8[2] = ['a' + (b >> 4), 'a' + (b & 0x0F)];
        guard buf_append(out, pair[..]) else { return false; }
    }
    committed = true;
    return true;
}

// Decodes a 32-char Chrome extension ID ('a'..'p') into out16.
checkfree fn decode_chrome_id_ap(src: const u8[:], out16: u8[16]&) -> bool {
    guard src.len == 32 else { return false; }
    for i in 16 {
        let p = i * 2;
        let pair = src[p..p + 2];
        let c0 = pair[0];
        let c1 = pair[1];
        guard c0 >= 'a' && c0 <= 'p' && c1 >= 'a' && c1 <= 'p' else { return false; }
        out16[i] = ((c0 - 'a') << 4) | (c1 - 'a');
    }
    return true;
}
