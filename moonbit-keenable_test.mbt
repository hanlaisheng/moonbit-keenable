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
