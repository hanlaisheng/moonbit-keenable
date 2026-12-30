# moonbit-keenable

A **MoonBit-native retrieval intelligence library** with a
[Keenable](https://keenable.ai) data-source adapter.

The core of this package is local algorithm code written in MoonBit —
tokenization, BM25 relevance ranking, near-duplicate detection, HTML
main-content extraction, and TF-IDF extractive summarization. It runs
on any documents (search results, fetched pages, local files) with no
network and no API key. Keenable is one pluggable source of candidate
documents; the relevance judgement, deduplication, extraction and
summarization happen locally in MoonBit.

## Architecture

```
                ┌────────────────────────────────────────────┐
  query ──────► │  Keenable adapter (transport.mbt)          │
                │  live HTTPS search / fetch, typed errors   │
                └──────────────────┬─────────────────────────┘
                                   │ candidate documents
                ┌──────────────────▼─────────────────────────┐
                │  Local intelligence layer (pure MoonBit)   │
                │                                            │
                │  tokenizer.mbt  EN words + CJK uni/bigrams │
                │  rank.mbt       BM25 reranking (k1,b,IDF)  │
                │  dedup.mbt      shingle Jaccard dedup      │
                │  extract.mbt    HTML → readable Markdown   │
                │  summarize.mbt  TF-IDF extractive summary  │
                └──────────────────┬─────────────────────────┘
                                   ▼
                     ranked, deduplicated, summarized
```

| Module | What it does | Depends on network? |
| --- | --- | --- |
| `tokenizer.mbt` | English word tokens (lowercased), Chinese unigrams + bigrams, bilingual stopwords, term frequencies | No |
| `rank.mbt` | Okapi BM25 scoring (k1=1.5, b=0.75, smoothed IDF, title terms ×2), stable reranking with scores | No |
| `dedup.mbt` | URL normalization (tracking params stripped) + token-shingle Jaccard near-duplicate removal | No |
| `extract.mbt` | Hand-written HTML scanner: drops script/style/nav/header/footer, headings → Markdown, entity decoding | No |
| `summarize.mbt` | Sentence splitting (中/EN), TF-IDF sentence scoring + position prior, top-N in original order | No |
| `keenable.mbt` | Request/response model, stdlib-JSON decoding, typed `KeenableError` | No |
| `transport.mbt` | Live HTTPS POST to Keenable `/v1/search[/public]`, `/v1/fetch[/public]`, proxy support | Yes |

## Local intelligence, no key required

```bash
# Extract readable content from a local HTML file (offline)
keenable extract page.html

# Summarize a local file with local TF-IDF (offline)
keenable summarize article.html -n 2

# Search, then rerank + dedup locally with BM25
keenable search MoonBit programming language -n 5 --rerank
```

Real output (local file, no API key, no network):

```text
$ keenable extract demo.html
# 郑州交通枢纽建设提速
郑州是全国重要的交通枢纽，米字形高铁网已经成型。郑州东站日均发送旅客超过十万人次，枢纽地位持续提升。
地铁网络方面，郑州地铁运营里程不断增长，换乘站数量增加。市民乘坐地铁出行更加方便，通勤时间明显缩短。
...

$ keenable summarize demo.html -n 2
郑州东站日均发送旅客超过十万人次，枢纽地位持续提升。 郑州航空港实验区吸引了大量物流企业入驻，带动区域经济增长。
```

Real output (keyless public search + local BM25 rerank/dedup; the
`[score]` column is computed locally in MoonBit):

```text
$ keenable search MoonBit programming language -n 5 --rerank
1. [0.943] MoonBit
   https://moonbitlang.com/
   MoonBit bridges high-level productivity and low-level performance...
2. [0.869] About us | MoonBit
   https://moonbitlang.com/about-us
   MoonBit is a general-purpose programming language and toolchain...
3. [0.697] MoonBit Language
   https://docs.moonbitlang.com/...
```

## Library usage

```moonbit nocheck
// Local ranking over any documents, no network involved:
let ranked = @keenable.dedup_scored(@keenable.rerank(query, results))
println(@keenable.format_scored(ranked))

// Local extraction + summary of an HTML string:
let text = @keenable.extract_text(html)
let summary = @keenable.summarize(text, max_sentences=3)

// Keenable as a document source (keyed or keyless):
let client = @keenable.Client::new(api_key, "my-app")
  // or keyless: @keenable.Client::public("my-app")
let results = client.search("MoonBit", max_results=5)
```

## Algorithms

- **Tokenizer** — ASCII letter/digit runs lowercased; CJK characters
  emitted as unigrams plus adjacent bigrams (a practical approximation
  of Chinese segmentation for scoring); bilingual stopword list.
- **BM25** — `score = Σ IDF(t) · tf·(k1+1) / (tf + k1·(1-b+b·dl/avgdl))`
  with `IDF = ln(1 + (N-df+0.5)/(df+0.5))` floored at 0.01; title terms
  counted twice; stable ordering for equal scores.
- **Dedup** — adjacent-token shingles over title+snippet, Jaccard
  similarity ≥ 0.6 (configurable) merges; identical normalized URLs
  (tracking parameters removed) always merge; highest-ranked copy wins.
- **Extraction** — single-pass HTML scanner with a boilerplate-tag
  stack (script/style/nav/header/footer/aside/form/head), quote-aware
  attribute skipping, comment handling, named/numeric/hex entity
  decoding, Markdown headings and list items.
- **Summary** — sentences split on 。！？.!? and newlines; each scored by
  length-normalized TF-IDF sum times a decaying position prior
  `1 + 0.5/(1+i)`; top N emitted in original order.

## Keenable adapter

- **Live search/fetch** — real HTTPS POSTs via
  `moonbitlang/core/async/http`; keyed (`X-API-Key`) or keyless public
  tier (`X-Keenable-Title`); HTTP CONNECT proxy with optional Basic auth
- **Typed errors** — `Transport` / `HttpStatus(code, body)` /
  `InvalidResponse` / `InvalidInput`; no raw exceptions escape
- **Robust parsing** — standard-library JSON parser; null/missing/
  non-string fields become `""`; malformed bodies are errors

The API key is read from the `KEENABLE_API_KEY` environment variable by
the CLI and is never hard-coded.

## CLI

```bash
keenable search <query...> [-n <count>] [--rerank]
keenable fetch <url> [url...]
keenable extract <file.html>
keenable summarize <file|url> [-n <sentences>]
```

## Tests

34 unit tests cover tokenization (EN/CJK/mixed), BM25 ordering
(English and Chinese queries), IDF monotonicity, URL/text dedup,
Jaccard bounds, HTML extraction and entity decoding, sentence
splitting and summarization, plus the Keenable request/response layer:

```bash
moon test --target native
# Total tests: 34, passed: 34, failed: 0.
```

## License

Apache-2.0
