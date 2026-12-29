// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// RUN: goose build -O2 -o %t.exe %s
// RUN: %t.exe | %FileCheck %s

import std;
import goose_core from "..";

fn test_codec_and_buffers() {
    var fixed: u8[..5] = [];
    assert(goose_core::buf_append(fixed, "abc"));
    assert(goose_core::buf_push(fixed, 'd'));
    assert(goose_core::buf_push(fixed, 'e'));
    assert(!goose_core::buf_push(fixed, 'f'));
    assert(fixed[..] == "abcde");

    goose_core::compact_wire_buffer(fixed, 2);
    assert(fixed[..] == "cde");
    goose_core::compact_wire_buffer(fixed, 10);
    assert(fixed.len == 0);

    assert(goose_core::buf_set(fixed, "12345"));
    assert(!goose_core::buf_set(fixed, "123456"));
    assert(fixed[..] == "12345");

    var dyn: u8[>..] = [];
    assert(goose_core::buf_append(dyn, "hello"));
    assert(goose_core::buf_set(dyn, "world"));
    assert(dyn[..] == "world");

    assert(goose_core::ascii_to_upper('z') == 'Z' && goose_core::ascii_to_upper('1') == '1');
    assert(goose_core::is_ascii_lower('m') && !goose_core::is_ascii_lower('M'));
    assert(goose_core::is_ascii_upper('M') && !goose_core::is_ascii_upper('m'));
    assert(goose_core::is_ascii_alphanumeric('7') && !goose_core::is_ascii_alphanumeric('-'));
    assert(goose_core::is_ascii_hexdigit('f') && !goose_core::is_ascii_hexdigit('g'));
    assert(goose_core::is_ascii_printable(' ') && !goose_core::is_ascii_printable('\n'));

    assert(goose_core::eq_ascii_fold("Content-Type", "content-type"));
    assert(goose_core::eq_ascii_fold("Transfer-Encoding-Long-Header", "transfer-encoding-long-header"));
    assert(!goose_core::eq_ascii_fold("Transfer-Encoding", "Transfer-Encodinx"));
    let stripped, ok_st = goose_core::strip_prefix_fold("0Xdeadbeef", "0x");
    assert(ok_st && stripped == "deadbeef");

    let h0, ok_h0 = goose_core::hex_nibble('f');
    assert(ok_h0 && h0 == 15);
    let _, bad_h = goose_core::hex_nibble('g');
    assert(!bad_h);
    assert(goose_core::nibble_hex_lower(10) == 'a');
    assert(goose_core::nibble_hex_upper(10) == 'A');

    var hex_out: u8[..8] = [];
    assert(goose_core::encode_hex("\xDE\xAD\xBE\xEF", hex_out, false));
    assert(hex_out[..] == "deadbeef");
    var hex_small: u8[..4] = [];
    assert(!goose_core::encode_hex("\xDE\xAD\xBE\xEF", hex_small, true));
    assert(hex_small.len == 0);

    var raw_out: u8[..8] = [];
    assert(goose_core::decode_hex("DeAdBeEf", raw_out));
    assert(raw_out[..] == "\xDE\xAD\xBE\xEF");
    assert(!goose_core::decode_hex("abc", raw_out));
    assert(!goose_core::decode_hex("zz", raw_out));

    let u1, oku1 = goose_core::parse_u64_dec("18446744073709551615");
    assert(oku1 && u1 == goose_core::U64_MAX);
    let _, oku_ovf = goose_core::parse_u64_dec("18446744073709551616");
    assert(!oku_ovf);
    let u2, oku2 = goose_core::parse_u64_dec("000042");
    assert(oku2 && u2 == 42);
    let _, oku_empty = goose_core::parse_u64_dec("");
    assert(!oku_empty);

    let i1, oki1 = goose_core::parse_i64_dec("-9223372036854775808");
    assert(oki1 && i1 == goose_core::I64_MIN);
    let i2, oki2 = goose_core::parse_i64_dec("+9223372036854775807");
    assert(oki2 && i2 == goose_core::I64_MAX);
    let _, oki_bad1 = goose_core::parse_i64_dec("-9223372036854775809");
    let _, oki_bad2 = goose_core::parse_i64_dec("9223372036854775808");
    assert(!oki_bad1 && !oki_bad2);

    let u32v, oku32 = goose_core::parse_u32_dec("4294967295");
    assert(oku32 && u32v == goose_core::U32_MAX);
    let _, oku32_bad = goose_core::parse_u32_dec("4294967296");
    assert(!oku32_bad);
    let i32v, oki32 = goose_core::parse_i32_dec("-2147483648");
    assert(oki32 && i32v == goose_core::I32_MIN);

    let hx1, okhx1 = goose_core::parse_u64_hex("0x1a2B3c4D");
    assert(okhx1 && hx1 == 0x1A2B3C4D);
    let _, okhx_ovf = goose_core::parse_u64_hex("0x10000000000000000");
    assert(!okhx_ovf);
    let hx32, okhx32 = goose_core::parse_u32_hex("0xdeadBEEF");
    assert(okhx32 && hx32 == 0xDEADBEEF);
    let hx8, okhx8 = goose_core::parse_u8_hex("FF");
    assert(okhx8 && hx8 == 255);

    var fmt: u8[..80] = [];
    goose_core::format_u64_dec(0, fmt);
    fmt.push(',');
    goose_core::format_u32_dec(42, fmt);
    fmt.push(',');
    goose_core::format_i64_dec(goose_core::I64_MIN, fmt);
    fmt.push(',');
    goose_core::format_u64_hex(0xCAFE, fmt, true);
    fmt.push(',');
    goose_core::format_u32_hex(0xbeef, fmt, false);
    fmt.push(',');
    goose_core::format_u8_hex(0x0A, fmt, false);
    fmt.push(',');
    goose_core::format_u64_hex_fixed(0x42, 6, fmt, true);
    assert(fmt[..] == "0,42,-9223372036854775808,CAFE,beef,0a,000042");

    var f_i64: u8[..8] = [];
    assert(goose_core::try_format_i64_dec(-12345, f_i64));
    assert(f_i64[..] == "-12345");
    assert(!goose_core::try_format_i64_dec(123456, f_i64));

    var dst: u8[24] = [0; 24];
    let n_toa = goose_core::fast_u64toa(goose_core::U64_MAX, dst[..]);
    assert(n_toa == 20 && dst[..20] == "18446744073709551615");
    assert(goose_core::fast_u64toa(100, dst[..2]) == 0);
}

