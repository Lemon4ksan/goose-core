// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// SemVer (major.minor.patch), optional 4th WebExtension build component, version ranges,
// and flat non-nested runtime SlotRegistry.
namespace goose_core;

import std;
import core.codec;

const SLOT_NO_INDEX: u32 = 0xFFFFFFFF;

enum SemverError {
    Ok,
    InvalidVersion,
    InvalidPath,
    NoCompatibleSlot,
}

struct Semver {
    major:     u32  = 0,
    minor:     u32  = 0,
    patch:     u32  = 0,
    build:     u32  = 0,
    has_build: bool = false,
}

enum RangeKind {
    Exact,
    Caret,
    MajorWildcard,
}

struct VersionRange {
    kind:      RangeKind = RangeKind.MajorWildcard,
    major:     u32       = 0,
    min_minor: u32       = 0,
    min_patch: u32       = 0,
    min_build: u32       = 0,
    has_build: bool      = false,
}

struct RuntimeSlot {
    version:  Semver = Semver { .. },
    path_off: u32    = 0,
    path_len: u32    = 0,
}

root struct SlotRegistry {
    slots: RuntimeSlot[>..] = [],
    paths: u8[>..]          = [],
}

// Parses one strict non-negative u32 version component (rejects empty and leading zeros like "01").
checkfree fn parse_version_part(s: const u8[:]) -> u32, bool {
    guard s.len > 0 else { return 0, false; }
    guard !(s.len > 1 && s[0] == '0') else { return 0, false; }
    return parse_u32_dec(s);
}

// Splits up to 4 dot-separated version components into parts[0..count].
checkfree fn parse_dotted_components(s: const u8[:], parts: u32[4]&) -> i64, bool {
    guard s.len > 0 else { return 0, false; }
    var count: i64 = 0;
    var start: i64 = 0;
    for i in s.len {
        if s[i] == '.' {
            guard count < 3 && i > start else { return 0, false; }
            let v, ok = parse_version_part(s[start..i]);
            guard ok else { return 0, false; }
            parts[count] = v;
            count += 1;
            start = i + 1;
        }
    }
    guard start < s.len && count < 4 else { return 0, false; }
    let last_v, ok_last = parse_version_part(s[start..]);
    guard ok_last else { return 0, false; }
    parts[count] = last_v;
    return count + 1, true;
}

// Parses a strict 3-component major.minor.patch SemVer string (no leading 'v' or prerelease).
checkfree fn parse_semver(s: const u8[:]) -> Semver, SemverError {
    var parts: u32[4] = [0; 4];
    let n, ok = parse_dotted_components(s, parts);
    guard ok && n == 3 else { return Semver { .. }, SemverError.InvalidVersion; }
    return Semver {
        major:     parts[0],
        minor:     parts[1],
        patch:     parts[2],
        build:     0,
        has_build: false,
    }, SemverError.Ok;
}

// Parses a 3- or 4-component version string (major.minor.patch or major.minor.patch.build).
checkfree fn parse_semver4(s: const u8[:]) -> Semver, SemverError {
    var parts: u32[4] = [0; 4];
    let n, ok = parse_dotted_components(s, parts);
    guard ok && (n == 3 || n == 4) else { return Semver { .. }, SemverError.InvalidVersion; }
    return Semver {
        major:     parts[0],
        minor:     parts[1],
        patch:     parts[2],
        build:     if n == 4 { parts[3] } else { 0 },
        has_build: n == 4,
    }, SemverError.Ok;
}

// Parses a WebExtension manifest version string with 1 to 4 dot-separated u32 components.
checkfree fn parse_webext_version(s: const u8[:]) -> Semver, SemverError {
    var parts: u32[4] = [0; 4];
    let n, ok = parse_dotted_components(s, parts);
    guard ok && n >= 1 && n <= 4 else { return Semver { .. }, SemverError.InvalidVersion; }
    return Semver {
        major:     parts[0],
        minor:     parts[1],
        patch:     parts[2],
        build:     parts[3],
        has_build: n == 4,
    }, SemverError.Ok;
}

// Parses a version requirement: "1.x", "1.X", "^1.2.0", "^1.2.0.1", "1.2.3", or "1.2.3.4".
checkfree fn parse_version_range(s: const u8[:]) -> VersionRange, SemverError {
    let empty = VersionRange { .. };
    guard s.len >= 3 else { return empty, SemverError.InvalidVersion; }

    if s[0] == '^' {
        let ver, err = parse_semver4(s[1..]);
        guard err == SemverError.Ok else { return empty, err; }
        return VersionRange {
            kind:      RangeKind.Caret,
            major:     ver.major,
            min_minor: ver.minor,
            min_patch: ver.patch,
            min_build: ver.build,
            has_build: ver.has_build,
        }, SemverError.Ok;
    }

    if s[s.len - 2] == '.' && (s[s.len - 1] == 'x' || s[s.len - 1] == 'X') {
        let maj, ok = parse_version_part(s[..s.len - 2]);
        guard ok else { return empty, SemverError.InvalidVersion; }
        return VersionRange {
            kind:      RangeKind.MajorWildcard,
            major:     maj,
            min_minor: 0,
            min_patch: 0,
            min_build: 0,
            has_build: false,
        }, SemverError.Ok;
    }

    let exact, err = parse_semver4(s);
    guard err == SemverError.Ok else { return empty, err; }
    return VersionRange {
        kind:      RangeKind.Exact,
        major:     exact.major,
        min_minor: exact.minor,
        min_patch: exact.patch,
        min_build: exact.build,
        has_build: exact.has_build,
    }, SemverError.Ok;
}

