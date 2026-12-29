///|
test "keyed client urls" {
  let c = @moonbit-keenable.Client::new("keen_test", "app")
  assert_eq(c.search_url(), "https://api.keenable.ai/v1/search")
  assert_eq(c.fetch_url(), "https://api.keenable.ai/v1/fetch")
  assert_true(c.is_keyed())
}

///|
test "public client urls" {
  let c = @moonbit-keenable.Client::public("my-app")
  assert_eq(c.search_url(), "https://api.keenable.ai/v1/search/public")
  assert_eq(c.fetch_url(), "https://api.keenable.ai/v1/fetch/public")
  assert_true(!c.is_keyed())
}

///|
test "search body clamps and escapes" {
  assert_eq(
    @moonbit-keenable.search_body("a \"b\"", 0),
    "{\"query\":\"a \\\"b\\\"\",\"max_results\":1}",
  )
  assert_eq(
    @moonbit-keenable.search_body("x", 999),
    "{\"query\":\"x\",\"max_results\":50}",
  )
}

///|
test "fetch body" {
  assert_eq(
    @moonbit-keenable.fetch_body(["https://a.com", "https://b.com"]),
    "{\"urls\":[\"https://a.com\",\"https://b.com\"]}",
  )
}

///|
test "parse result" {
  let r = @moonbit-keenable.parse_result(
    "{\"title\":\"T\",\"url\":\"https://x\",\"snippet\":\"S\"}",
  )
  assert_eq(r.title, "T")
  assert_eq(r.url, "https://x")
  assert_eq(r.snippet, "S")
  assert_eq(r.summary(), "- T\n  https://x")
}

///|
test "parse result with null title does not leak next field" {
  let r = @moonbit-keenable.parse_result(
    "{\"title\":null,\"url\":\"https://x\",\"snippet\":\"S\"}",
  )
  assert_eq(r.title, "")
  assert_eq(r.url, "https://x")
  assert_eq(r.snippet, "S")
}

///|
test "parse result missing and non-string fields" {
  let r = @moonbit-keenable.parse_result(
    "{\"url\":\"https://x\",\"snippet\":42,\"extra\":true}",
  )
  assert_eq(r.title, "")
  assert_eq(r.url, "https://x")
  assert_eq(r.snippet, "")
}

///|
test "parse result escapes and unicode" {
  let r = @moonbit-keenable.parse_result(
    "{\"title\":\"a \\\"b\\\" \\u4e2d\\nline\",\"url\":\"https://x/?a=1&b=2\",\"snippet\":\"tab\\there\"}",
  )
  assert_eq(r.title, "a \"b\" \u4e2d\nline")
  assert_eq(r.snippet, "tab\there")
}

///|
test "parse result nested extra fields ignored" {
  let r = @moonbit-keenable.parse_result(
    "{\"meta\":{\"title\":\"inner\",\"tags\":[\"a\",\"b\"]},\"title\":\"outer\",\"url\":\"https://x\",\"snippet\":\"S\"}",
  )
  assert_eq(r.title, "outer")
  assert_eq(r.url, "https://x")
}

///|
test "extract field null missing and invalid" {
  assert_eq(
    @moonbit-keenable.extract_field("{\"title\":null,\"url\":\"u\"}", "title"),
    "",
  )
  assert_eq(@moonbit-keenable.extract_field("{\"url\":\"u\"}", "title"), "")
  assert_eq(@moonbit-keenable.extract_field("not json", "title"), "")
  assert_eq(
    @moonbit-keenable.extract_field("{\"n\":3.14,\"b\":false}", "n"),
    "",
  )
}