fn test_utf8() {
    assert(goose_core::is_pure_ascii(""));
    assert(goose_core::is_pure_ascii("0123456789abcdefghijklmnopqrstuvwxyz"));
    assert(!goose_core::is_pure_ascii("0123456789abcdef\x80"));

    assert(goose_core::find_crlf("Host: example.com\r\nUser-Agent: x\r\n") == 17);
    assert(goose_core::find_crlf("abc\rdef\r\n") == 7);
    assert(goose_core::find_crlf("no-crlf-here\r") == -1);

    assert(goose_core::validate_utf8("Hello, \xC3\xA9 \xE2\x82\xAC \xF0\x9F\x98\x80"));
    assert(!goose_core::validate_utf8("\xC0\xAF")); // Overlong 2-byte
    assert(!goose_core::validate_utf8("\xE0\x9F\x80")); // Overlong 3-byte
    assert(!goose_core::validate_utf8("\xED\xA0\x80")); // UTF-16 high surrogate
    assert(!goose_core::validate_utf8("\xF0\x8F\x80\x80")); // Overlong 4-byte
    assert(!goose_core::validate_utf8("\xF4\x90\x80\x80")); // Above U+10FFFF
    assert(!goose_core::validate_utf8("\xF0\x9F\x98")); // Truncated 4-byte

    // Streaming Hoehrmann DFA split across every byte of U+1F600
    var dfa_state = goose_core::UTF8_DFA_ACCEPT;
    assert(goose_core::validate_utf8_dfa_chunk("prefix-16-bytes!", dfa_state, false));
    assert(goose_core::validate_utf8_dfa_chunk("\xF0", dfa_state, false));
    assert(goose_core::validate_utf8_dfa_chunk("\x9F\x98", dfa_state, false));
    assert(goose_core::validate_utf8_dfa_chunk("\x80", dfa_state, true));

    var bad_state = goose_core::UTF8_DFA_ACCEPT;
    assert(goose_core::validate_utf8_dfa_chunk("\xE2\x82", bad_state, false));
    assert(!goose_core::validate_utf8_dfa_chunk("", bad_state, true));

    let cp1, sz1, v1 = goose_core::decode_utf8("\xF0\x9F\x98\x80!");
    assert(v1 && cp1 == 0x1F600 && sz1 == 4);
    let cp2, sz2, v2 = goose_core::decode_last_utf8("!\xC3\xA9");
    assert(v2 && cp2 == 0xE9 && sz2 == 2);
    let cp_bad, sz_bad = goose_core::decode_utf8_lossy("\xE2\x82!");
    assert(cp_bad == 0xFFFD && sz_bad == 2);
    let cp_lbad, sz_lbad = goose_core::decode_last_utf8_lossy("!\xE2\x82");
    assert(cp_lbad == 0xFFFD && sz_lbad == 2);

    var ci_count: i64 = 0;
    var ci_sum:   i64 = 0;
    var ci_span:  i64 = 0;
    goose_core::char_indices("A\xC3\xA9") { st, en, cp =>
        ci_count += 1;
        ci_sum += cp;
        ci_span += en - st;
    };
    assert(ci_count == 2 && ci_sum == 0x41 + 0xE9 && ci_span == 3);

    var enc: u8[..16] = [];
    assert(goose_core::try_push_utf8_codepoint(enc, 0x41));
    assert(goose_core::try_push_utf8_codepoint(enc, 0xE9));
    assert(goose_core::try_push_utf8_codepoint(enc, 0x20AC));
    assert(goose_core::try_push_utf8_codepoint(enc, 0x1F600));
    assert(enc[..] == "A\xC3\xA9\xE2\x82\xAC\xF0\x9F\x98\x80");

    // Surrogate scalar maps to U+FFFD
    var repl: u8[..8] = [];
    assert(goose_core::try_push_utf8_codepoint(repl, 0xD800));
    assert(repl[..] == "\xEF\xBF\xBD");

    // Clamping inside 4-byte character backs up to codepoint start
    assert(goose_core::clamp_utf8_prefix_len("A\xF0\x9F\x98\x80", 3) == 1);
    assert(goose_core::clamp_utf8_prefix_len("A\xF0\x9F\x98\x80", 5) == 5);
}