checkfree inline fn cmp_u32(a: u32, b: u32) -> i32 {
    if a < b { return -1; }
    if a > b { return 1; }
    return 0;
}

// Compares two versions lexicographically across (major, minor, patch, build).
// Returns -1 if a < b, 0 if equal, 1 if a > b.
checkfree fn semver_cmp(a: Semver, b: Semver) -> i32 {
    let c0 = cmp_u32(a.major, b.major);
    if c0 != 0 { return c0; }
    let c1 = cmp_u32(a.minor, b.minor);
    if c1 != 0 { return c1; }
    let c2 = cmp_u32(a.patch, b.patch);
    if c2 != 0 { return c2; }
    return cmp_u32(a.build, b.build);
}

// Returns true if ver satisfies req.
checkfree fn slot_matches(ver: Semver, req: VersionRange) -> bool {
    guard ver.major == req.major else { return false; }
    match req.kind {
        Exact => {
            return ver.minor == req.min_minor
                && ver.patch == req.min_patch
                && ver.build == req.min_build;
        },
        MajorWildcard => { return true; },
        Caret => {
            if ver.minor != req.min_minor { return ver.minor > req.min_minor; }
            if ver.patch != req.min_patch { return ver.patch > req.min_patch; }
            return ver.build >= req.min_build;
        },
    }
}

// Formats ver as "major.minor.patch" (or "major.minor.patch.build" when has_build is true) into out.
fn format_semver<B>(ver: Semver, out: B&) -> bool {
    let saved_len = out.len;
    var committed = false;
    defer if !committed { out.resize(saved_len); };
    guard try_format_u64_dec(ver.major as u64, out)
        && buf_push(out, '.')
        && try_format_u64_dec(ver.minor as u64, out)
        && buf_push(out, '.')
        && try_format_u64_dec(ver.patch as u64, out) else {
        return false;
    }
    if ver.has_build {
        guard buf_push(out, '.') && try_format_u64_dec(ver.build as u64, out) else {
            return false;
        }
    }
    committed = true;
    return true;
}

// Clears all registered slots and backing path storage.
fn slot_registry_clear(reg: SlotRegistry&) {
    reg.slots.clear();
    reg.paths.clear();
}

// Registers a runtime slot with its backing path in reg.
fn register_slot(reg: SlotRegistry&, ver: Semver, runtime_path: const u8[:]) -> SemverError {
    guard runtime_path.len > 0 else { return SemverError.InvalidPath; }
    guard reg.paths.len >= 0 && reg.paths.len <= 0xFFFFFFFF
        && runtime_path.len <= 0xFFFFFFFF - reg.paths.len else {
        return SemverError.InvalidPath;
    }
    let off = reg.paths.len as! u32;
    reg.paths.append(runtime_path);
    reg.slots.push(RuntimeSlot {
        version:  ver,
        path_off: off,
        path_len: runtime_path.len as! u32,
    });
    return SemverError.Ok;
}

// Returns the path slice stored for slot index idx, or ("", false) if out of range.
checkfree fn slot_path(reg: const SlotRegistry&, idx: u32) -> const u8[:], bool {
    let i = idx as i64;
    guard i >= 0 && i < reg.slots.len else { return "", false; }
    let slot = reg.slots[i];
    let start = slot.path_off as i64;
    let len = slot.path_len as i64;
    guard start >= 0 && len >= 0 && start <= reg.paths.len && len <= reg.paths.len - start else {
        return "", false;
    }
    let end = start + len;
    guard start >= 0 && start <= end && end <= reg.paths.len else { return "", false; }
    return reg.paths[start..end], true;
}

// Selects the highest installed runtime slot satisfying req, failing closed if none matches.
checkfree fn resolve_slot(reg: const SlotRegistry&, req: VersionRange) -> u32, SemverError {
    var best_idx: u32 = SLOT_NO_INDEX;
    var best_ver = Semver { .. };
    for i in reg.slots.len {
        let cand = reg.slots[i].version;
        if slot_matches(cand, req) {
            if best_idx == SLOT_NO_INDEX || semver_cmp(cand, best_ver) > 0 {
                best_idx = i as! u32;
                best_ver = cand;
            }
        }
    }
    guard best_idx != SLOT_NO_INDEX else { return SLOT_NO_INDEX, SemverError.NoCompatibleSlot; }
    return best_idx, SemverError.Ok;
}

// Resolves the highest compatible runtime slot and returns its stored path slice directly.
checkfree fn resolve_slot_path(
    reg: const SlotRegistry&,
    req: VersionRange,
) -> const u8[:], SemverError {
    let idx, err = resolve_slot(reg, req);
    guard err == SemverError.Ok else { return "", err; }
    let p, ok = slot_path(reg, idx);
    guard ok else { return "", SemverError.InvalidPath; }
    return p, SemverError.Ok;
}
