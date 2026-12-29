# Example: live search from the CLI

```bash
moon build --target native cmd/main
export KEENABLE_API_KEY=keen_...   # optional; keyless public tier without it
./_build/native/debug/build/cmd/main/main.exe search MoonBit programming language -n 3
```

The CLI sends a real HTTPS POST to `https://api.keenable.ai/v1/search`
(or `/v1/search/public` without a key), parses the live JSON response
with the standard-library parser, and prints numbered results
(title / URL / snippet). See README for captured real output.

Library form:

```moonbit nocheck
///|
async fn demo() -> Unit {
  let client = @keenable.Client::public("my-app")
  match client.search("MoonBit language", max_results=5) {
    Ok(results) => println(@keenable.format_results(results))
    Err(e) => println("error: " + e.message())
  }
}
```