fn ref_crc32_bitwise(poly: u32, data: const u8[:]) -> u32 {
    var c: u32 = 0xFFFFFFFF;
    for b in data {
        c ^= b;
        for _ in 8 {
            let mask: u32 = 0 - (c & 1);
            c = (c >> 1) ^ (poly & mask);
        }
    }
    return c ^ 0xFFFFFFFF;
}

fn test_crc32() {
    assert(goose_core::crc32_ieee("") == 0);
    assert(goose_core::crc32_ieee("123456789") == 0xCBF43926);
    let inc_ieee = goose_core::crc32_ieee_update(goose_core::crc32_ieee_update(0, "1234"), "56789");
    assert(inc_ieee == 0xCBF43926);

    assert(goose_core::crc32c("") == 0);
    assert(goose_core::crc32c("123456789") == 0xE3069283);
    let inc_c = goose_core::crc32c_update(goose_core::crc32c_update(0, "1234"), "56789");
    assert(inc_c == 0xE3069283);

    var zeros32: u8[32] = [0; 32];
    assert(goose_core::crc32c(zeros32[..]) == 0x8A9136AA);

    let masked = goose_core::crc32c_mask(0xE3069283);
    assert(masked != 0xE3069283);
    assert(goose_core::crc32c_unmask(masked) == 0xE3069283);

    // Slice-by-8 exhaustive length verification (0..127 bytes), unaligned slices, and streaming updates
    var pat: u8[136] = [0; 136];
    for i in 136 {
        pat[i] = ((i * 37 + 13) & 0xFF) as! u8;
    }
    for n in 128 {
        let s = pat[..n];
        assert(goose_core::crc32_ieee(s) == ref_crc32_bitwise(0xEDB88320, s));
        assert(goose_core::crc32c(s) == ref_crc32_bitwise(0x82F63B78, s));
    }
    // Unaligned offsets 1..7 over Slice-by-8 boundaries
    for off in 1..8 {
        let sub = pat[off..off + 73];
        assert(goose_core::crc32_ieee(sub) == ref_crc32_bitwise(0xEDB88320, sub));
        assert(goose_core::crc32c(sub) == ref_crc32_bitwise(0x82F63B78, sub));
    }
    // Streaming incremental chunks of varying sizes (1, 3, 5, 7, 8, 9, 13, remainder)
    var st_ieee: u32 = 0;
    var st_c:    u32 = 0;
    let steps: i64[7] = [1, 3, 5, 7, 8, 9, 13];
    var cur: i64 = 0;
    for step in steps {
        let next = cur + step;
        guard cur >= 0 && next >= cur && next <= 127 else { break; }
        st_ieee = goose_core::crc32_ieee_update(st_ieee, pat[cur..next]);
        st_c = goose_core::crc32c_update(st_c, pat[cur..next]);
        cur = next;
    }
    guard cur >= 0 && cur <= 127 else { assert(false); return; }
    st_ieee = goose_core::crc32_ieee_update(st_ieee, pat[cur..127]);
    st_c = goose_core::crc32c_update(st_c, pat[cur..127]);
    assert(st_ieee == goose_core::crc32_ieee(pat[..127]));
    assert(st_c == goose_core::crc32c(pat[..127]));
}

