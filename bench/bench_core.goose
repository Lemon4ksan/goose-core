// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// Compiled -O2 microbenchmark harness for goose-core hot paths.
// Reports median ns/op and MB/s across 9 rounds per benchmark.
import std;
import os;
import goose_core from "..";

const ROUNDS: i64 = 9;

fn sort_i64(a: i64[:]) {
    let n = a.len;
    for i in 1..n {
        let key = a[i];
        var j = i;
        while j > 0 && a[j - 1] > key {
            a[j] = a[j - 1];
            j -= 1;
        }
        a[j] = key;
    }
}

fn format_x100(scaled: u64, out: u8[..32]&) {
    out.clear();
    let whole = scaled / 100;
    let frac = scaled % 100;
    goose_core::format_u64_dec(whole, out);
    out.push('.');
    if frac < 10 { out.push('0'); }
    goose_core::format_u64_dec(frac, out);
}

fn emit_bench(name: const u8[:], iters: i64, bytes_per_op: i64, samples: i64[:], sink: u64) {
    assert(sink != 0);
    sort_i64(samples);
    let med_total_ns = samples[samples.len / 2];
    let ns_per_op_x100 = ((med_total_ns as u64) * 100) / (iters as u64);
    let total_bytes = (iters as u64) * (bytes_per_op as u64);
    // MB/s * 100 = (total_bytes * 1000 * 100) / med_total_ns (decimal MB/s = 10^6 B/s -> B/us * 100)
    // Exact: bytes / ns = GB/s = 1000 MB/s, so MB/s * 100 = bytes * 100000 / ns.
    let mbps_x100 = if med_total_ns > 0 { (total_bytes * 100000) / (med_total_ns as u64) } else { 0 };

    var ns_str: u8[..32] = [];
    var mb_str: u8[..32] = [];
    format_x100(ns_per_op_x100, ns_str);
    format_x100(mbps_x100, mb_str);
    print("BENCH|", name, "|ns_op=", ns_str[..], "|MB_s=", mb_str[..], "|sink=", sink);
}

fn fill_pseudo_bytes(dst: u8[:]) {
    var rng = goose_core::new_wyrand(0x9E3779B97F4A7C15);
    for i in dst.len {
        dst[i] = (goose_core::next_u64(rng) & 0xFF) as! u8;
    }
}

fn fill_ascii_clean(dst: u8[:]) {
    let alpha = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 _-.,:/";
    for i in dst.len {
        dst[i] = alpha[i % alpha.len];
    }
}

fn fill_json_mixed(dst: u8[:]) {
    fill_ascii_clean(dst);
    let n = dst.len;
    var i: i64 = 47;
    while i < n {
        let k = (i / 47) % 4;
        if k == 0 { dst[i] = '"'; }
        else if k == 1 { dst[i] = '\\'; }
        else if k == 2 { dst[i] = '\n'; }
        else { dst[i] = '\t'; }
        i += 47;
    }
}

fn bench_crc32() {
    var buf64:  u8[64]   = [0; 64];
    var buf4k:  u8[4096] = [0; 4096];
    var buf64k: u8[>..]  = [];
    buf64k.resize(65536, 0);
    fill_pseudo_bytes(buf64[..]);
    fill_pseudo_bytes(buf4k[..]);
    fill_pseudo_bytes(buf64k[..]);

    var samples: i64[ROUNDS] = [0; ROUNDS];
    var sink:    u64         = 1;

    // crc32_ieee 64B
    let it64: i64 = 200000;
    for r in ROUNDS {
        let t0 = clock_ns();
        for _ in it64 { sink += goose_core::crc32_ieee(buf64[..]); }
        samples[r] = clock_ns() - t0;
    }
    emit_bench("crc32_ieee_64B", it64, 64, samples[..], sink);

    // crc32_ieee 4KB
    let it4k: i64 = 10000;
    for r in ROUNDS {
        let t0 = clock_ns();
        for _ in it4k { sink += goose_core::crc32_ieee(buf4k[..]); }
        samples[r] = clock_ns() - t0;
    }
    emit_bench("crc32_ieee_4KB", it4k, 4096, samples[..], sink);

    // crc32_ieee 64KB
    let it64k: i64 = 1000;
    for r in ROUNDS {
        let t0 = clock_ns();
        for _ in it64k { sink += goose_core::crc32_ieee(buf64k[..]); }
        samples[r] = clock_ns() - t0;
    }
    emit_bench("crc32_ieee_64KB", it64k, 65536, samples[..], sink);

    // crc32c 64B
    for r in ROUNDS {
        let t0 = clock_ns();
        for _ in it64 { sink += goose_core::crc32c(buf64[..]); }
        samples[r] = clock_ns() - t0;
    }
    emit_bench("crc32c_64B", it64, 64, samples[..], sink);

    // crc32c 4KB
    for r in ROUNDS {
        let t0 = clock_ns();
        for _ in it4k { sink += goose_core::crc32c(buf4k[..]); }
        samples[r] = clock_ns() - t0;
    }
    emit_bench("crc32c_4KB", it4k, 4096, samples[..], sink);

    // crc32c 64KB
    for r in ROUNDS {
        let t0 = clock_ns();
        for _ in it64k { sink += goose_core::crc32c(buf64k[..]); }
        samples[r] = clock_ns() - t0;
    }
    emit_bench("crc32c_64KB", it64k, 65536, samples[..], sink);
}

