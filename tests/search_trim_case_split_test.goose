// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// RUN: goose build -O2 -o %t.exe %s
// RUN: %t.exe | %FileCheck %s

import std;
import goose_core from "..";

fn test_case() {
    assert(goose_core::ascii_to_lower('A') == 'a');
    assert(goose_core::ascii_to_lower('z') == 'z');
    assert(goose_core::ascii_to_upper('a') == 'A');
    assert(goose_core::ascii_to_upper('9') == '9');
    assert(goose_core::is_ascii_lower('k') && !goose_core::is_ascii_lower('K'));
    assert(goose_core::is_ascii_upper('K') && !goose_core::is_ascii_upper('k'));
    assert(goose_core::is_ascii_alpha('Q') && !goose_core::is_ascii_alpha('0'));
    assert(goose_core::is_ascii_digit('5') && !goose_core::is_ascii_digit('a'));
    assert(goose_core::is_ascii_alphanumeric('9') && !goose_core::is_ascii_alphanumeric('_'));
    assert(goose_core::is_ascii_hexdigit('F') && !goose_core::is_ascii_hexdigit('G'));
    assert(goose_core::is_ascii_vchar('!') && !goose_core::is_ascii_vchar(' '));
    assert(goose_core::is_ascii_printable(' ') && !goose_core::is_ascii_printable(0x7F));
    assert(goose_core::is_tchar('!') && goose_core::is_tchar('a') && !goose_core::is_tchar(':'));
    assert(goose_core::is_uri_unreserved('~') && !goose_core::is_uri_unreserved('/'));

    var mut_buf: u8[16] = [
        'H', 'e', 'L', 'l', 'O', '-', '1', '2',
        'W', 'o', 'R', 'l', 'D', '!', ' ', 'z',
    ];
    goose_core::make_ascii_lowercase(mut_buf[..]);
    assert(mut_buf[..] == "hello-12world! z");
    goose_core::make_ascii_uppercase(mut_buf[..]);
    assert(mut_buf[..] == "HELLO-12WORLD! Z");

    assert(goose_core::eq_ascii_fold("", ""));
    assert(goose_core::eq_ascii_fold("Authorization", "aUtHoRiZaTiOn"));
    assert(!goose_core::eq_ascii_fold("Authorization", "AuthorizatioN!"));
    assert(goose_core::starts_with_fold("Content-Length: 42", "content-length:"));
    assert(!goose_core::starts_with_fold("Content-Type", "content-length"));
    assert(goose_core::ends_with_fold("Example.COM", ".com"));
    assert(!goose_core::ends_with_fold("Example.ORG", ".com"));
    assert(goose_core::index_of_fold("alpha BETA gamma", "beta") == 6);
    assert(goose_core::index_of_fold("alpha BETA gamma", "delta") == -1);
    assert(goose_core::contains_fold("X-Custom-Header", "custom"));
    assert(!goose_core::contains_fold("X-Custom-Header", "missing"));

    var low_out: u8[..32] = [];
    goose_core::to_lower_ascii("Goose-Core 2026!", low_out);
    assert(low_out[..] == "goose-core 2026!");
}

