// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// RFC 4648 Base32, Base32hex (extended hex), and Chrome extension a..p ID codecs.
// Uses direct-slice pre-sized 5-byte <-> 8-char block codecs with 256-byte LUTs and rollback.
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

const BASE32_ENC_TAIL_CHARS: const i64[5] = [0, 2, 4, 5, 7];
const BASE32_DEC_TAIL_BYTES: const i64[8] = [0, -1, 1, -1, 2, 3, -1, 4];

checkfree inline fn base32_encoded_len(src_len: i64, max_chars: u32, padded: bool) -> i64 {
    if src_len <= 0 { return 0; }
    let full = src_len / 5;
    let rem = src_len % 5;
    let raw = full * 8 + BASE32_ENC_TAIL_CHARS[rem];
    if max_chars > 0 {
        return min<i64>(raw, max_chars);
    }
    if padded && rem > 0 {
        return (full + 1) * 8;
    }
    return raw;
}

checkfree inline fn base32_encode_block5_into(
    blk5:     const u8[:],
    dst8:     u8[:],
    alphabet: const u8[32]&,
) {
    guard blk5.len >= 5 && dst8.len >= 8 else { return; }
    let b0 = blk5[0];
    let b1 = blk5[1];
    let b2 = blk5[2];
    let b3 = blk5[3];
    let b4 = blk5[4];
    dst8[0] = alphabet[(b0 >> 3) & 31];
    dst8[1] = alphabet[(((b0 & 0x07) << 2) | (b1 >> 6)) & 31];
    dst8[2] = alphabet[(b1 >> 1) & 31];
    dst8[3] = alphabet[(((b1 & 0x01) << 4) | (b2 >> 4)) & 31];
    dst8[4] = alphabet[(((b2 & 0x0F) << 1) | (b3 >> 7)) & 31];
    dst8[5] = alphabet[(b3 >> 2) & 31];
    dst8[6] = alphabet[(((b3 & 0x03) << 3) | (b4 >> 5)) & 31];
    dst8[7] = alphabet[b4 & 31];
}

checkfree fn base32_encode_tail_into(
    tail:     const u8[:],
    dst:      u8[:],
    alphabet: const u8[32]&,
    padded:   bool,
) {
    let dlen = dst.len;
    let in_lim = min<i64>(tail.len, 5);
    guard in_lim >= 0 && in_lim <= tail.len else { return; }
    var acc:  u32 = 0;
    var bits: u32 = 0;
    var pos:  i64 = 0;
    for b in tail[..in_lim] {
        acc = (acc << 8) | b;
        bits += 8;
        while bits >= 5 && pos >= 0 && pos < dlen {
            bits -= 5;
            dst[pos] = alphabet[((acc >> bits) & 31) as! u8];
            pos += 1;
        }
        if pos >= dlen { return; }
    }
    if bits > 0 && pos >= 0 && pos < dlen {
        dst[pos] = alphabet[((acc << (5 - bits)) & 31) as! u8];
        pos += 1;
    }
    if padded {
        while pos >= 0 && pos < dlen {
            dst[pos] = '=';
            pos += 1;
        }
    }
}

// Branchless 80-byte -> 128-char SIMD Base32/Base32hex encoder (16x5 B -> 128 quintets -> ASCII).
checkfree simd fn base32_encode_80_simd(
    src:    const u8[:],
    qx:     u8[128]&,
    dst:    u8[128]&,
    is_hex: bool,
    upper:  bool,
) {
    guard src.len >= 80 else { return; }
    var i: i64 = 0;
    var o: i64 = 0;
    for _ in 16 {
        guard i >= 0 && i <= src.len - 5 && o >= 0 && o <= qx.len - 8 else { break; }
        let b0 = src[i];
        let b1 = src[i + 1];
        let b2 = src[i + 2];
        let b3 = src[i + 3];
        let b4 = src[i + 4];
        qx[o] = (b0 >> 3) & 31;
        qx[o + 1] = (((b0 & 0x07) << 2) | (b1 >> 6)) & 31;
        qx[o + 2] = (b1 >> 1) & 31;
        qx[o + 3] = (((b1 & 0x01) << 4) | (b2 >> 4)) & 31;
        qx[o + 4] = (((b2 & 0x0F) << 1) | (b3 >> 7)) & 31;
        qx[o + 5] = (b3 >> 2) & 31;
        qx[o + 6] = (((b3 & 0x03) << 3) | (b4 >> 5)) & 31;
        qx[o + 7] = b4 & 31;
        i += 5;
        o += 8;
    }
    let alpha_base: u8 = if upper { 'A' } else { 'a' };
    if is_hex {
        let diff = (alpha_base - 10) - '0';
        for k in 128 {
            let x = qx[k];
            let ge10: u8 = 0 - ((9 - x) >> 7);
            dst[k] = x + '0' + (ge10 & diff);
        }
    } else {
        let diff = ('2' - 26) - alpha_base;
        for k in 128 {
            let x = qx[k];
            let ge26: u8 = 0 - ((25 - x) >> 7);
            dst[k] = x + alpha_base + (ge26 & diff);
        }
    }
}

