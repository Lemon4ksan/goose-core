// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// RUN: goose build -O2 -o %t.exe %s
// RUN: %t.exe | %FileCheck %s

import std;
import json;
import goose_core from "..";

fn test_json_esc() {
    assert(goose_core::is_json_plain_string("hello world"));
    assert(!goose_core::is_json_plain_string("hi\"there"));
    assert(!goose_core::is_json_plain_string("line1\nline2"));
    assert(!goose_core::is_json_plain_string("ctl\x01"));

    var out: u8[..128] = [];
    goose_core::format_json_key(out, "msg");
    goose_core::format_json_string(out, "hi \"a\\b\"\n\t\x01");
    assert(out[..] == "\"msg\":\"hi \\\"a\\\\b\\\"\\n\\t\\u0001\"");

    var small: u8[..6] = [];
    assert(goose_core::buf_append(small, "ok"));
    assert(!goose_core::try_format_json_string(small, "too-long"));
    assert(!goose_core::try_format_json_key(small, "key"));
    assert(small[..] == "ok");
    var kbuf: u8[..16] = [];
    assert(goose_core::try_format_json_key(kbuf, "k"));
    assert(kbuf[..] == "\"k\":");

    let cp_bmp, adv_bmp, ok_bmp = goose_core::decode_json_unicode_escape("0041", 0, 4);
    assert(ok_bmp && cp_bmp == 0x41 && adv_bmp == 4);
    let cp_adv, tail_adv, ok_adv = goose_core::advance_json_unicode("0042rest");
    assert(ok_adv && cp_adv == 0x42 && tail_adv == "rest");

    // SWAR lane boundary checks (special char at every offset 0..15 + UTF-8 >= 0x80 passthrough)
    assert(goose_core::is_json_plain_string("0123456789abcdef0123456789abcdef\xC3\xA9ok"));
    assert(!goose_core::is_json_plain_string("0123456789abcdef\"tail"));
    assert(!goose_core::is_json_plain_string("0123456789abcdef\\tail"));
    assert(!goose_core::is_json_plain_string("0123456789abcdef\x1Ftail"));

    var swar_out: u8[..128] = [];
    let utf8_mix = "0123456789abcdef\xC3\xA9\"0123456789abcdef\\\n\xF0\x9F\x98\x80end";
    assert(goose_core::try_escape_json_string(utf8_mix, swar_out));
    assert(swar_out[..] == "0123456789abcdef\xC3\xA9\\\"0123456789abcdef\\\\\\n\xF0\x9F\x98\x80end");
    var swar_dec: u8[..128] = [];
    assert(goose_core::decode_json_string_into(swar_out[..], 0, swar_out.len, swar_dec));
    assert(swar_dec[..] == utf8_mix);

    // UTF-16 surrogate pair for U+1F600 (D83D DE00)
    let cp_sp, adv_sp, ok_sp = goose_core::decode_json_unicode_escape("D83D\\uDE00", 0, 10);
    assert(ok_sp && cp_sp == 0x1F600 && adv_sp == 10);

    // Lone surrogates rejected
    let _, _, bad_hi = goose_core::decode_json_unicode_escape("D83D", 0, 4);
    let _, _, bad_lo = goose_core::decode_json_unicode_escape("DE00", 0, 4);
    assert(!bad_hi && !bad_lo);

    var dec: u8[..64] = [];
    assert(goose_core::decode_json_string_into("a\\nb\\uD83D\\uDE00\\\"", 0, 18, dec));
    assert(dec[..] == "a\nb\xF0\x9F\x98\x80\"");
    assert(goose_core::validate_json_string_body("a\\nb\\uD83D\\uDE00\\\"", 0, 18));
    assert(!goose_core::validate_json_string_body("bad\\uD800", 0, 9));

    // Bounded reader bridge
    var r = json::reader("  \"HS256\"  \"a\\nb\"  \"too-long-string\"");
    var tok1: u8[..16] = [];
    assert(goose_core::read_json_string_into(r, tok1));
    assert(tok1[..] == "HS256" && r.error.len == 0);

    var tok2: u8[..16] = [];
    assert(goose_core::read_json_string_into(r, tok2));
    assert(tok2[..] == "a\nb" && r.error.len == 0);

    var tok3: u8[..4] = [];
    assert(!goose_core::read_json_string_into(r, tok3));
    assert(r.error.len == 0); // Overflow returns false without failing reader

    var r_grow = json::reader("\"hello\\u0021\"");
    var gbuf: u8[>..] = [];
    assert(goose_core::read_json_string_growable(r_grow, gbuf));
    assert(gbuf[..] == "hello!");
}

