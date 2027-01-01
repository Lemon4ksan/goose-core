# Changelog

## [0.1.3](https://github.com/Lemon4ksan/goose-core/compare/v0.1.2...v0.1.3) (2027-01-01)


### Bug Fixes

* **core:** prove fast_u64toa slice lengths for Goose v2026.8 checkfree ([075e738](https://github.com/Lemon4ksan/goose-core/commit/075e738a3a9f76f0bbcc03c86ec5855112a66d40))

## [0.1.2](https://github.com/Lemon4ksan/goose-core/compare/v0.1.1...v0.1.2) (2026-12-29)


### Bug Fixes

* **core:** keep eq_ascii_fold and index_of_byte hiss-compatible while preserving SIMD in fast_find_crlfcrlf ([5f697b8](https://github.com/Lemon4ksan/goose-core/commit/5f697b8fc2323872c6a27db0c445944c304de067))

## [0.1.1](https://github.com/Lemon4ksan/goose-core/compare/v0.1.0...v0.1.1) (2026-12-29)


### Performance Improvements

* **simd:** add checkfree SIMD kernels for search, case fold, hex, and base32 encode ([524e93d](https://github.com/Lemon4ksan/goose-core/commit/524e93d8fcb8e9ee4694bbd48e91efacdc0a98dc))

## 0.1.0 (2026-12-26)


### Features

* extract standalone pure-Goose goose-core utility package ([367f8e4](https://github.com/Lemon4ksan/goose-core/commit/367f8e465aaa814e2a954793bc29ed42058203b2))


### Performance Improvements

* port SWAR byte modules and optimize CRC32, JSON escaping, and Base32 ([73eefe4](https://github.com/Lemon4ksan/goose-core/commit/73eefe48bbea1cefbeca6cd082296321217d953a))
