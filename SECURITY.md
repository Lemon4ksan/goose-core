# Security policy

## Supported versions

`goose-core` is in `0.x` (`version.txt`). Security fixes apply to the `main` branch and the latest tagged release.

## Reporting a vulnerability

Do not open public GitHub issues or pull requests for suspected vulnerabilities. Report security bugs through [GitHub Private Vulnerability Reporting](https://github.com/Lemon4ksan/goose-core/security/advisories/new).

Include the following details in your report:

- Affected module and function path (for example, `core/proto.goose` or `core/json_esc.goose`).
- A minimal Goose test or raw byte sequence that reproduces the bug.
- Impact class: bounds violation or panic on untrusted input, integer overflow or wrap-around in checked/saturating math, UTF-8 overlong or surrogate acceptance, SWAR search/trim/JSON false skip, Base32 non-canonical padding acceptance, or Protobuf varint/length truncation bug.

Reports receive an initial triage response within 7 days. Once a fix is verified on `main`, an advisory is published upon release.

## Scope

The security boundary covers untrusted byte inputs processed by all `core/*.goose` functions:

- Checked, saturating, widening, and Euclidean integer arithmetic in `core/math.goose` and `core/ct.goose`.
- Bounds-checked endianness codecs, SWAR byte search, Two-Way substring search, trimming, splitting, and case folding in `core/{bits,case,search,trim,split}.goose`.
- RFC 3629 UTF-8 validation (including Hoehrmann streaming DFA overlong and surrogate rejection) in `core/utf8.goose`.
- Strict decimal, hexadecimal, Base32, and Base32hex parsing and decoding in `core/codec.goose` and `core/base32.goose`.
- Slice-by-8 IEEE CRC32 and Castagnoli CRC32C checksums in `core/crc32.goose`.
- RFC 8259 JSON SWAR escaping, escape decoding, surrogate-pair validation, and partial-decode scrubbing in `core/json_esc.goose`.
- Protobuf Base-128 varint overflow, field-number range (`1..2^29-1`), and length-delimited bounds checking in `core/proto.goose`.
- SemVer/WebExtension version parsing and fail-closed `SlotRegistry` bounds checks in `core/semver.goose`.

## Out of scope

- Fixed-capacity buffer rejection when a fallible API returns `false` and rolls back `out` without panicking or corrupting memory.
- Timing side-channels introduced by downstream C compilers optimizing pure-Goose algebraic masks in `core/ct.goose`; cryptographic callers requiring compiler barriers must apply platform barriers around secret-dependent masks.
