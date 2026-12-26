# moonbit-keenable

MoonBit client library for the [Keenable](https://keenable.ai) AI search and
fetch API. Keenable gives AI agents web search and page-content fetching;
this package brings it to MoonBit programs.

## Features

- Keyed client (`X-API-Key`) and keyless public tier (`X-Keenable-Title`)
- Search and fetch endpoint + header construction
- JSON request body builders with escaping and result-count clamping
- Dependency-free response field extraction and result parsing
- Transport-agnostic: bring any HTTP client (wasm / native / JS)

## Usage

```moonbit nocheck
///|
let client = @keenable.Client::new("keen_...", "my-app")
// POST client.search_url() with client.headers()
// body: @keenable.search_body("MoonBit language", 5)
```

Keyless:

```moonbit nocheck
///|
let client = @keenable.Client::public("my-app")
```

## Develop

```bash
moon test
moon run cmd/main
```

## License

Apache-2.0
