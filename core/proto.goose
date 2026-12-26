// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// Zero-copy Protobuf Base-128 varint, ZigZag, tag, field-skip, and TLV wire primitives.
namespace goose_core;

import std;
import core.ct;
import core.bits;
import core.math;
import core.codec;

const PB_WIRE_VARINT:   u32 = 0;
const PB_WIRE_I64:      u32 = 1;
const PB_WIRE_LEN:      u32 = 2;
const PB_WIRE_I32:      u32 = 5;
const PB_MAX_FIELD_NUM: u32 = 0x1FFFFFFF;

// Returns the encoded Base-128 varint byte length (1..10) for val.
checkfree inline fn pb_varint_len(val: u64) -> u64 {
    return ((70 - clz(val | 1)) / 7) as u64;
}

// ZigZag encodes a signed 64-bit integer into an unsigned varint value.
checkfree inline fn pb_zigzag_encode_i64(v: i64) -> u64 {
    return ((v << 1) ^ (v >> 63)) as! u64;
}

// ZigZag decodes an unsigned varint value back into a signed 64-bit integer.
checkfree inline fn pb_zigzag_decode_i64(u: u64) -> i64 {
    return ((u >> 1) ^ (0 - (u & 1))) as! i64;
}

// ZigZag encodes a signed 32-bit integer into an unsigned 32-bit value.
checkfree inline fn pb_zigzag_encode_i32(v: i32) -> u32 {
    return ((v << 1) ^ (v >> 31)) as! u32;
}

// ZigZag decodes an unsigned 32-bit value back into a signed 32-bit integer.
checkfree inline fn pb_zigzag_decode_i32(u: u32) -> i32 {
    return ((u >> 1) ^ (0 - (u & 1))) as! i32;
}

// Encodes a Protobuf (field_num, wire_type) pair into a tag varint value.
checkfree fn pb_encode_tag(field_num: u32, wire_type: u32) -> u64, bool {
    guard field_num >= 1 && field_num <= PB_MAX_FIELD_NUM && wire_type <= 7 else {
        return 0, false;
    }
    return ((field_num as u64) << 3) | wire_type, true;
}

checkfree inline fn pb_merge_varint_septet(acc: u64, b: u8, shift: u64) -> u64 {
    return acc | (((b & 0x7F) as u64) << (shift & 63));
}

// Reads a Base-128 varint from wire starting at idx.
// Advances idx only when a complete, non-overflowing 64-bit varint is decoded.
checkfree fn pb_read_varint(wire: const u8[:], idx: i64&) -> u64, bool {
    let pos = idx;
    guard pos >= 0 && pos < wire.len else { return 0, false; }
    let tail = wire[pos..];
    var result = 0 as u64;
    for step in 10 {
        guard step < tail.len else { return 0, false; }
        let b = tail[step];
        if step == 9 && b > 1 { return 0, false; }
        result = pb_merge_varint_septet(result, b, (step * 7) as u64);
        if (b & 0x80) == 0 {
            idx = pos + step + 1;
            return result, true;
        }
    }
    return 0, false;
}

// Appends a Base-128 varint representation of val into out.
fn pb_write_varint<B>(val: u64, out: B&) -> bool {
    var tmp: u8[..16] = [];
    var v = val;
    while v >= 0x80 {
        tmp.push(((v & 0x7F) as! u8) | 0x80);
        v = v >> 7;
    }
    tmp.push((v & 0x7F) as! u8);
    return buf_append(out, tmp[..]);
}

// Writes a Base-128 varint directly into dst starting at pos, advancing pos on success.
checkfree fn pb_write_varint_at(val: u64, dst: u8[:], pos: i64&) -> bool {
    let need = pb_varint_len(val) as i64;
    let start = pos;
    let dst_len = dst.len;
    guard start >= 0 && start <= dst_len && need <= dst_len - start else { return false; }
    var p = start;
    var v = val;
    while v >= 0x80 && p < dst_len {
        dst[p] = ((v & 0x7F) as! u8) | 0x80;
        p += 1;
        v = v >> 7;
    }
    guard p < dst_len else { return false; }
    dst[p] = (v & 0x7F) as! u8;
    pos = p + 1;
    return true;
}

// Reads a Protobuf field tag at idx, returning (field_num, wire_type, ok).
// Rejects field 0 and field numbers above PB_MAX_FIELD_NUM (2^29 - 1).
checkfree fn pb_read_tag(wire: const u8[:], idx: i64&) -> u32, u32, bool {
    var cur = idx;
    let tag, ok_tag = pb_read_varint(wire, cur);
    let raw_fnum = tag >> 3;
    guard ok_tag && raw_fnum >= 1 && raw_fnum <= PB_MAX_FIELD_NUM else { return 0, 0, false; }
    idx = cur;
    return raw_fnum as! u32, (tag & 0x07) as! u32, true;
}

// Reads a length-delimited Protobuf payload (varint length + bytes) from wire at idx.
checkfree fn pb_read_len_bytes(wire: const u8[:], idx: i64&) -> const u8[:], bool {
    var cur = idx;
    let len_u64, ok_len = pb_read_varint(wire, cur);
    guard ok_len && len_u64 <= (I64_MAX as u64) else { return "", false; }
    let start_pos = cur;
    let len_i64 = len_u64 as i64;
    guard start_pos >= 0 && start_pos <= wire.len && len_i64 >= 0 && len_i64 <= wire.len - start_pos else {
        return "", false;
    }
    let end_pos = start_pos + len_i64;
    guard start_pos >= 0 && start_pos <= end_pos && end_pos <= wire.len else { return "", false; }
    idx = end_pos;
    return wire[start_pos..end_pos], true;
}

