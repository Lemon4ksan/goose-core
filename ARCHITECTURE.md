# Architecture

`goose-core` groups pure-Goose Sans-IO utility primitives behind a strict acyclic import graph under `namespace goose_core;`. Downstream packages (`goose-wing`, `gosling`, `kiln`, `anser`, `aef`, `repluma`, `pinion`, `goose-iroh`, `chimera`) import a single zero-dependency package instead of maintaining separate copies of arithmetic, SWAR byte scanning, codec, checksum, wire framing, and version resolution code.

## Design rules

1. Freestanding pure Goose: modules import only Goose `std` (and stdlib `json` in `core/json_esc.goose`) plus sibling `core.*` modules. Zero C shims, zero `extern fn` declarations, zero OS calls, and zero mutable global variables keep native and `wasm32` targets identical.
2. Zero kept bounds checks on hot paths: integer codecs, SWAR loops, byte search/trim/case/split routines, UTF-8 scanners, Slice-by-8 CRC32 loops, Base32 block codecs, Protobuf readers, and SemVer parsers use `checkfree` or guarded slicing verified by `goose check --stats --bce-lines`.
3. Zero recursion and caller-owned storage: parsers and encoders run in bounded iterative loops over caller-supplied slices (`const u8[:]`) and generic buffers (`B&`) with transactional `defer if !committed { out.resize(saved_len); };` rollback on error or overflow.
4. Flat non-nested arenas: `SlotRegistry` is a single `root struct` owning flat `RuntimeSlot[>..]` and `u8[>..]` arrays addressed by `u32` offsets and lengths, with no nested `root struct` fields.
5. No global UFCS collisions: buffer helpers (`buf_push`, `buf_append`, `buf_set`, `buf_grow_zero`, `compact_wire_buffer`) are namespaced functions under `goose_core::` instead of global `::` UFCS methods so consumers like `goose-wing` can keep their own UFCS extensions without ambiguity.

## Import DAG

- `core/ct.goose` -> `std`
- `core/bits.goose` -> `std`
- `core/math.goose` -> `std`, `core.ct`
- `core/random.goose` -> `std`, `core.ct`, `core.bits`, `core.math`
- `core/case.goose` -> `std`, `core.bits`
- `core/search.goose` -> `std`, `core.bits`, `core.math`
- `core/trim.goose` -> `std`, `core.bits`, `core.search`
- `core/split.goose` -> `std`, `core.case`, `core.search`
- `core/codec.goose` -> `std`, `core.bits`, `core.ct`, `core.case`, `core.split`
- `core/utf8.goose` -> `std`, `core.bits`, `core.codec`
- `core/crc32.goose` -> `std`, `core.bits`
- `core/base32.goose` -> `std`, `core.codec`
- `core/json_esc.goose` -> `std`, `json`, `core.ct`, `core.bits`, `core.math`, `core.codec`, `core.utf8`
- `core/proto.goose` -> `std`, `core.ct`, `core.bits`, `core.math`, `core.codec`
- `core/semver.goose` -> `std`, `core.codec`
- `goose_core.goose` -> `std`, all 15 `core.*` modules

## Pure-Goose substitutes for platform intrinsics

- `mul_wide_u64` in `core/math.goose` decomposes 64x64 multiplication into four 32x32 partial products whose intermediate sums stay below `2^64`, replacing C `mulhi_u64` shims.
- `index_of_byte` in `core/search.goose` scans 32 bytes per iteration with four parallel 64-bit SWAR masks, replacing `memchr` C shims.
- `crc32_ieee` and `crc32c` in `core/crc32.goose` use Slice-by-8 `const u32[256][8]` tables (8 KiB per polynomial) indexed by `u8` so eight parallel table loads execute per 8-byte step with zero kept bounds checks and zero SIMD C shims.
- `swar_skip_json_clean` in `core/json_esc.goose` scans 8 bytes per iteration across clean ASCII runs (`0x20 <= b < 0x80`, `!= '"'`, `!= '\\'`) so clean spans bulk-copy via one slice append instead of byte-by-byte pushes.
- `base32_encode_with` and `base32_decode_with` in `core/base32.goose` pre-size output storage once via `buf_grow_zero` and transform 5-byte and 8-character blocks directly in caller-owned slices with rollback on invalid decode input.
- `ct_mask_u32` and `ct_mask_u64` in `core/ct.goose` compute two's-complement all-ones masks in pure Goose (`0 - (bit & 1)`). Callers that need compiler-barrier isolation against speculative optimization on secret key material should wrap those values in a platform barrier at the cryptographic layer.
