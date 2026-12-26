# goose-core

<p>
  <a href="https://github.com/Lemon4ksan/goose-core/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/Lemon4ksan/goose-core/ci.yml?branch=main&style=flat-square" alt="CI"></a>
  <a href="https://github.com/Lemon4ksan/goose-core/releases"><img src="https://img.shields.io/github/v/release/Lemon4ksan/goose-core?style=flat-square" alt="Release"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-Apache%202.0-lightgrey.svg?style=flat-square" alt="License"></a>
  <a href="https://github.com/aardappel/goose"><img src="https://img.shields.io/badge/goose-v2026.5+-1f2328.svg?style=flat-square" alt="Goose"></a>
</p>

Zero-dependency pure-Goose Sans-IO utility library (`namespace goose_core;`) providing checked and saturating integer math, bitwise and endianness codecs, constant-time primitives, deterministic PRNGs, UTF-8 validation and scalar codecs, integer formatting and parsing, CRC32/CRC32C checksums, RFC 4648 Base32/Base32hex, RFC 8259 JSON string escaping and bounded decoding, Protobuf wire primitives, and SemVer/WebExtension version range resolution.

All modules depend only on Goose `std` (plus Goose stdlib `json` in `core/json_esc.goose`), contain zero C shims and zero OS calls, avoid global UFCS extensions to prevent symbol collisions in downstream packages, and compile with zero kept bounds checks on hot paths.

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
- `core/codec.goose`: safe buffer helpers (`buf_push`, `buf_append`, `buf_set`, `compact_wire_buffer`), ASCII predicates and SWAR case folding, hex codecs, strict decimal/hex integer parsers, and zero-allocation integer formatters (`format_u64_dec`, `fast_u64toa`).
- `core/utf8.goose`: 16-byte SWAR ASCII scanner, `find_crlf`, RFC 3629 UTF-8 validation, Hoehrmann 364-byte streaming DFA, scalar decoding/encoding, and UTF-8 boundary clamping.
- `core/crc32.goose`: 256-entry lookup table IEEE 802.3 CRC32 (`0xEDB88320`), Castagnoli CRC32C (`0x82F63B78`), and LevelDB/RocksDB CRC32C masking.
- `core/base32.goose`: RFC 4648 Section 6 Base32, RFC 4648 Section 7 Base32hex (padded or unpadded, case-insensitive strict decoding), prefix encoding, and 32-character Chrome extension `a..p` ID codecs.
- `core/json_esc.goose`: RFC 8259 Section 7 JSON string escaping, fallible transactional formatting, `\uXXXX` and UTF-16 surrogate pair decoding, and bounded `json::Reader` string extraction.
- `core/proto.goose`: Base-128 varint codecs, ZigZag 32/64-bit encoding, tag validation, fixed32/fixed64 readers, field skipping, and atomic TLV field writers.
- `core/semver.goose`: strict 3-component `Semver` (`major.minor.patch`), optional 4th WebExtension build component (`parse_semver4`, `parse_webext_version`), `VersionRange` (`1.x`, `^1.2.0`, exact), and flat `SlotRegistry`.

## Verification

```sh
just check
just test
just bce
just fmt-check
just license-check
just lint
```

## License

Apache License 2.0. See [LICENSE](LICENSE).

Copyright (c) 2026 Lemon4ksan (Komolov Arsenii).