///|
test "parse results envelope and bare array" {
  let rs = @moonbit-keenable.parse_results(
    "{\"results\":[{\"title\":\"A\",\"url\":\"https://a\",\"snippet\":\"sa\"},{\"title\":null,\"url\":\"https://b\",\"snippet\":null}]}",
  )
  assert_eq(rs.length(), 2)
  assert_eq(rs[0].title, "A")
  assert_eq(rs[1].title, "")
  assert_eq(rs[1].url, "https://b")
  assert_eq(rs[1].snippet, "")
  let bare = @moonbit-keenable.parse_results(
    "[{\"title\":\"C\",\"url\":\"https://c\",\"snippet\":\"sc\"}]",
  )
  assert_eq(bare.length(), 1)
  assert_eq(bare[0].title, "C")
}

///|
test "parse results empty and malformed" {
  assert_eq(@moonbit-keenable.parse_results("{\"results\":[]}").length(), 0)
  assert_eq(@moonbit-keenable.parse_results("{}").length(), 0)
  assert_eq(@moonbit-keenable.parse_results("").length(), 0)
  assert_eq(@moonbit-keenable.parse_results("{oops").length(), 0)
}

///|
test "decode search response ok" {
  match
    @moonbit-keenable.decode_search_response(
      200, "{\"results\":[{\"title\":\"A\",\"url\":\"https://a\",\"snippet\":\"sa\"}]}",
    ) {
    Ok(rs) => {
      assert_eq(rs.length(), 1)
      assert_eq(rs[0].title, "A")
    }
    Err(_) => fail("expected Ok")
  }
}

///|
test "decode search response http error" {
  match @moonbit-keenable.decode_search_response(401, "{\"error\":\"x\"}") {
    Ok(_) => fail("expected Err")
    Err(e) =>
      assert_eq(
        e.message(),
        "Keenable API returned HTTP 401: {\"error\":\"x\"}",
      )
  }
}

///|
test "decode search response invalid bodies" {
  for body in ["not json", "{}", "{\"results\":42}", "42"] {
    match @moonbit-keenable.decode_search_response(200, body) {
      Ok(_) => fail("expected Err for: " + body)
      Err(@moonbit-keenable.KeenableError::InvalidResponse(_)) => ()
      Err(_) => fail("expected InvalidResponse for: " + body)
    }
  }
}

///|
test "decode fetch response" {
  match @moonbit-keenable.decode_fetch_response(200, "{\"results\":[]}") {
    Ok(body) => assert_eq(body, "{\"results\":[]}")
    Err(_) => fail("expected Ok")
  }
  match @moonbit-keenable.decode_fetch_response(500, "boom") {
    Ok(_) => fail("expected Err")
    Err(e) =>
      assert_true(e.message().has_prefix("Keenable API returned HTTP 500"))
  }
  match @moonbit-keenable.decode_fetch_response(200, "<html>") {
    Ok(_) => fail("expected Err")
    Err(@moonbit-keenable.KeenableError::InvalidResponse(_)) => ()
    Err(_) => fail("expected InvalidResponse")
  }
}

///|
test "format results" {
  assert_eq(@moonbit-keenable.format_results([]), "No results.")
  let rs = @moonbit-keenable.parse_results(
    "{\"results\":[{\"title\":\"A\",\"url\":\"https://a\",\"snippet\":\"sa\"},{\"title\":\"B\",\"url\":\"https://b\",\"snippet\":\"\"}]}",
  )
  assert_eq(
    @moonbit-keenable.format_results(rs),
    "1. A\n   https://a\n   sa\n2. B\n   https://b\n",
  )
}

///|
test "error messages" {
  assert_eq(
    @moonbit-keenable.KeenableError::Transport("dns").message(),
    "network error: dns",
  )
  assert_eq(
    @moonbit-keenable.KeenableError::InvalidInput("empty").message(),
    "invalid input: empty",
  )
}

///|
test "with proxy keeps client settings" {
  let c = @moonbit-keenable.Client::new("keen_test", "app").with_proxy(
    "http://127.0.0.1:3128",
    username="u",
    password="p",
  )
  assert_true(c.is_keyed())
  assert_eq(c.search_url(), "https://api.keenable.ai/v1/search")
}