fn test_proto() {
    assert(goose_core::pb_varint_len(0) == 1);
    assert(goose_core::pb_varint_len(127) == 1);
    assert(goose_core::pb_varint_len(128) == 2);
    assert(goose_core::pb_varint_len(300) == 2);
    assert(goose_core::pb_varint_len(goose_core::U64_MAX) == 10);

    assert(goose_core::pb_zigzag_encode_i64(0) == 0);
    assert(goose_core::pb_zigzag_encode_i64(-1) == 1);
    assert(goose_core::pb_zigzag_encode_i64(1) == 2);
    assert(goose_core::pb_zigzag_encode_i64(-2) == 3);
    assert(goose_core::pb_zigzag_decode_i64(goose_core::pb_zigzag_encode_i64(goose_core::I64_MIN)) == goose_core::I64_MIN);
    assert(goose_core::pb_zigzag_decode_i64(goose_core::pb_zigzag_encode_i64(goose_core::I64_MAX)) == goose_core::I64_MAX);
    assert(goose_core::pb_zigzag_decode_i32(goose_core::pb_zigzag_encode_i32(goose_core::I32_MIN)) == goose_core::I32_MIN);
    assert(goose_core::pb_zigzag_decode_i32(goose_core::pb_zigzag_encode_i32(goose_core::I32_MAX)) == goose_core::I32_MAX);

    var vbuf: u8[..32] = [];
    assert(goose_core::pb_write_varint(300, vbuf));
    assert(vbuf.len == 2 && vbuf[0] == 0xAC && vbuf[1] == 0x02);
    assert(goose_core::pb_write_varint(goose_core::U64_MAX, vbuf));
    var idx: i64 = 0;
    let v1, ok1 = goose_core::pb_read_varint(vbuf[..], idx);
    assert(ok1 && v1 == 300 && idx == 2);
    let v2, ok2 = goose_core::pb_read_varint(vbuf[..], idx);
    assert(ok2 && v2 == goose_core::U64_MAX && idx == 12);

    // Reject overflowing 10-byte varint (10th byte == 2)
    let bad_varint: u8[10] = [0x80, 0x80, 0x80, 0x80, 0x80, 0x80, 0x80, 0x80, 0x80, 0x02];
    var bad_idx: i64 = 0;
    let _, bad_ok = goose_core::pb_read_varint(bad_varint[..], bad_idx);
    assert(!bad_ok && bad_idx == 0);

    // Slice writer pb_write_varint_at
    var slice_dst: u8[16] = [0; 16];
    var wpos:      i64    = 0;
    assert(goose_core::pb_write_varint_at(150, slice_dst[..], wpos));
    assert(wpos == 2 && slice_dst[0] == 0x96 && slice_dst[1] == 0x01);

    // Build TLV message: field 1 = varint 150, field 2 = bytes "Alice", field 3 = fixed32, field 1 = varint 999
    var msg: u8[..64] = [];
    assert(goose_core::pb_write_varint_field(1, 150, msg));
    assert(goose_core::pb_write_bytes_field(2, "Alice", msg));
    let f3_tag, ok_f3 = goose_core::pb_encode_tag(3, goose_core::PB_WIRE_I32);
    assert(ok_f3 && goose_core::pb_write_varint(f3_tag, msg));
    goose_core::write_le_u32(msg, 0x11223344);
    assert(goose_core::pb_write_varint_field(1, 999, msg));

    let fv, ok_fv = goose_core::pb_read_varint_field(msg[..], 1);
    assert(ok_fv && fv == 999);
    let fb, ok_fb = goose_core::pb_read_bytes_field(msg[..], 2);
    assert(ok_fb && fb == "Alice");
    let _, ok_missing = goose_core::pb_read_varint_field(msg[..], 9);
    assert(!ok_missing);

    // Fixed32 and Fixed64 readers
    var fbuf_wire: u8[..16] = [];
    goose_core::write_le_u32(fbuf_wire, 0x11223344);
    goose_core::write_le_u64(fbuf_wire, 0x0102030405060708);
    var fpos: i64 = 0;
    let fx32, ok_fx32 = goose_core::pb_read_fixed32(fbuf_wire[..], fpos);
    let fx64, ok_fx64 = goose_core::pb_read_fixed64(fbuf_wire[..], fpos);
    assert(ok_fx32 && fx32 == 0x11223344 && ok_fx64 && fx64 == 0x0102030405060708 && fpos == 12);

    // Field 0 and overflow rollback checks
    assert(!goose_core::pb_write_varint_field(0, 1, msg));
    var tiny: u8[..4] = [];
    assert(goose_core::buf_append(tiny, "x"));
    assert(!goose_core::pb_write_bytes_field(1, "abcdef", tiny));
    assert(tiny[..] == "x");
}

