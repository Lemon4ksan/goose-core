// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// Zero-allocation slice partitioning, prefix/suffix stripping, and single-delimiter tokenization.
namespace goose_core;

import std;
import core.case;
import core.search;

// Partitions s around the first occurrence of sep into (head, matched_sep, tail).
checkfree fn partition_byte(s: const u8[:], sep: u8) -> const u8[:], const u8[:], const u8[:] {
    let idx = index_of_byte(s, sep);
    guard idx >= 0 && idx < s.len else { return s, "", ""; }
    return s[..idx], s[idx..idx + 1], s[idx + 1..];
}

// Splits s around the first occurrence of delim, returning (head, tail, found).
checkfree fn split_once_byte(s: const u8[:], delim: u8) -> const u8[:], const u8[:], bool {
    let head, sep, tail = partition_byte(s, delim);
    return head, tail, sep.len > 0;
}

// Splits s around the last occurrence of delim, returning (head, tail, found).
checkfree fn rsplit_once_byte(s: const u8[:], delim: u8) -> const u8[:], const u8[:], bool {
    let idx = last_index_of_byte(s, delim);
    guard idx >= 0 && idx < s.len else { return s, "", false; }
    return s[..idx], s[idx + 1..], true;
}

// Splits s around the first occurrence of subslice delim, returning (head, tail, found).
checkfree fn split_once(s: const u8[:], delim: const u8[:]) -> const u8[:], const u8[:], bool {
    guard delim.len > 0 && delim.len <= s.len else { return s, "", false; }
    let idx = find(s, delim);
    let end = idx + delim.len;
    guard idx >= 0 && end >= idx && end <= s.len else { return s, "", false; }
    return s[..idx], s[end..], true;
}

// Collapses consecutive runs of target in-place in buf and returns the compacted length.
checkfree fn collapse_repeats_in_place(buf: u8[:], target: u8) -> i64 {
    let n = buf.len;
    guard n > 1 else { return n; }
    var prev = buf[0];
    var write_idx: i64 = 1;
    for i in 1..n {
        let curr = buf[i];
        if prev != target || curr != target {
            guard write_idx < n else { break; }
            buf[write_idx] = curr;
            write_idx += 1;
        }
        prev = curr;
    }
    return write_idx;
}

// Removes prefix from s if present, returning (remainder, matched).
checkfree fn strip_prefix(s: const u8[:], prefix: const u8[:]) -> const u8[:], bool {
    guard starts_with(s, prefix) else { return s, false; }
    let plen = prefix.len;
    guard plen >= 0 && plen <= s.len else { return s, false; }
    return s[plen..], true;
}

// Removes suffix from s if present, returning (remainder, matched).
checkfree fn strip_suffix(s: const u8[:], suffix: const u8[:]) -> const u8[:], bool {
    guard ends_with(s, suffix) else { return s, false; }
    let cut = s.len - suffix.len;
    guard cut >= 0 && cut <= s.len else { return s, false; }
    return s[..cut], true;
}

// Removes ASCII case-insensitive prefix from s, returning (remainder, matched).
checkfree fn strip_prefix_fold(s: const u8[:], prefix: const u8[:]) -> const u8[:], bool {
    guard starts_with_fold(s, prefix) else { return s, false; }
    let plen = prefix.len;
    guard plen >= 0 && plen <= s.len else { return s, false; }
    return s[plen..], true;
}

// Removes ASCII case-insensitive suffix from s, returning (remainder, matched).
checkfree fn strip_suffix_fold(s: const u8[:], suffix: const u8[:]) -> const u8[:], bool {
    guard ends_with_fold(s, suffix) else { return s, false; }
    let cut = s.len - suffix.len;
    guard cut >= 0 && cut <= s.len else { return s, false; }
    return s[..cut], true;
}

// Zero-allocation byte tokenizer for iterating over delimiter-separated tokens.
struct ByteTokenizer {
    src:       const u8[:],
    cursor:    i64  = 0,
    delim:     u8   = 0,
    exhausted: bool = false,
}

// Initializes a ByteTokenizer on src scanning for single byte delimiter delim.
checkfree fn make_byte_tokenizer(src: const u8[:], delim: u8) -> ByteTokenizer {
    return ByteTokenizer {
        src:       src,
        cursor:    0,
        delim:     delim,
        exhausted: false,
    };
}

// Returns the unconsumed remainder slice of tok.src starting at tok.cursor.
checkfree fn token_rest(tok: const ByteTokenizer&) -> const u8[:] {
    let c = tok.cursor;
    guard !tok.exhausted && c >= 0 && c < tok.src.len else {
        return "";
    }
    return tok.src[c..];
}

// Peeks at the next token without advancing tok.
checkfree fn token_peek(tok: const ByteTokenizer&) -> const u8[:], bool {
    guard !tok.exhausted else { return "", false; }
    if tok.cursor == tok.src.len {
        return "", tok.cursor > 0;
    }
    let rem = token_rest(tok);
    guard rem.len > 0 else { return "", false; }
    let rel_idx = index_of_byte(rem, tok.delim);
    if rel_idx >= 0 && rel_idx <= rem.len {
        return rem[..rel_idx], true;
    }
    return rem, true;
}

// Advances the tokenizer and yields the next token.
checkfree fn token_next(tok: ByteTokenizer&) -> const u8[:], bool {
    let part, ok = token_peek(tok);
    guard ok else {
        tok.exhausted = true;
        return "", false;
    }
    let rem = tok.src.len - tok.cursor;
    if part.len < rem {
        tok.cursor += part.len + 1;
    } else {
        tok.cursor = tok.src.len;
        tok.exhausted = true;
    }
    return part, true;
}

// Finds the 0-based index of the first delim outside double quotes, honoring \" and \\.
// Returns s.len if delim is not found.
checkfree fn find_unquoted_byte(s: const u8[:], delim: u8) -> i64 {
    var in_quotes = false;
    var escaped = false;
    for b, i in s {
        if escaped {
            escaped = false;
        } else if in_quotes && b == '\\' {
            escaped = true;
        } else if b == '"' {
            in_quotes = !in_quotes;
        } else if !in_quotes && b == delim {
            return i;
        }
    }
    return s.len;
}

// Splits s at the first occurrence of delim outside double quotes.
checkfree fn split_once_unquoted_byte(s: const u8[:], delim: u8) -> const u8[:], const u8[:], bool {
    let idx = find_unquoted_byte(s, delim);
    guard idx >= 0 && idx < s.len else {
        return s, "", false;
    }
    return s[..idx], s[idx + 1..], true;
}
