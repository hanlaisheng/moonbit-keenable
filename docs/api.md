# API reference

- `Client::new(api_key, app_title)` keyed client
- `Client::public(app_title)` keyless public tier
- `client.search_url()` / `client.fetch_url()` endpoint selection
- `client.headers()` auth + content-type headers
- `search_body(query, max_results)` JSON body, max_results clamped 1..50
- `fetch_body(urls)` JSON body
- `extract_field(json, field)` string field extraction with escapes
- `parse_result(fragment)` -> `SearchResult { title, url, snippet }`
- `result.summary()` one-line display
