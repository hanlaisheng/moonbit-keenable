# API reference

## Live calls (native / JS, `transport.mbt`)

- `client.search(query, max_results~=5)` -> `Result[Array[SearchResult], KeenableError]`
  Real HTTPS POST to `/v1/search` or `/v1/search/public`.
- `client.fetch(urls)` -> `Result[String, KeenableError]`
  Real HTTPS POST to `/v1/fetch` or `/v1/fetch/public`; returns JSON body.
- `client.with_proxy(url, username~=..., password~=...)` HTTP CONNECT proxy.

## Errors (`KeenableError`)

- `Transport(detail)` network failure (DNS/TLS/connection)
- `HttpStatus(code, body)` non-2xx API response
- `InvalidResponse(detail)` 2xx body is not valid Keenable JSON
- `InvalidInput(detail)` empty query / no URLs; nothing sent
- `error.message()` human-readable rendering

## Pure helpers (`keenable.mbt`, all targets)

- `Client::new(api_key, app_title)` keyed client
- `Client::public(app_title)` keyless public tier
- `client.search_url()` / `client.fetch_url()` endpoint selection
- `client.headers()` auth + content-type headers
- `search_body(query, max_results)` JSON body, max_results clamped 1..50
- `fetch_body(urls)` JSON body
- `extract_field(json, field)` string field via real JSON parser; null/missing/non-string -> ""
- `parse_result(fragment)` -> `SearchResult { title, url, snippet }`
- `parse_results(response)` -> `Array[SearchResult]`; envelope or bare array
- `decode_search_response(status, body)` / `decode_fetch_response(status, body)`
  status-aware decoding into typed errors
- `format_results(results)` numbered terminal rendering, snippet truncated to 300 chars
- `result.summary()` one-line display

## Local intelligence layer (pure MoonBit, no network)

### Tokenizer (`tokenizer.mbt`)
- `tokenize(text, keep_stopwords~=false)` EN words lowercased; CJK unigrams + bigrams; bilingual stopwords dropped
- `is_stopword(token)`, `term_frequencies(tokens)`, `unique_tokens(tokens)`

### BM25 ranking (`rank.mbt`)
- `bm25_scores(query, docs, k1~=1.5, b~=0.75)` scores aligned with input; title terms counted twice
- `bm25_idf(doc_count, doc_freq)` smoothed IDF, floored at 0.01
- `rerank(query, docs)` -> `Array[ScoredResult]`, best first, stable
- `format_scored(scored)` rendering with `[score]`; `format_score(score)`

### Deduplication (`dedup.mbt`)
- `normalize_url(url)` lowercase scheme/host, fragment + tracking params dropped
- `shingles(text)`, `jaccard(a, b)`, `result_similarity(a, b)`
- `dedup_scored(scored, threshold~=0.6)` keeps highest-ranked copy
- `dedup(docs, threshold~=0.6)` plain-results variant

### HTML extraction (`extract.mbt`)
- `extract_text(html)` readable Markdown-ish main content; boilerplate removed
- `decode_entities(text)`, `decode_entity(body)` named/numeric/hex entities

### Summarization (`summarize.mbt`)
- `split_sentences(text)` 中/EN terminators + newlines
- `sentence_scores(sentences)` TF-IDF + position prior
- `summarize(text, max_sentences~=3)` extractive, original order