fn assert_b32_vec(plain: const u8[:], want_std: const u8[:], want_hex: const u8[:]) {
    var e1: u8[..32] = [];
    var d1: u8[..32] = [];
    assert(goose_core::base32_encode(plain, e1, true, true));
    assert(e1[..] == want_std);
    assert(goose_core::base32_decode(e1[..], d1, true));
    assert(d1[..] == plain);

    var e2: u8[..32] = [];
    var d2: u8[..32] = [];
    assert(goose_core::base32hex_encode(plain, e2, true, true));
    assert(e2[..] == want_hex);
    assert(goose_core::base32hex_decode(e2[..], d2, true));
    assert(d2[..] == plain);
}

fn test_base32() {
    // RFC 4648 Section 10 test vectors for Base32 and Base32hex
    assert_b32_vec("", "", "");
    assert_b32_vec("f", "MY======", "CO======");
    assert_b32_vec("fo", "MZXQ====", "CPNG====");
    assert_b32_vec("foo", "MZXW6===", "CPNMU===");
    assert_b32_vec("foob", "MZXW6YQ=", "CPNMUOG=");
    assert_b32_vec("fooba", "MZXW6YTB", "CPNMUOJ1");
    assert_b32_vec("foobar", "MZXW6YTBOI======", "CPNMUOJ1E8======");

    // Lowercase unpadded + prefix truncation
    var lo: u8[..32] = [];
    assert(goose_core::base32_encode("foobar", lo, false, false));
    assert(lo[..] == "mzxw6ytboi");
    var pfx: u8[..16] = [];
    assert(goose_core::base32_encode_prefix("foobar", 6, pfx, false));
    assert(pfx[..] == "mzxw6y");

    // Case-insensitive unpadded decode and strict rejections
    var dec: u8[..32] = [];
    assert(goose_core::base32_decode("MzXw6YtBoI", dec, false));
    assert(dec[..] == "foobar");
    assert(!goose_core::base32_decode("MY======", dec, false)); // Padding disallowed
    assert(!goose_core::base32_decode("A", dec, true)); // Invalid remainder length 1
    assert(!goose_core::base32_decode("MZ", dec, true)); // Non-zero trailing pad bits
    assert(!goose_core::base32_decode("MY=====", dec, true)); // Bad padded length
    assert(!goose_core::base32_decode("MZXW61==", dec, true)); // Invalid alphabet char '1'

    // Transactional rollback on bounded capacity overflow
    var tiny: u8[..4] = [];
    assert(goose_core::buf_append(tiny, "ok"));
    assert(!goose_core::base32_encode("foobar", tiny, false, false));
    assert(tiny[..] == "ok");

    // Exhaustive lengths 0..64 roundtrip on both fixed and growable buffers
    var b32_raw: u8[64] = [0; 64];
    for i in 64 {
        b32_raw[i] = ((i * 53 + 7) & 0xFF) as! u8;
    }
    var b32_enc: u8[>..] = [];
    var b32_dec: u8[>..] = [];
    for n in 65 {
        b32_enc.clear();
        b32_dec.clear();
        assert(goose_core::base32_encode(b32_raw[..n], b32_enc, false, true));
        assert(goose_core::base32_decode(b32_enc[..], b32_dec, true));
        assert(b32_dec[..] == b32_raw[..n]);

        b32_enc.clear();
        b32_dec.clear();
        assert(goose_core::base32hex_encode(b32_raw[..n], b32_enc, true, false));
        assert(goose_core::base32hex_decode(b32_enc[..], b32_dec, false));
        assert(b32_dec[..] == b32_raw[..n]);
    }
    // Invalid byte in second 8-char block rolls back output cleanly
    var rb_dec: u8[..16] = [];
    assert(goose_core::buf_append(rb_dec, "keep"));
    assert(!goose_core::base32_decode("MZXW6YTBMZXW61TB", rb_dec, false));
    assert(rb_dec[..] == "keep");

    // Chrome extension a..p ID roundtrip
    var digest16: u8[16] = [
        0x5a, 0x6a, 0x81, 0x09, 0x00, 0xFF, 0x12, 0x34,
        0x56, 0x78, 0x9A, 0xBC, 0xDE, 0xF0, 0x01, 0xFE,
    ];
    var cid: u8[..32] = [];
    assert(goose_core::encode_chrome_id_ap(digest16[..], cid));
    assert(cid.len == 32 && cid[..8] == "fkgkibaj");
    var back16: u8[16] = [0; 16];
    assert(goose_core::decode_chrome_id_ap(cid[..], back16));
    assert(goose_core::ct_eq_bytes(digest16[..], back16[..]));
    assert(!goose_core::decode_chrome_id_ap("zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz", back16));
}