fn bench_json_esc() {
    var clean4k: u8[4096] = [0; 4096];
    var mixed4k: u8[4096] = [0; 4096];
    fill_ascii_clean(clean4k[..]);
    fill_json_mixed(mixed4k[..]);

    var out:     u8[..8192]  = [];
    var samples: i64[ROUNDS] = [0; ROUNDS];
    var sink:    u64         = 1;

    let it_plain: i64 = 20000;
    for r in ROUNDS {
        let t0 = clock_ns();
        for _ in it_plain {
            if goose_core::is_json_plain_string(clean4k[..]) { sink += 1; }
        }
        samples[r] = clock_ns() - t0;
    }
    emit_bench("json_is_plain_4KB", it_plain, 4096, samples[..], sink);

    let it_esc: i64 = 5000;
    for r in ROUNDS {
        let t0 = clock_ns();
        for _ in it_esc {
            out.clear();
            assert(goose_core::try_escape_json_string(clean4k[..], out));
            sink += out.len as u64;
        }
        samples[r] = clock_ns() - t0;
    }
    emit_bench("json_try_escape_clean_4KB", it_esc, 4096, samples[..], sink);

    for r in ROUNDS {
        let t0 = clock_ns();
        for _ in it_esc {
            out.clear();
            assert(goose_core::try_escape_json_string(mixed4k[..], out));
            sink += out.len as u64;
        }
        samples[r] = clock_ns() - t0;
    }
    emit_bench("json_try_escape_mixed_4KB", it_esc, 4096, samples[..], sink);

    // Pre-escape mixed4k for decode benchmark
    var escaped: u8[..8192] = [];
    assert(goose_core::try_escape_json_string(mixed4k[..], escaped));
    for r in ROUNDS {
        let t0 = clock_ns();
        for _ in it_esc {
            assert(goose_core::decode_json_string_into(escaped[..], 0, escaped.len, out));
            sink += out.len as u64;
        }
        samples[r] = clock_ns() - t0;
    }
    emit_bench("json_decode_mixed_4KB", it_esc, escaped.len, samples[..], sink);
}

fn bench_base32() {
    var raw4k: u8[4096] = [0; 4096];
    fill_pseudo_bytes(raw4k[..]);
    var enc:     u8[..8192]  = [];
    var dec:     u8[..4096]  = [];
    var samples: i64[ROUNDS] = [0; ROUNDS];
    var sink:    u64         = 1;

    let it: i64 = 4000;
    for r in ROUNDS {
        let t0 = clock_ns();
        for _ in it {
            enc.clear();
            assert(goose_core::base32_encode(raw4k[..], enc, false, false));
            sink += enc.len as u64;
        }
        samples[r] = clock_ns() - t0;
    }
    emit_bench("base32_encode_4KB", it, 4096, samples[..], sink);

    for r in ROUNDS {
        let t0 = clock_ns();
        for _ in it {
            dec.clear();
            assert(goose_core::base32_decode(enc[..], dec, false));
            sink += dec.len as u64;
        }
        samples[r] = clock_ns() - t0;
    }
    emit_bench("base32_decode_4KB", it, enc.len, samples[..], sink);

    for r in ROUNDS {
        let t0 = clock_ns();
        for _ in it {
            enc.clear();
            assert(goose_core::base32hex_encode(raw4k[..], enc, false, false));
            sink += enc.len as u64;
        }
        samples[r] = clock_ns() - t0;
    }
    emit_bench("base32hex_encode_4KB", it, 4096, samples[..], sink);

    for r in ROUNDS {
        let t0 = clock_ns();
        for _ in it {
            dec.clear();
            assert(goose_core::base32hex_decode(enc[..], dec, false));
            sink += dec.len as u64;
        }
        samples[r] = clock_ns() - t0;
    }
    emit_bench("base32hex_decode_4KB", it, enc.len, samples[..], sink);
}

