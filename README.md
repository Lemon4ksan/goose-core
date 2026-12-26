# goose-core

<p>
  <a href="https://github.com/Lemon4ksan/goose-core/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/Lemon4ksan/goose-core/ci.yml?branch=main&style=flat-square" alt="CI"></a>
  <a href="https://github.com/Lemon4ksan/goose-core/releases"><img src="https://img.shields.io/github/v/release/Lemon4ksan/goose-core?style=flat-square" alt="Release"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-Apache%202.0-lightgrey.svg?style=flat-square" alt="License"></a>
  <a href="https://github.com/aardappel/goose"><img src="https://img.shields.io/badge/goose-v2026.5+-1f2328.svg?style=flat-square" alt="Goose"></a>
</p>

Zero-dependency pure-Goose Sans-IO utility library (`namespace goose_core;`) providing checked and saturating integer math, bitwise and endianness codecs, constant-time primitives, deterministic PRNGs, 64-bit SWAR byte search/trim/case/split routines, UTF-8 validation and scalar codecs, integer formatting and parsing, Slice-by-8 CRC32/CRC32C checksums, RFC 4648 Base32/Base32hex, SWAR-accelerated RFC 8259 JSON string escaping and bounded decoding, Protobuf wire primitives, and SemVer/WebExtension version range resolution.

All modules depend only on Goose `std` (plus Goose stdlib `json` in `core/json_esc.goose`), contain zero C shims and zero OS calls, avoid global UFCS extensions to prevent symbol collisions in downstream packages, and compile with zero kept bounds checks and zero data stacks.

## Quick start

```goose
import std;
import goose_core from "github.com/Lemon4ksan/goose-core@v0.1.0";

fn main() {
    let crc = goose_core::crc32c("123456789");
    assert(crc == 0xE3069283);

    var encoded: u8[..32] = [];
    assert(goose_core::base32_encode("foobar", encoded, true, true));
    assert(encoded[..] == "MZXW6YTBOI======");

    let pos = goose_core::fast_find_crlfcrlf("GET / HTTP/1.1\r\nHost: a\r\n\r\n");
    assert(pos == 23);

    let ver, err = goose_core::parse_semver4("1.4.2.9");
    assert(err == goose_core::SemverError.Ok && ver.build == 9);
}
```

## Module layout

- `goose_core.goose`: root aggregator for `namespace goose_core;`.
- `core/ct.goose`: integer boundary constants, branchless comparisons, masks, multiplexers, min/max/abs/clamp, and `ct_eq_bytes`.
- `core/bits.goose`: 32/64-bit rotations, power-of-two helpers, little/big-endian slice readers and writers, and 64-bit SWAR byte masks.
- `core/math.goose`: pure-Goose 64x64 to 128-bit unsigned multiplication (`mul_wide_u64`), `wymum`, saturating and checked arithmetic (`CheckedU64`, `CheckedI64`, `checked_*_u64`), and Euclidean `div_euclid_i64` / `rem_euclid_i64`.
- `core/random.goose`: `splitmix64`, `WyRand` v4.2, and Lemire biased/unbiased fast-range reduction.
- `core/case.goose`: ASCII predicates, RFC 9110 `is_tchar`, RFC 3986 `is_uri_unreserved`, branchless in-place case transforms, and 64-bit SWAR case-folded comparison and search.
- `core/search.goose`: 32-byte unrolled SWAR `index_of_byte`, `last_index_of_byte`, `count_byte`, 64-bit SWAR `byteset_find_small4` / `byteset_rfind_small4`, 32-byte unrolled packed-pair search (`find_pair_swar`), Two-Way substring search, `swar_find_ctl`, `fast_find_crlfcrlf`, `starts_with`, `ends_with`, and `equal_short`.
- `core/trim.goose`: zero-copy `trim_lws*`, `trim_ascii_space*`, `trim_*_byte`, and 64-bit SWAR `trim_bytes` (`trim_left_small4` / `trim_right_small4`).
- `core/split.goose`: zero-copy `partition_byte`, `split_once*`, `rsplit_once_byte`, `strip_prefix*`, `strip_suffix*`, `collapse_repeats_in_place`, `ByteTokenizer`, and quote-aware `split_once_unquoted_byte`.
- `core/codec.goose`: safe buffer helpers (`buf_push`, `buf_append`, `buf_set`, `buf_grow_zero`, `compact_wire_buffer`), hex codecs, strict decimal/hex integer parsers, and zero-allocation integer formatters (`format_u64_dec`, `fast_u64toa`).
- `core/utf8.goose`: 16-byte SWAR ASCII scanner, `find_crlf`, RFC 3629 UTF-8 validation, Hoehrmann 364-byte streaming DFA, scalar decoding/encoding, and UTF-8 boundary clamping.
- `core/crc32.goose`: pure-Goose Slice-by-8 IEEE 802.3 CRC32 (`0xEDB88320`), Slice-by-8 Castagnoli CRC32C (`0x82F63B78`), and LevelDB/RocksDB CRC32C masking.
- `core/base32.goose`: pre-sized direct-slice 5-byte/8-char RFC 4648 Section 6 Base32 and Section 7 Base32hex (padded or unpadded, case-insensitive strict decoding), prefix encoding, and 32-character Chrome extension `a..p` ID codecs.
- `core/json_esc.goose`: 64-bit SWAR clean-ASCII fast-skip RFC 8259 Section 7 JSON string escaping, fallible transactional formatting, `\uXXXX` and UTF-16 surrogate pair decoding, and bounded `json::Reader` string extraction.
- `core/proto.goose`: Base-128 varint codecs, ZigZag 32/64-bit encoding, tag validation, fixed32/fixed64 readers, field skipping, and atomic TLV field writers.
- `core/semver.goose`: strict 3-component `Semver` (`major.minor.patch`), optional 4th WebExtension build component (`parse_semver4`, `parse_webext_version`), `VersionRange` (`1.x`, `^1.2.0`, exact), and flat `SlotRegistry`.