fn test_simd_hex_and_base32_boundaries() {
    let lens: i64[16] = [0, 1, 15, 16, 17, 31, 32, 33, 63, 64, 65, 79, 80, 81, 128, 256];
    var raw: u8[256] = [0; 256];
    for i in 256 { raw[i] = ((i * 73 + 19) & 0xFF) as! u8; }

    var hex_lo: u8[>..] = [];
    var hex_up: u8[>..] = [];
    var dec:    u8[>..] = [];
    for n in lens {
        hex_lo.clear();
        hex_up.clear();
        dec.clear();
        assert(goose_core::encode_hex(raw[..n], hex_lo, false));
        assert(hex_lo.len == n * 2);
        assert(goose_core::encode_hex(raw[..n], hex_up, true));
        assert(hex_up.len == n * 2);
        assert(goose_core::eq_ascii_fold(hex_lo[..], hex_up[..]));
        assert(goose_core::decode_hex(hex_lo[..], dec));
        assert(dec[..] == raw[..n]);
        dec.clear();
        assert(goose_core::decode_hex(hex_up[..], dec));
        assert(dec[..] == raw[..n]);
    }

    // Single invalid hex char at every lane offset across 2 SIMD blocks (0..63) + rollback check
    var bad_hex: u8[>..] = [];
    assert(goose_core::encode_hex(raw[..32], bad_hex, false));
    var bad_out: u8[>..] = [];
    assert(goose_core::buf_append(bad_out, "keep"));
    for pos in 64 {
        let orig = bad_hex[pos];
        bad_hex[pos] = 'g';
        assert(!goose_core::decode_hex(bad_hex[..], bad_out));
        assert(bad_out[..] == "keep");
        bad_hex[pos] = '@';
        assert(!goose_core::decode_hex(bad_hex[..], bad_out));
        assert(bad_out[..] == "keep");
        bad_hex[pos] = orig;
    }

    // Base32 & Base32hex SIMD boundaries (79, 80, 81, 159, 160, 161, 256)
    let b32_lens: i64[7] = [79, 80, 81, 159, 160, 161, 256];
    var e: u8[>..] = [];
    var d: u8[>..] = [];
    for n in b32_lens {
        e.clear();
        d.clear();
        assert(goose_core::base32_encode(raw[..n], e, false, true));
        assert(goose_core::base32_decode(e[..], d, true));
        assert(d[..] == raw[..n]);

        e.clear();
        d.clear();
        assert(goose_core::base32_encode(raw[..n], e, true, false));
        assert(goose_core::base32_decode(e[..], d, false));
        assert(d[..] == raw[..n]);

        e.clear();
        d.clear();
        assert(goose_core::base32hex_encode(raw[..n], e, false, true));
        assert(goose_core::base32hex_decode(e[..], d, true));
        assert(d[..] == raw[..n]);

        e.clear();
        d.clear();
        assert(goose_core::base32hex_encode(raw[..n], e, true, false));
        assert(goose_core::base32hex_decode(e[..], d, false));
        assert(d[..] == raw[..n]);
    }
}

fn main() {
    test_codec_and_buffers();
    test_utf8();
    test_crc32();
    test_base32();
    test_simd_hex_and_base32_boundaries();
    // CHECK: codec_base32_crc_ok=true
    print("codec_base32_crc_ok=true\n");
}
