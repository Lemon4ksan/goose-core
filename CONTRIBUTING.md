# Contributing to goose-core

This document covers architectural invariants, layout, and verification commands for `goose-core`.

## Invariants

1. Keep every module 100% pure Goose (`std`, plus stdlib `json` in `core/json_esc.goose`). Do not add C shims, `extern fn` declarations, OS/network imports, or external Goose package dependencies.
2. Keep hot functions `checkfree` and maintain zero kept bounds checks across `goose_core.goose` (`goose check --bce-lines goose_core.goose`).
3. Do not use recursion on untrusted byte streams or nested `root struct` definitions.
4. Roll back caller output buffers with `defer if !committed { out.resize(saved_len); };` whenever a fallible encoder or formatter fails.
5. Do not define global `::` UFCS methods. Expose helpers under `namespace goose_core;` so downstream packages do not hit symbol collisions.
6. Return explicit `bool` or `SemverError` failure values on malformed input; never panic on untrusted slices.

## Prerequisites

- Goose compiler `v2026.5+` on `PATH`.
- `goose-lit` `v0.1.0+` on `PATH`.
- Python 3.12+ and `ruff` for `tools/licensing.py`.
- `just` for recipes in [`Justfile`](Justfile).

## Verification workflow

```sh
just fmt
just fmt-check
just license-check
just lint
just check
just bce
just test
just crap
```

If new files are missing Apache-2.0 SPDX headers, run `just license-fix`.

## Pull request checklist

- [ ] `just check` and `just test` pass with zero failures.
- [ ] `just bce` reports zero kept bounds checks across `goose_core.goose`.
- [ ] `just crap` stays at or below the 25.0 complexity ceiling.
- [ ] `just fmt-check`, `just license-check`, and `just lint` pass.
- [ ] Every bug fix or new primitive includes a regression test in `tests/`.
- [ ] Commit messages follow Conventional Commits (`feat:`, `fix:`, `refactor:`, `perf:`, `test:`, `chore:`).