checkfree fn base32_encode_into_slice(
    src:      const u8[:],
    dst:      u8[:],
    alphabet: const u8[32]&,
    padded:   bool,
) {
    let n = src.len;
    let dlen = dst.len;
    var i: i64 = 0;
    var o: i64 = 0;
    if n >= 80 && dlen >= 128 {
        let is_hex = alphabet[0] == '0';
        let upper = if is_hex { alphabet[10] == 'A' } else { alphabet[0] == 'A' };
        var qx:  u8[128] = [0; 128];
        var out: u8[128] = [0; 128];
        while i >= 0 && i <= n - 80 && o >= 0 && o <= dlen - 128 {
            base32_encode_80_simd(src[i..i + 80], qx, out, is_hex, upper);
            dst[o..o + 128].copy_from(out[..]);
            i += 80;
            o += 128;
        }
    }
    while i >= 0 && i <= n - 5 && o >= 0 && o <= dlen - 8 {
        base32_encode_block5_into(src[i..i + 5], dst[o..o + 8], alphabet);
        i += 5;
        o += 8;
    }
    guard i >= 0 && i <= n && o >= 0 && o <= dlen else { return; }
    if o < dlen && i < n {
        base32_encode_tail_into(src[i..], dst[o..], alphabet, padded);
    }
}

fn base32_encode_with<B>(
    src:       const u8[:],
    alphabet:  const u8[32]&,
    max_chars: u32,
    padded:    bool,
    out:       B&,
) -> bool {
    let out_len = base32_encoded_len(src.len, max_chars, padded);
    if out_len == 0 { return true; }
    let mark = out.len;
    guard buf_grow_zero(out, out_len) else { return false; }
    let end = mark + out_len;
    guard mark >= 0 && end >= mark && end <= out.len else {
        out.resize(mark);
        return false;
    }
    base32_encode_into_slice(src, out[mark..end], alphabet, padded && max_chars == 0);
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

checkfree inline fn base32_decode_block8_into(
    blk8: const u8[:],
    dst5: u8[:],
    lut:  const i8[256]&,
) -> bool {
    guard blk8.len >= 8 && dst5.len >= 5 else { return false; }
    let v0 = lut[blk8[0]];
    let v1 = lut[blk8[1]];
    let v2 = lut[blk8[2]];
    let v3 = lut[blk8[3]];
    let v4 = lut[blk8[4]];
    let v5 = lut[blk8[5]];
    let v6 = lut[blk8[6]];
    let v7 = lut[blk8[7]];
    guard (v0 | v1 | v2 | v3 | v4 | v5 | v6 | v7) >= 0 else { return false; }
    let u0 = v0 as! u32;
    let u1 = v1 as! u32;
    let u2 = v2 as! u32;
    let u3 = v3 as! u32;
    let u4 = v4 as! u32;
    let u5 = v5 as! u32;
    let u6 = v6 as! u32;
    let u7 = v7 as! u32;
    dst5[0] = ((u0 << 3) | (u1 >> 2)) as! u8;
    dst5[1] = (((u1 & 3) << 6) | (u2 << 1) | (u3 >> 4)) as! u8;
    dst5[2] = (((u3 & 15) << 4) | (u4 >> 1)) as! u8;
    dst5[3] = (((u4 & 1) << 7) | (u5 << 2) | (u6 >> 3)) as! u8;
    dst5[4] = (((u6 & 7) << 5) | u7) as! u8;
    return true;
}

checkfree fn base32_decode_tail_into(tail: const u8[:], dst: u8[:], lut: const i8[256]&) -> bool {
    let dlen = dst.len;
    var acc:  u32 = 0;
    var bits: u32 = 0;
    var pos:  i64 = 0;
    for ch in tail {
        let v = lut[ch];
        guard v >= 0 else { return false; }
        acc = (acc << 5) | (v as! u32);
        bits += 5;
        if bits >= 8 {
            bits -= 8;
            guard pos >= 0 && pos < dlen else { return false; }
            dst[pos] = ((acc >> bits) & 0xFF) as! u8;
            pos += 1;
        }
    }
    let pad_mask = ((1 as u32) << bits) - 1;
    return bits < 5 && (acc & pad_mask) == 0 && pos == dlen;
}

checkfree fn base32_decode_into_slice(body: const u8[:], dst: u8[:], lut: const i8[256]&) -> bool {
    let n = body.len;
    let dlen = dst.len;
    var i: i64 = 0;
    var o: i64 = 0;
    while i >= 0 && i <= n - 8 && o >= 0 && o <= dlen - 5 {
        guard base32_decode_block8_into(body[i..i + 8], dst[o..o + 5], lut) else { return false; }
        i += 8;
        o += 5;
    }
    guard i >= 0 && i <= n && o >= 0 && o <= dlen else { return false; }
    if i < n {
        return base32_decode_tail_into(body[i..], dst[o..], lut);
    }
    return o == dlen;
}

fn base32_decode_with<B>(
    src:           const u8[:],
    lut:           const i8[256]&,
    allow_padding: bool,
    out:           B&,
) -> bool {
    let body, ok_pad = strip_base32_padding(src, allow_padding);
    guard ok_pad else { return false; }
    let rem = (body.len & 7) as! u8;
    let tail_bytes = BASE32_DEC_TAIL_BYTES[rem];
    guard tail_bytes >= 0 else { return false; }
    let out_len = (body.len >> 3) * 5 + tail_bytes;
    if out_len == 0 { return true; }

    let mark = out.len;
    var committed = false;
    defer if !committed { out.resize(mark); };
    guard buf_grow_zero(out, out_len) else { return false; }
    let end = mark + out_len;
    guard mark >= 0 && end >= mark && end <= out.len else { return false; }
    guard base32_decode_into_slice(body, out[mark..end], lut) else { return false; }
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