// Reads a 32-bit little-endian fixed wire value (PB_WIRE_I32) at idx.
checkfree fn pb_read_fixed32(wire: const u8[:], idx: i64&) -> u32, bool {
    let pos = idx;
    guard pos >= 0 && pos <= wire.len - 4 else { return 0, false; }
    let val = read_le_u32(wire, pos);
    idx = pos + 4;
    return val, true;
}

// Reads a 64-bit little-endian fixed wire value (PB_WIRE_I64) at idx.
checkfree fn pb_read_fixed64(wire: const u8[:], idx: i64&) -> u64, bool {
    let pos = idx;
    guard pos >= 0 && pos <= wire.len - 8 else { return 0, false; }
    let val = read_le_u64(wire, pos);
    idx = pos + 8;
    return val, true;
}

// Advances idx past one Protobuf field value of wire_type.
// Leaves idx unchanged if the field is truncated or wire_type is unsupported.
checkfree fn pb_skip_field(wire: const u8[:], idx: i64&, wire_type: u32) -> bool {
    let rem = sub_sat_i64(wire.len, idx);
    guard idx >= 0 && rem > 0 else { return false; }
    if wire_type == PB_WIRE_VARINT {
        var cur = idx;
        let _, ok = pb_read_varint(wire, cur);
        if ok { idx = cur; }
        return ok;
    }
    if wire_type == PB_WIRE_I64 {
        guard rem >= 8 else { return false; }
        idx = add_sat_i64(idx, 8);
        return true;
    }
    if wire_type == PB_WIRE_LEN {
        var cur = idx;
        let _, ok = pb_read_len_bytes(wire, cur);
        if ok { idx = cur; }
        return ok;
    }
    if wire_type == PB_WIRE_I32 {
        guard rem >= 4 else { return false; }
        idx = add_sat_i64(idx, 4);
        return true;
    }
    return false;
}

// Scans Protobuf TLV records in wire and returns the last varint value for field_num.
checkfree fn pb_read_varint_field(wire: const u8[:], field_num: u32) -> u64, bool {
    guard field_num >= 1 && field_num <= PB_MAX_FIELD_NUM else { return 0, false; }
    let wire_len = wire.len;
    var idx:   i64  = 0;
    var found: bool = false;
    var best = 0 as u64;
    while idx < wire_len {
        let fnum, wtype, ok_tag = pb_read_tag(wire, idx);
        guard ok_tag else { return 0, false; }
        if fnum == field_num {
            guard wtype == PB_WIRE_VARINT else { return 0, false; }
            let val, ok_val = pb_read_varint(wire, idx);
            guard ok_val else { return 0, false; }
            best = val;
            found = true;
        } else {
            guard pb_skip_field(wire, idx, wtype) else { return 0, false; }
        }
    }
    return best, found;
}

// Encodes a Protobuf varint field (wire_type = 0) into out atomically.
fn pb_write_varint_field<B>(field_num: u32, val: u64, out: B&) -> bool {
    let tag, ok_tag = pb_encode_tag(field_num, PB_WIRE_VARINT);
    guard ok_tag else { return false; }
    let saved_len = out.len;
    var committed = false;
    defer if !committed { out.resize(saved_len); };
    guard pb_write_varint(tag, out) && pb_write_varint(val, out) else { return false; }
    committed = true;
    return true;
}

// Scans Protobuf TLV records in wire and returns a zero-copy byte slice for field_num.
checkfree fn pb_read_bytes_field(wire: const u8[:], field_num: u32) -> const u8[:], bool {
    guard field_num >= 1 && field_num <= PB_MAX_FIELD_NUM else { return "", false; }
    let wire_len = wire.len;
    var idx:   i64  = 0;
    var found: bool = false;
    var best = wire[..0];
    while idx < wire_len {
        let fnum, wtype, ok_tag = pb_read_tag(wire, idx);
        guard ok_tag else { return "", false; }
        if fnum == field_num {
            guard wtype == PB_WIRE_LEN else { return "", false; }
            let slice, ok_len = pb_read_len_bytes(wire, idx);
            guard ok_len else { return "", false; }
            best = slice;
            found = true;
        } else {
            guard pb_skip_field(wire, idx, wtype) else { return "", false; }
        }
    }
    return best, found;
}

// Encodes a length-delimited Protobuf bytes/string field (wire_type = 2) into out atomically.
fn pb_write_bytes_field<B>(field_num: u32, payload: const u8[:], out: B&) -> bool {
    let tag, ok_tag = pb_encode_tag(field_num, PB_WIRE_LEN);
    guard ok_tag else { return false; }
    let saved_len = out.len;
    var committed = false;
    defer if !committed { out.resize(saved_len); };
    guard pb_write_varint(tag, out)
        && pb_write_varint(payload.len as u64, out)
        && buf_append(out, payload) else {
        return false;
    }
    committed = true;
    return true;
}
