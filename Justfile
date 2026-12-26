# Task runner for goose-core

set windows-shell := ["powershell.exe", "-NoLogo", "-ExecutionPolicy", "Bypass", "-Command"]

default:
    @just --list --unsorted

# Format all Goose source files in place
fmt:
    goose format .

# Verify Goose source formatting without modifying files
fmt-check:
    goose format --check .

# Check SPDX Apache-2.0 license headers
license-check:
    python tools/licensing.py --check

# Apply missing SPDX Apache-2.0 license headers
license-fix:
    python tools/licensing.py --fix

# Lint Python tooling with Ruff
lint:
    ruff check tools/

# Verify zero kept bounds checks across goose_core.goose
bce:
    goose check --bce-lines goose_core.goose

# Typecheck package and test suites
check target=".":
    goose check --stacks --stats goose_core.goose
    goose-lit check "{{ target }}"

# Run LIT test suites via goose-lit
[unix]
test pattern="tests" *args:
    #!/usr/bin/env sh
    set -eu
    export GOOSE_CC="$(pwd)/tools/clutch_cc.sh"
    goose-lit "{{ pattern }}" {{ args }}

[windows]
test pattern="tests" *args:
    $env:GOOSE_CC = (Resolve-Path tools/gcc_noavx.cmd).Path; goose-lit "{{ pattern }}" {{ args }}

# Run static G-CRAP complexity gate
crap target="." threshold="25.0":
    goose-lit crap "{{ target }}" --threshold {{ threshold }}

# Run compiled -O2 microbenchmark suite (median ns/op and MB/s)
[unix]
bench:
    #!/usr/bin/env sh
    set -eu
    mkdir -p bin
    if command -v clutch >/dev/null 2>&1; then
        clutch build -O2 -o bin/bench_core bench/bench_core.goose
    else
        export GOOSE_CC="$(pwd)/tools/clutch_cc.sh"
        goose build -O2 -o bin/bench_core bench/bench_core.goose
    fi
    ./bin/bench_core

[windows]
bench:
    New-Item -ItemType Directory -Force -Path bin | Out-Null; if (Get-Command clutch -ErrorAction SilentlyContinue) { clutch build -O2 -o bin/bench_core.exe bench/bench_core.goose } else { $env:GOOSE_CC = (Resolve-Path tools/gcc_noavx.cmd).Path; goose build -O2 -o bin/bench_core.exe bench/bench_core.goose }; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }; .\bin\bench_core.exe
