# API reference

- `Client::new(api_key, app_title)` keyed client
- `Client::public(app_title)` keyless public tier
- `client.search_url()` / `client.fetch_url()` endpoint selection
- `client.headers()` auth + content-type headers
- `search_body(query, max_results)` JSON body, max_results clamped 1..50
- `fetch_body(urls)` JSON body
- `extract_field(json, field)` string field via real JSON parser (`moonbitlang/core/json`); null/missing/non-string -> ""
- `parse_result(fragment)` -> `SearchResult { title, url, snippet }`; null or missing fields -> "", escapes/unicode decoded, nested extras ignored
- `parse_results(response)` -> `Array[SearchResult]`; accepts `{"results":[...]}` envelope or bare array, malformed/empty -> `[]`
- `result.summary()` one-line display