## Performance

Measured on AMD Ryzen 5 5500U, Windows 10 (`10.0.19045`), `goose v2026.6-56-g5050acc1` + `clutch 0.1.0` (`clang 23.1.6 -O2`, pure Goose, 0 C shims). Static compiler checks report 0 kept bounds checks across all 4,671 index and slice sites (`3,828/3,828` index + `843/843` slice elided across all 4 suites) and 0 data stacks (`0 data stacks + 0 global stacks = 0 regions` on `goose_core.goose`). Reproduce with `just bench` (median of 9 rounds).

| Workload | Input | Median latency | Throughput |
| --- | --- | --- | --- |
| `crc32_ieee` (Slice-by-8) | 64 B | 23.46 ns/op | 2,727.98 MB/s |
| `crc32_ieee` (Slice-by-8) | 4 KiB | 1,899.15 ns/op | 2,156.75 MB/s |
| `crc32_ieee` (Slice-by-8) | 64 KiB | 32,829.50 ns/op | 1,996.25 MB/s |
| `crc32c` (Slice-by-8) | 64 B | 24.94 ns/op | 2,565.23 MB/s |
| `crc32c` (Slice-by-8) | 4 KiB | 1,898.23 ns/op | 2,157.79 MB/s |
| `crc32c` (Slice-by-8) | 64 KiB | 30,433.20 ns/op | 2,153.43 MB/s |
| `is_json_plain_string` (SWAR) | 4 KiB | 708.11 ns/op | 5,784.37 MB/s |
| `try_escape_json_string` (clean ASCII) | 4 KiB | 828.90 ns/op | 4,941.48 MB/s |
| `try_escape_json_string` (mixed escapes) | 4 KiB | 1,139.06 ns/op | 3,595.94 MB/s |
| `decode_json_string_into` (mixed escapes) | 4 KiB | 1,823.22 ns/op | 2,294.29 MB/s |
| `base32_encode` (5B->8C direct slice) | 4 KiB | 2,568.47 ns/op | 1,594.72 MB/s |
| `base32_decode` (8C->5B direct slice) | 6.5 KiB | 3,065.42 ns/op | 2,138.03 MB/s |
| `base32hex_encode` (5B->8C direct slice) | 4 KiB | 2,569.15 ns/op | 1,594.30 MB/s |
| `base32hex_decode` (8C->5B direct slice) | 6.5 KiB | 3,096.15 ns/op | 2,116.82 MB/s |
| `index_of_byte` (32B SWAR) | 4 KiB | 514.84 ns/op | 7,955.79 MB/s |
| `find` (`find_pair_swar`, 16B needle) | 4 KiB | 527.29 ns/op | 7,767.94 MB/s |
| `fast_find_crlfcrlf` (SWAR + u32) | 4 KiB | 519.84 ns/op | 7,879.34 MB/s |
| `find_byteset` (`byteset_find_small4`) | 4 KiB | 833.92 ns/op | 4,911.74 MB/s |
| `trim_bytes` (`trim_left/right_small4`) | 256 B | 35.39 ns/op | 7,232.04 MB/s |
| `eq_ascii_fold` (64-bit SWAR) | 4 KiB | 481.44 ns/op | 8,507.80 MB/s |

## Verification

```sh
just check
just test
just bench
just bce
just fmt-check
just license-check
just lint
```

## License

Apache License 2.0. See [LICENSE](LICENSE).

Copyright (c) 2026 Lemon4ksan (Komolov Arsenii).
