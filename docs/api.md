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
