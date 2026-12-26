# Agent notes for goose-core

Pure-Goose Sans-IO micro-stdlib (`namespace goose_core;`, zero external Goose deps, zero C shims, zero mutable globals).

## Layout and build config

- `goose_core.goose`: package entry point re-exporting all 15 modules under `core/`.
- `core/{ct,bits,math,random,case,search,trim,split,codec,utf8,crc32,base32,json_esc,proto,semver}.goose`: acyclic utility modules.
- `goose_core.build`: package sidecar (`exclude = ["scratch", "vendor", "tools", "bench", "examples"];`).
- `.litconfig`: `ceiling = 25.0`, `bce = true`, `sloc_exclude = tests/, tools/, bench/, examples/, vendor/, .gemini/`, `cc = tools/clutch_cc.sh`, `cc_windows = tools/gcc_noavx.cmd`.
- `clutch.toml`: optional modular C-backend settings.
- `bench/bench_core.goose`: compiled `-O2` microbenchmark suite reporting median `ns/op` and `MB/s` across 9 rounds.
- `tests/{math_bits_test,codec_base32_crc_test,json_proto_semver_test,search_trim_case_split_test}.goose`: compiled LIT suites using hard `assert(...)` and `// CHECK:` directives.
- `tools/{licensing.py,gcc_noavx.cmd,clutch_cc.sh}`: SPDX header checker and compiler wrappers.

## Package invariants

- Keep `goose_core.goose` and `core/*.goose` strictly pure Goose (`std`, plus stdlib `json` in `core/json_esc.goose`) with zero C shims, zero `extern fn` declarations, zero OS calls, and zero external package dependencies.
- Maintain zero kept bounds checks across `goose_core.goose` and all 4 test suites (`goose check --stats --bce-lines`), zero data stacks (`goose check --stacks`), G-CRAP gate <= 25.0, and zero compiler smells (`goose-lit sloc . --smells --bce`).
- Keep `SlotRegistry` as a flat non-nested `root struct` (`RuntimeSlot[>..]` and `u8[>..]`).
- Do not add global `::` UFCS methods; use namespaced `goose_core::` functions to avoid collisions in downstream repos (`goose-wing`, `anser`, `pinion`, `goose-iroh`).
- Use `remove-ai-tells` plain factual prose with zero em dashes in docs and comments.
- Keep Apache-2.0 SPDX headers (`Copyright (c) 2026 Lemon4ksan`) on all tracked `.goose`, `.build`, `.py`, `.sh`, `.cmd`, and `.yml` files.

## Verification commands

- `just check`: runs `goose check --stacks --stats goose_core.goose` and `goose-lit check .`.
- `just test`: runs `goose-lit tests`.
- `just bench`: builds `-O2` `bin/bench_core[.exe]` via `clutch` (or fallback compiler) and prints median `ns/op` and `MB/s`.
- `just bce`: runs `goose check --bce-lines goose_core.goose`.
- `just crap`: runs `goose-lit crap . --threshold 25.0`.
- `just fmt` / `just fmt-check`: formats or checks `.goose` formatting.
- `just license-check`: runs `python tools/licensing.py --check`.
- `just lint`: runs `ruff check tools/`.