fn test_semver() {
    let v1, e1 = goose_core::parse_semver("1.4.2");
    assert(e1 == goose_core::SemverError.Ok);
    assert(v1.major == 1 && v1.minor == 4 && v1.patch == 2 && !v1.has_build);

    let _, bad1 = goose_core::parse_semver("v1.0.0");
    let _, bad2 = goose_core::parse_semver("1.0");
    let _, bad3 = goose_core::parse_semver("1.0.0.0");
    let _, bad4 = goose_core::parse_semver("01.2.3");
    let _, bad5 = goose_core::parse_semver("1.2.3-beta");
    assert(bad1 == goose_core::SemverError.InvalidVersion);
    assert(bad2 == goose_core::SemverError.InvalidVersion);
    assert(bad3 == goose_core::SemverError.InvalidVersion);
    assert(bad4 == goose_core::SemverError.InvalidVersion);
    assert(bad5 == goose_core::SemverError.InvalidVersion);

    // Optional 4th WebExtension build component
    let v4, e4 = goose_core::parse_semver4("1.4.2.9");
    assert(e4 == goose_core::SemverError.Ok);
    assert(v4.major == 1 && v4.minor == 4 && v4.patch == 2 && v4.build == 9 && v4.has_build);
    assert(goose_core::semver_cmp(v1, v4) < 0);

    let wx1, ewx1 = goose_core::parse_webext_version("2");
    let wx2, ewx2 = goose_core::parse_webext_version("2.5");
    let wx4, ewx4 = goose_core::parse_webext_version("2.5.0.12");
    assert(ewx1 == goose_core::SemverError.Ok && wx1.major == 2 && wx1.minor == 0);
    assert(ewx2 == goose_core::SemverError.Ok && wx2.major == 2 && wx2.minor == 5);
    assert(ewx4 == goose_core::SemverError.Ok && wx4.build == 12 && wx4.has_build);
    let _, ewx_bad = goose_core::parse_webext_version("1.2.3.4.5");
    assert(ewx_bad == goose_core::SemverError.InvalidVersion);

    var fbuf: u8[..32] = [];
    assert(goose_core::format_semver(v1, fbuf));
    assert(fbuf[..] == "1.4.2");
    fbuf.clear();
    assert(goose_core::format_semver(v4, fbuf));
    assert(fbuf[..] == "1.4.2.9");

    // SlotRegistry and VersionRange resolution
    var reg = goose_core::SlotRegistry { .. };
    assert(goose_core::register_slot(reg, goose_core::Semver { major: 1, minor: 0, patch: 0 }, "/opt/rt/1.0.0") == goose_core::SemverError.Ok);
    assert(goose_core::register_slot(reg, v1, "/opt/rt/1.4.2") == goose_core::SemverError.Ok);
    assert(goose_core::register_slot(reg, v4, "/opt/rt/1.4.2.9") == goose_core::SemverError.Ok);
    assert(goose_core::register_slot(reg, goose_core::Semver { major: 2, minor: 0, patch: 0 }, "/opt/rt/2.0.0") == goose_core::SemverError.Ok);
    assert(goose_core::register_slot(reg, v1, "") == goose_core::SemverError.InvalidPath);

    let r1, er1 = goose_core::parse_version_range("1.x");
    assert(er1 == goose_core::SemverError.Ok);
    let p1, ep1 = goose_core::resolve_slot_path(reg, r1);
    assert(ep1 == goose_core::SemverError.Ok && p1 == "/opt/rt/1.4.2.9");

    let r2, er2 = goose_core::parse_version_range("^1.4.2.5");
    assert(er2 == goose_core::SemverError.Ok);
    let idx2, ep2 = goose_core::resolve_slot(reg, r2);
    assert(ep2 == goose_core::SemverError.Ok && idx2 == 2);

    let r3, er3 = goose_core::parse_version_range("^1.5.0");
    assert(er3 == goose_core::SemverError.Ok);
    let _, ep3 = goose_core::resolve_slot(reg, r3);
    assert(ep3 == goose_core::SemverError.NoCompatibleSlot);

    let r4, er4 = goose_core::parse_version_range("2.0.0");
    assert(er4 == goose_core::SemverError.Ok);
    let p4, ep4 = goose_core::resolve_slot_path(reg, r4);
    assert(ep4 == goose_core::SemverError.Ok && p4 == "/opt/rt/2.0.0");

    goose_core::slot_registry_clear(reg);
    let _, ep_empty = goose_core::resolve_slot(reg, r1);
    assert(ep_empty == goose_core::SemverError.NoCompatibleSlot);
}

fn main() {
    test_json_esc();
    test_proto();
    test_semver();
    // CHECK: json_proto_semver_ok=true
    print("json_proto_semver_ok=true\n");
}
