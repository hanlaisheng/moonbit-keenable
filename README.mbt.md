# moonbit-keenable

A real MoonBit client for the [Keenable](https://keenable.ai) AI search and
page-fetch API: it sends live HTTPS requests, parses the live JSON
responses, and ships a working command-line tool. Keenable gives AI
agents web search and page-content fetching; this package brings it to
MoonBit programs natively.

## Features

- **Live search** — `Client::search(query, max_results~)` performs a real
  HTTPS POST to `/v1/search` (keyed) or `/v1/search/public` (keyless)
  via `moonbitlang/core/async/http` and returns parsed `SearchResult`s
- **Live fetch** — `Client::fetch(urls)` POSTs to `/v1/fetch[/public]`
  and returns the page-content JSON
- **Typed errors** — every failure is a `KeenableError`:
  `Transport` (DNS/TLS/connection), `HttpStatus(code, body)`,
  `InvalidResponse`, `InvalidInput`; no raw exceptions escape
- **Keyed + keyless tiers** — `X-API-Key` header, or public tier
  identified by `X-Keenable-Title`
- **HTTP proxy support** — `Client::with_proxy(url, username~, password~)`
  (CONNECT tunnel with optional Basic auth); the CLI honors
  `HTTPS_PROXY` / `https_proxy`
- **Robust parsing** — responses decoded with the standard-library JSON
  parser; null/missing/non-string fields become `""`, escapes and
  unicode are decoded, malformed bodies are rejected as errors
- **CLI included** — `cmd/main` is a usable search/fetch tool

## CLI

```bash
moon build --target native cmd/main
export KEENABLE_API_KEY=keen_...   # optional; keyless public tier without it

./_build/native/debug/build/cmd/main/main.exe search MoonBit programming language -n 3
./_build/native/debug/build/cmd/main/main.exe fetch https://www.moonbitlang.com
```

Real output of the search command above (live Keenable API, 2026-12-29):

```text
1. About us | MoonBit
   https://moonbitlang.com/about-us
   MoonBit is a general-purpose programming language and toolchain designed for high performance and resource efficiency, optimized for WebAssembly (Wasm). It is developed by a young and passionate team led by Zhang Hongbo. One of the motivations behind MoonBit’s creation was Zhang’s belief that existi...
2. MoonBit
   https://moonbitlang.com/
   MoonBit bridges high-level productivity and low-level performance. Compared with TypeScript, ahead-of-time compilation eliminates JavaScript runtime overhead. Compared with Rust, programs remain easier to read and reason about while still delivering near-native performance.

MoonBit is a programming...
3. MoonBit Language
   https://docs.moonbitlang.com/en/latest/_downloads/78d8998d78e60fd7b1b2f4c9bb2819fb/summary.md
   MoonBit is an AI native programming language toolchain for cloud and edge computing. It targets `wasm`, `wasm-gc`, `js`, and `native`, and works well for mixed-backend projects in one module.

**Main advantages**
- Generate significantly smaller WASM output than any existing solutions.
- Much faster...
```

Invalid key handling (real response, exit code 1):

```text
$ KEENABLE_API_KEY=invalid ./main.exe search test -n 1
error: Keenable API returned HTTP 401: {"error":"Authentication failed","message":"Invalid API key", ...}
```

## Library usage

```moonbit nocheck
///|
async fn demo() -> Unit {
  let client = @keenable.Client::new("keen_...", "my-app")
  // or keyless: @keenable.Client::public("my-app")
  match client.search("MoonBit language", max_results=5) {
    Ok(results) => println(@keenable.format_results(results))
    Err(e) => println("error: " + e.message())
  }
}
```

## Architecture

- `keenable.mbt` — target-agnostic core: client config, endpoint/header/
  body construction, JSON response parsing, response decoding with
  typed errors, result formatting
- `transport.mbt` — native/JS transport on `moonbitlang/core/async/http`:
  real HTTPS POSTs, proxy tunneling, exception-to-error mapping
- `cmd/main/main.mbt` — CLI: argument parsing, `KEENABLE_API_KEY` /
  `KEENABLE_TITLE` / `HTTPS_PROXY` environment handling

## Develop

```bash
moon test            # 19 tests: parsing, decoding, errors, formatting
moon build --target native cmd/main
```

## License

Apache-2.0