fn test_search() {
    // equal_short across all length tiers (0, 1, 2, 4, 8, 16, 32, 33+)
    assert(goose_core::equal_short("", ""));
    assert(goose_core::equal_short("a", "a") && !goose_core::equal_short("a", "b"));
    assert(goose_core::equal_short("ab", "ab") && !goose_core::equal_short("ab", "ac"));
    assert(goose_core::equal_short("abcd", "abcd") && !goose_core::equal_short("abcd", "abxd"));
    assert(goose_core::equal_short("01234567", "01234567") && !goose_core::equal_short("01234567", "01234568"));
    assert(goose_core::equal_short("0123456789abcdef", "0123456789abcdef"));
    assert(!goose_core::equal_short("0123456789abcdef", "0123456789abcdeX"));
    let s33a = "0123456789abcdef0123456789abcdef!";
    let s33b = "0123456789abcdefX123456789abcdef!";
    assert(goose_core::equal_short(s33a, s33a) && !goose_core::equal_short(s33a, s33b));

    assert(goose_core::starts_with("https://example.com/a", "https://"));
    assert(!goose_core::starts_with("http://a", "https://"));
    assert(goose_core::ends_with("archive.tar.gz", ".tar.gz"));
    assert(!goose_core::ends_with("archive.tar.gz", ".zip"));

    // index_of_byte / last_index_of_byte / count_byte across 32-byte SWAR boundaries
    var buf: u8[80] = ['a'; 80];
    assert(goose_core::index_of_byte(buf[..], 'z') == -1);
    assert(!goose_core::contains_byte(buf[..], 'z'));
    for pos in 80 {
        buf[pos] = 'Z';
        assert(goose_core::index_of_byte(buf[..], 'Z') == pos);
        assert(goose_core::last_index_of_byte(buf[..], 'Z') == pos);
        assert(goose_core::contains_byte(buf[..], 'Z'));
        assert(goose_core::count_byte(buf[..], 'Z') == 1);
        buf[pos] = 'a';
    }
    buf[3] = 'x';
    buf[35] = 'x';
    buf[79] = 'x';
    assert(goose_core::index_of_byte(buf[..], 'x') == 3);
    assert(goose_core::last_index_of_byte(buf[..], 'x') == 79);
    assert(goose_core::count_byte(buf[..], 'x') == 3);

    // byteset small4 (SWAR) and table (>4 bytes)
    let line = "0123456789abcdef\tvalue;end";
    assert(goose_core::find_byteset(line, "\r\n\t;") == 16);
    assert(goose_core::rfind_byteset(line, "\r\n\t;") == 22);
    assert(goose_core::find_not_byteset("   \t\t\r\n  hello", " \t\r\n") == 9);
    assert(goose_core::rfind_not_byteset("hello   \t\t\r\n  ", " \t\r\n") == 4);
    assert(goose_core::find_byteset("abcdefg!xyz", "12345!") == 7);
    assert(goose_core::rfind_byteset("12!abcdefg!xyz", "12345!") == 10);
    assert(goose_core::find_not_byteset("1234567890abc", "0123456789") == 10);
    assert(goose_core::rfind_not_byteset("abc0123456789", "0123456789") == 2);

    // Substring find / rfind / contains: 1B, <=32B SWAR packed-pair, >32B Two-Way
    assert(goose_core::find("hello world world", "world") == 6);
    assert(goose_core::rfind("hello world world", "world") == 12);
    assert(goose_core::contains("hello world", "lo wo"));
    assert(!goose_core::contains("hello world", "missing"));

    let long_needle = "---long_boundary_needle_33_bytes---";
    let long_hay = "aaabbbccc---long_boundary_needle_33_bytes---xx---long_boundary_needle_33_bytes---zz";
    assert(goose_core::find(long_hay, long_needle) == 9);
    assert(goose_core::rfind(long_hay, long_needle) == 46);
    assert(goose_core::find(long_hay, "---nonexistent_long_needle_35_bytes---") == -1);
    assert(goose_core::rfind(long_hay, "---nonexistent_long_needle_35_bytes---") == -1);

    // Periodic >32-byte needle exercising Two-Way periodic memory path
    let per_needle = "abababababababababababababababababab";
    let per_hay = "xxxxababababababababababababababababababyyyy";
    assert(goose_core::find(per_hay, per_needle) == 4);
    assert(goose_core::rfind(per_hay, per_needle) == 4);

    // swar_find_ctl and fast_find_crlfcrlf
    assert(goose_core::swar_find_ctl("0123456789abcdef\nrest") == 16);
    assert(goose_core::swar_find_ctl("0123456789abcdef") == 16);
    assert(goose_core::fast_find_crlfcrlf("GET / HTTP/1.1\r\nHost: a\r\n\r\nbody") == 23);
    assert(goose_core::fast_find_crlfcrlf("GET / HTTP/1.1\r\nHost: a\r\n") == -1);
}

fn test_trim() {
    assert(goose_core::is_lws(' ') && goose_core::is_lws('\t') && !goose_core::is_lws('\n'));
    assert(goose_core::is_ascii_space('\r') && goose_core::is_ascii_space(0x0B) && !goose_core::is_ascii_space('x'));

    assert(goose_core::trim_lws(" \t  hello \t ") == "hello");
    assert(goose_core::trim_lws(" \t\t ") == "");
    assert(goose_core::trim_ascii_space("\r\n\t ok \x0B\x0C\n") == "ok");
    assert(goose_core::trim_byte("///path/to///", '/') == "path/to");
    assert(goose_core::trim_start_bytes("...---abc---...", ".-") == "abc---...");
    assert(goose_core::trim_end_bytes("...---abc---...", ".-") == "...---abc");

    // SWAR small4 (>16 bytes of leading/trailing cutset) and >4-byte bitset path
    let wide = "                \t\t\r\nhello-swar-trim\r\n\t\t                ";
    assert(goose_core::trim_bytes(wide, " \t\r\n") == "hello-swar-trim");
    assert(goose_core::trim_bytes("        \t\t\t\t", " \t\r\n") == "");
    assert(goose_core::trim_bytes("12345hello67890", "0123456789") == "hello");
}

