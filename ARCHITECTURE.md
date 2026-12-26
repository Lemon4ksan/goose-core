# Architecture

`goose-core` groups pure-Goose Sans-IO utility primitives behind a strict acyclic import graph under `namespace goose_core;`. Downstream packages (`goose-wing`, `gosling`, `kiln`, `anser`, `aef`, `repluma`, `pinion`, `goose-iroh`, `chimera`) import a single zero-dependency package instead of maintaining separate copies of arithmetic, byte codec, checksum, wire framing, and version resolution code.

## Design rules

1. Freestanding pure Goose: modules import only Goose `std` (and stdlib `json` in `core/json_esc.goose`) plus sibling `core.*` modules. Zero C shims, zero `extern fn` declarations, zero OS calls, and zero mutable global variables keep native and `wasm32` targets identical.
2. Zero kept bounds checks on hot paths: integer codecs, SWAR loops, UTF-8 scanners, CRC32 loops, Base32 tables, Protobuf readers, and SemVer parsers use `checkfree` or guarded slicing verified by `goose check --bce-lines goose_core.goose`.
3. Zero recursion and caller-owned storage: parsers and encoders run in bounded iterative loops over caller-supplied slices (`const u8[:]`) and generic buffers (`B&`) with transactional `defer if !committed { out.resize(saved_len); };` rollback on error or overflow.
4. Flat non-nested arenas: `SlotRegistry` is a single `root struct` owning flat `RuntimeSlot[>..]` and `u8[>..]` arrays addressed by `u32` offsets and lengths, with no nested `root struct` fields.
5. No global UFCS collisions: buffer helpers (`buf_push`, `buf_append`, `buf_set`, `compact_wire_buffer`) are namespaced functions under `goose_core::` instead of global `::` UFCS methods so consumers like `goose-wing` can keep their own UFCS extensions without ambiguity.

## Import DAG

- `core/ct.goose` -> `std`
- `core/bits.goose` -> `std`
- `core/crc32.goose` -> `std`
- `core/math.goose` -> `std`, `core.ct`
- `core/random.goose` -> `std`, `core.ct`, `core.bits`, `core.math`
- `core/codec.goose` -> `std`, `core.bits`, `core.ct`
- `core/utf8.goose` -> `std`, `core.bits`, `core.codec`
- `core/base32.goose` -> `std`, `core.codec`
- `core/json_esc.goose` -> `std`, `json`, `core.ct`, `core.math`, `core.codec`, `core.utf8`
- `core/proto.goose` -> `std`, `core.ct`, `core.bits`, `core.math`, `core.codec`
- `core/semver.goose` -> `std`, `core.codec`
- `goose_core.goose` -> `std`, `core.{ct,bits,math,random,codec,utf8,crc32,base32,json_esc,proto,semver}`

## Pure-Goose substitutes for platform intrinsics

- `mul_wide_u64` in `core/math.goose` decomposes 64x64 multiplication into four 32x32 partial products whose intermediate sums stay below `2^64`, replacing C `mulhi_u64` shims.
- `ct_mask_u32` and `ct_mask_u64` in `core/ct.goose` compute two's-complement all-ones masks in pure Goose (`0 - (bit & 1)`). Callers that need compiler-barrier isolation against speculative optimization on secret key material should wrap those values in a platform barrier at the cryptographic layer.
- `crc32_ieee` and `crc32c` in `core/crc32.goose` use 256-entry `const u32[256]` tables indexed by `u8` so the compiler eliminates all bounds checks without SIMD C shims.
