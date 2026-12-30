///|
test "tokenizer: english words lowercased, stopwords dropped" {
  let tokens = @moonbit-keenable.tokenize("The MoonBit Language is Fast")
  assert_eq(tokens, ["moonbit", "language", "fast"])
}

///|
test "tokenizer: chinese unigrams and bigrams" {
  let tokens = @moonbit-keenable.tokenize("郑州天气")
  assert_true(tokens.contains("郑"))
  assert_true(tokens.contains("郑州"))
  assert_true(tokens.contains("天气"))
}

///|
test "tokenizer: mixed text and digits" {
  let tokens = @moonbit-keenable.tokenize("BM25 算法 k1=1.5")
  assert_true(tokens.contains("bm25"))
  assert_true(tokens.contains("算法"))
}

///|
test "term frequencies" {
  let freq = @moonbit-keenable.term_frequencies(["a", "b", "a"])
  assert_eq(freq.get("a"), Some(2))
  assert_eq(freq.get("b"), Some(1))
}

///|
test "bm25: relevant doc outranks irrelevant" {
  let docs : Array[@moonbit-keenable.SearchResult] = [
    @moonbit-keenable.parse_result(
      "{\"title\": \"Cooking recipes for dinner\", \"url\": \"https://example.com/food\", \"snippet\": \"Easy dinner recipes with chicken and rice for families.\"}",
    ),
    @moonbit-keenable.parse_result(
      "{\"title\": \"MoonBit programming language\", \"url\": \"https://example.com/moonbit\", \"snippet\": \"MoonBit is a programming language for cloud and edge.\"}",
    ),
    @moonbit-keenable.parse_result(
      "{\"title\": \"Weather forecast\", \"url\": \"https://example.com/weather\", \"snippet\": \"Sunny skies and warm temperatures this weekend.\"}",
    ),
  ]
  let ranked = @moonbit-keenable.rerank("MoonBit programming language", docs)
  assert_eq(ranked[0].result.url, "https://example.com/moonbit")
  assert_true(ranked[0].score > ranked[1].score)
  assert_true(ranked[2].score == 0.0)
}

///|
test "bm25: chinese query matches chinese doc" {
  let docs : Array[@moonbit-keenable.SearchResult] = [
    @moonbit-keenable.parse_result(
      "{\"title\": \"上海美食指南\", \"url\": \"https://example.com/sh\", \"snippet\": \"上海小笼包和生煎推荐。\"}",
    ),
    @moonbit-keenable.parse_result(
      "{\"title\": \"郑州天气\", \"url\": \"https://example.com/zz\", \"snippet\": \"郑州今天晴天，气温二十度。\"}",
    ),
  ]
  let ranked = @moonbit-keenable.rerank("郑州天气", docs)
  assert_eq(ranked[0].result.url, "https://example.com/zz")
}

///|
test "bm25 idf: rare term weighs more" {
  assert_true(
    @moonbit-keenable.bm25_idf(100, 1) > @moonbit-keenable.bm25_idf(100, 50),
  )
}

///|
test "@moonbit-keenable.dedup: same url with tracking params merges" {
  let docs : Array[@moonbit-keenable.SearchResult] = [
    @moonbit-keenable.parse_result(
      "{\"title\": \"MoonBit released\", \"url\": \"https://Example.com/news/?utm_source=x\", \"snippet\": \"MoonBit 1.0 released today.\"}",
    ),
    @moonbit-keenable.parse_result(
      "{\"title\": \"MoonBit released\", \"url\": \"https://example.com/news\", \"snippet\": \"MoonBit 1.0 released today.\"}",
    ),
    @moonbit-keenable.parse_result(
      "{\"title\": \"Other story\", \"url\": \"https://example.com/other\", \"snippet\": \"Something else entirely happened.\"}",
    ),
  ]
  let kept = @moonbit-keenable.dedup(docs)
  assert_eq(kept.length(), 2)
}

///|
test "@moonbit-keenable.dedup: near-duplicate text merges, distinct kept" {
  let docs : Array[@moonbit-keenable.SearchResult] = [
    @moonbit-keenable.parse_result(
      "{\"title\": \"郑州地铁新线开通\", \"url\": \"https://a.example.com/1\", \"snippet\": \"郑州地铁新线路今日正式开通运营，市民出行更方便。\"}",
    ),
    @moonbit-keenable.parse_result(
      "{\"title\": \"郑州地铁新线开通\", \"url\": \"https://b.example.com/2\", \"snippet\": \"郑州地铁新线路今日正式开通运营，市民出行更方便。\"}",
    ),
    @moonbit-keenable.parse_result(
      "{\"title\": \"河南小麦丰收\", \"url\": \"https://c.example.com/3\", \"snippet\": \"今年河南小麦产量再创新高，农民增收。\"}",
    ),
  ]
  assert_eq(@moonbit-keenable.dedup(docs).length(), 2)
}

///|
test "@moonbit-keenable.jaccard bounds" {
  let a = @moonbit-keenable.shingles("moonbit language fast")
  assert_true(@moonbit-keenable.jaccard(a, a) == 1.0)
  let b = @moonbit-keenable.shingles("cooking dinner chicken")
  assert_true(@moonbit-keenable.jaccard(a, b) == 0.0)
}

///|
test "extract: boilerplate dropped, headings kept" {
  let html = "<html><head><title>T</title><style>.x{}</style></head>" +
    "<body><nav>Home About</nav><script>alert(1)</script>" +
    "<h1>MoonBit 发布</h1><p>第一段 &amp; 内容。</p>" +
    "<ul><li>要点一</li><li>要点二</li></ul>" +
    "<footer>版权所有</footer></body></html>"
  let text = @moonbit-keenable.extract_text(html)
  assert_true(text.contains("# MoonBit 发布"))
  assert_true(text.contains("第一段 & 内容。"))
  assert_true(text.contains("- 要点一"))
  assert_true(!text.contains("Home About"))
  assert_true(!text.contains("alert"))
  assert_true(!text.contains("版权所有"))
}

///|
test "extract: entities decoded" {
  assert_eq(
    @moonbit-keenable.decode_entities("a &lt;b&gt; &#39;c&#39; &#x4E2D;"),
    "a <b> 'c' 中",
  )
}

///|
test "@moonbit-keenable.summarize: picks topical sentences, original order" {
  let text = "MoonBit is a programming language designed for cloud computing. " +
    "The weather today is sunny and warm outside. " +
    "MoonBit compiles to WebAssembly and native code quickly. " +
    "I had noodles for lunch yesterday noon. " +
    "Developers use MoonBit language tools for fast builds."
  let summary = @moonbit-keenable.summarize(text, max_sentences=2)
  assert_true(summary.contains("MoonBit"))
  assert_true(!summary.contains("noodles"))
}

///|
test "@moonbit-keenable.summarize: chinese text" {
  let text = "郑州是河南省会，交通枢纽地位重要。" +
    "今天天气晴朗适合出行游玩。" +
    "郑州地铁网络不断扩展，市民出行方便。" +
    "小猫在院子里晒太阳睡觉。"
  let summary = @moonbit-keenable.summarize(text, max_sentences=2)
  assert_true(summary.contains("郑州"))
  assert_true(!summary.contains("小猫"))
}

///|
test "split sentences chinese and english" {
  let s = @moonbit-keenable.split_sentences(
    "第一句。第二句！Third sentence here.",
  )
  assert_eq(s.length(), 3)
}