fn test_split() {
    let p_h, p_s, p_t = goose_core::partition_byte("host:8080", ':');
    assert(p_h == "host" && p_s == ":" && p_t == "8080");
    let k1, v1, ok1 = goose_core::split_once_byte("key=val=2", '=');
    assert(ok1 && k1 == "key" && v1 == "val=2");
    let k2, v2, ok2 = goose_core::rsplit_once_byte("a/b/c", '/');
    assert(ok2 && k2 == "a/b" && v2 == "c");
    let s1, s2, oks = goose_core::split_once("foo::bar::baz", "::");
    assert(oks && s1 == "foo" && s2 == "bar::baz");

    var rep: u8[9] = ['/', '/', 'a', '/', '/', '/', 'b', '/', '/'];
    let n_rep = goose_core::collapse_repeats_in_place(rep[..], '/');
    assert(n_rep == 5 && rep[..5] == "/a/b/");

    let sp1, ok_sp1 = goose_core::strip_prefix("https://example.com", "https://");
    assert(ok_sp1 && sp1 == "example.com");
    let ss1, ok_ss1 = goose_core::strip_suffix("example.com.", ".");
    assert(ok_ss1 && ss1 == "example.com");
    let sp2, ok_sp2 = goose_core::strip_prefix_fold("Bearer tok", "bearer ");
    assert(ok_sp2 && sp2 == "tok");
    let ss2, ok_ss2 = goose_core::strip_suffix_fold("Example.COM", ".com");
    assert(ok_ss2 && ss2 == "Example");

    var tok = goose_core::make_byte_tokenizer("a,b,,", ',');
    let pk0, ok_pk0 = goose_core::token_peek(tok);
    assert(ok_pk0 && pk0 == "a");
    let t0, ok_t0 = goose_core::token_next(tok);
    assert(ok_t0 && t0 == "a" && goose_core::token_rest(tok) == "b,,");
    let t1, ok_t1 = goose_core::token_next(tok);
    let t2, ok_t2 = goose_core::token_next(tok);
    let t3, ok_t3 = goose_core::token_next(tok);
    let _, ok_t4 = goose_core::token_next(tok);
    assert(ok_t1 && t1 == "b" && ok_t2 && t2 == "" && ok_t3 && t3 == "" && !ok_t4);

    let uq_h, uq_t, ok_uq = goose_core::split_once_unquoted_byte("a=\"x;\\\"y\";b=1", ';');
    assert(ok_uq && uq_h == "a=\"x;\\\"y\"" && uq_t == "b=1");
}

fn test_simd_search_and_case_boundaries() {
    let lens: i64[16] = [0, 1, 15, 16, 17, 31, 32, 33, 63, 64, 65, 79, 80, 81, 128, 256];
    var lo: u8[256] = [0; 256];
    var up: u8[256] = [0; 256];
    for i in 256 {
        let b = ('a' + ((i % 26) as! u8));
        lo[i] = b;
        up[i] = b - 32;
    }
    for n in lens {
        assert(goose_core::eq_ascii_fold(lo[..n], up[..n]));
    }
    // Single mismatch at every lane offset (0..95)
    for pos in 96 {
        let orig = up[pos];
        up[pos] = '!';
        assert(!goose_core::eq_ascii_fold(lo[..96], up[..96]));
        up[pos] = orig;
    }

    // index_of_byte and find_byteset/find_not_byteset at every lane offset 0..95
    var buf: u8[96] = ['x'; 96];
    assert(goose_core::index_of_byte(buf[..], 'Z') == -1);
    assert(goose_core::find_byteset(buf[..], "Z\r\n\t") == -1);
    assert(goose_core::find_not_byteset(buf[..], "xyzw") == -1);
    for pos in 96 {
        buf[pos] = 'Z';
        assert(goose_core::index_of_byte(buf[..], 'Z') == pos);
        assert(goose_core::find_byteset(buf[..], "\rZ\n\t") == pos);
        assert(goose_core::find_not_byteset(buf[..], "xyzw") == pos);
        buf[pos] = 'x';
    }

    // count_byte across multiple 255-block (8160B) SIMD accumulator batches
    var big: u8[>..] = [];
    big.resize(9000, 'A');
    assert(goose_core::count_byte(big[..], 'A') == 9000);
    assert(goose_core::count_byte(big[..], 'B') == 0);
    big[0] = 'B';
    big[8159] = 'B';
    big[8160] = 'B';
    big[8999] = 'B';
    assert(goose_core::count_byte(big[..], 'B') == 4);
    assert(goose_core::count_byte(big[..], 'A') == 8996);
}

fn main() {
    test_case();
    test_search();
    test_trim();
    test_split();
    test_simd_search_and_case_boundaries();
    // CHECK: search_trim_case_split_ok=true
    print("search_trim_case_split_ok=true");
}