fn bench_swar_bytes() {
    var hay: u8[4096] = [0; 4096];
    fill_ascii_clean(hay[..]);
    hay[4050] = '\r';
    hay[4051] = '\n';
    hay[4052] = '\r';
    hay[4053] = '\n';
    let needle = "TargetNeedle16B!";
    for k in needle.len {
        if 4000 + k < 4096 { hay[4000 + k] = needle[k]; }
    }

    var samples: i64[ROUNDS] = [0; ROUNDS];
    var sink:    u64         = 1;

    let it: i64 = 20000;
    for r in ROUNDS {
        let t0 = clock_ns();
        for _ in it { sink += (goose_core::index_of_byte(hay[..], '\r') + 1) as u64; }
        samples[r] = clock_ns() - t0;
    }
    emit_bench("index_of_byte_4KB", it, 4096, samples[..], sink);

    for r in ROUNDS {
        let t0 = clock_ns();
        for _ in it { sink += (goose_core::find(hay[..], needle) + 1) as u64; }
        samples[r] = clock_ns() - t0;
    }
    emit_bench("find_pair_swar_4KB", it, 4096, samples[..], sink);

    for r in ROUNDS {
        let t0 = clock_ns();
        for _ in it { sink += (goose_core::fast_find_crlfcrlf(hay[..]) + 1) as u64; }
        samples[r] = clock_ns() - t0;
    }
    emit_bench("fast_find_crlfcrlf_4KB", it, 4096, samples[..], sink);

    for r in ROUNDS {
        let t0 = clock_ns();
        for _ in it { sink += (goose_core::find_byteset(hay[..], "\r\n\t\x00") + 1) as u64; }
        samples[r] = clock_ns() - t0;
    }
    emit_bench("byteset_find_small4_4KB", it, 4096, samples[..], sink);

    var padded: u8[256] = [' '; 256];
    for k in 128 { padded[64 + k] = 'x'; }
    let it_trim: i64 = 100000;
    for r in ROUNDS {
        let t0 = clock_ns();
        for _ in it_trim { sink += goose_core::trim_bytes(padded[..], " \t\r\n").len as u64; }
        samples[r] = clock_ns() - t0;
    }
    emit_bench("trim_bytes_small4_256B", it_trim, 256, samples[..], sink);

    var upper4k: u8[4096] = [0; 4096];
    upper4k[..].copy_from(hay[..]);
    goose_core::make_ascii_uppercase(upper4k[..]);
    for r in ROUNDS {
        let t0 = clock_ns();
        for _ in it {
            if goose_core::eq_ascii_fold(hay[..], upper4k[..]) { sink += 1; }
        }
        samples[r] = clock_ns() - t0;
    }
    emit_bench("eq_ascii_fold_4KB", it, 4096, samples[..], sink);

    for r in ROUNDS {
        let t0 = clock_ns();
        for _ in it {
            goose_core::make_ascii_lowercase(upper4k[..]);
            sink += upper4k[0];
        }
        samples[r] = clock_ns() - t0;
    }
    emit_bench("make_ascii_lowercase_4KB", it, 4096, samples[..], sink);

    for r in ROUNDS {
        let t0 = clock_ns();
        for _ in it { sink += (goose_core::swar_find_ctl(hay[..]) + 1) as u64; }
        samples[r] = clock_ns() - t0;
    }
    emit_bench("swar_find_ctl_4KB", it, 4096, samples[..], sink);

    for r in ROUNDS {
        let t0 = clock_ns();
        for _ in it { sink += (goose_core::count_byte(hay[..], 'a') + 1) as u64; }
        samples[r] = clock_ns() - t0;
    }
    emit_bench("count_byte_4KB", it, 4096, samples[..], sink);
}

fn bench_hex() {
    var raw4k: u8[4096] = [0; 4096];
    fill_pseudo_bytes(raw4k[..]);
    var enc:     u8[..8192]  = [];
    var dec:     u8[..4096]  = [];
    var samples: i64[ROUNDS] = [0; ROUNDS];
    var sink:    u64         = 1;

    let it: i64 = 5000;
    for r in ROUNDS {
        let t0 = clock_ns();
        for _ in it {
            enc.clear();
            assert(goose_core::encode_hex(raw4k[..], enc, false));
            sink += enc.len as u64;
        }
        samples[r] = clock_ns() - t0;
    }
    emit_bench("encode_hex_4KB", it, 4096, samples[..], sink);

    for r in ROUNDS {
        let t0 = clock_ns();
        for _ in it {
            dec.clear();
            assert(goose_core::decode_hex(enc[..], dec));
            sink += dec.len as u64;
        }
        samples[r] = clock_ns() - t0;
    }
    emit_bench("decode_hex_4KB", it, enc.len, samples[..], sink);
}

fn main() {
    bench_crc32();
    bench_json_esc();
    bench_base32();
    bench_swar_bytes();
    bench_hex();
}
