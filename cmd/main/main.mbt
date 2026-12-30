///|
/// moonbit-keenable CLI: real web search and page fetch through
/// the Keenable API, implemented in MoonBit.
///
/// Usage:
///   keenable search <query...> [-n <count>] [--rerank]
///   keenable fetch <url> [url...]
///   keenable extract <file.html>          (local, no network)
///   keenable summarize <file|url> [-n <sentences>]
///
/// --rerank, extract and summarize run the local MoonBit
/// intelligence layer (tokenizer / BM25 / dedup / extraction /
/// TF-IDF summary); extract and summarize on a local file need
/// no API key and no network at all.
///
/// Set KEENABLE_API_KEY for the keyed tier; without it the
/// keyless public tier is used (identified by KEENABLE_TITLE,
/// default "moonbit-keenable-cli").

///|
fn usage() -> String {
  "usage:\n" +
  "  keenable search <query...> [-n <count>] [--rerank]\n" +
  "  keenable fetch <url> [url...]\n" +
  "  keenable extract <file.html>     local HTML extraction\n" +
  "  keenable summarize <file|url> [-n <sentences>]\n" +
  "\n" +
  "environment:\n" +
  "  KEENABLE_API_KEY  API key for the keyed tier (optional;\n" +
  "                    keyless public tier is used without it)\n" +
  "  KEENABLE_TITLE    app title for the public tier\n"
}

///|
fn make_client() -> @keenable.Client {
  let title = @env.get_env_var("KEENABLE_TITLE").unwrap_or(
    "moonbit-keenable-cli",
  )
  let client = match @env.get_env_var("KEENABLE_API_KEY") {
    Some(key) if key.trim() != "" =>
      @keenable.Client::new(key.trim().to_owned(), title)
    _ => @keenable.Client::public(title)
  }
  apply_proxy_env(client)
}

///|
/// Honor HTTPS_PROXY / https_proxy (http://[user:pass@]host:port),
/// like curl and most HTTP clients do.
fn apply_proxy_env(client : @keenable.Client) -> @keenable.Client {
  let raw = @env.get_env_var("HTTPS_PROXY").unwrap_or(
    @env.get_env_var("https_proxy").unwrap_or(""),
  )
  if raw == "" {
    return client
  }
  let rest = if raw.has_prefix("http://") {
    raw[7:].to_owned()
  } else if raw.has_prefix("https://") {
    raw[8:].to_owned()
  } else {
    raw
  }
  match rest.find("@") {
    Some(at) => {
      let auth = rest[0:at].to_owned()
      let host = rest[at + 1:].to_owned()
      match auth.find(":") {
        Some(colon) =>
          client.with_proxy(
            "http://" + host,
            username=auth[0:colon].to_owned(),
            password=auth[colon + 1:].to_owned(),
          )
        None => client.with_proxy("http://" + host, username=auth)
      }
    }
    None => client.with_proxy("http://" + rest)
  }
}

///|
fn fail(message : String) -> Unit {
  println("error: " + message)
  @env.exit(1)
}

///|
async fn run_search(args : Array[String]) -> Unit {
  let mut max_results = 5
  let mut rerank = false
  let words : Array[String] = []
  let mut i = 0
  while i < args.length() {
    if args[i] == "-n" && i + 1 < args.length() {
      max_results = @string.parse_int(args[i + 1]) catch {
        _ => {
          fail("-n expects a number, got: " + args[i + 1])
          5
        }
      }
      i += 2
    } else if args[i] == "--rerank" {
      rerank = true
      i += 1
    } else {
      words.push(args[i])
      i += 1
    }
  }
  if words.is_empty() {
    fail("search needs a query\n" + usage())
  }
  let query = words.join(" ")
  let client = make_client()
  match client.search(query, max_results~) {
    Ok(results) =>
      if rerank {
        // Local intelligence: BM25 rerank + near-duplicate removal.
        let scored = @keenable.dedup_scored(@keenable.rerank(query, results))
        println(@keenable.format_scored(scored))
      } else {
        println(@keenable.format_results(results))
      }
    Err(e) => fail(e.message())
  }
}

///|
async fn run_fetch(urls : Array[String]) -> Unit {
  if urls.is_empty() {
    fail("fetch needs at least one URL\n" + usage())
  }
  let client = make_client()
  match client.fetch(urls) {
    Ok(body) => println(body)
    Err(e) => fail(e.message())
  }
}

///|
/// Read a local file as text; fail with a clear message.
async fn read_local(path : String) -> String {
  @fs.read_text(path) catch {
    e => {
      fail("cannot read " + path + ": " + e.to_string())
      ""
    }
  }
}

///|
/// Local HTML main-content extraction. No network, no key.
async fn run_extract(args : Array[String]) -> Unit {
  if args.is_empty() {
    fail("extract needs a local HTML file\n" + usage())
  }
  let html = read_local(args[0])
  println(@keenable.extract_text(html))
}

///|
/// Extractive summary. Local file: fully offline. URL: page is
/// fetched through Keenable, then summarized locally; if the
/// fetched body is HTML it is extracted first.
async fn run_summarize(args : Array[String]) -> Unit {
  let mut max_sentences = 3
  let targets : Array[String] = []
  let mut i = 0
  while i < args.length() {
    if args[i] == "-n" && i + 1 < args.length() {
      max_sentences = @string.parse_int(args[i + 1]) catch {
        _ => {
          fail("-n expects a number, got: " + args[i + 1])
          3
        }
      }
      i += 2
    } else {
      targets.push(args[i])
      i += 1
    }
  }
  if targets.is_empty() {
    fail("summarize needs a file or URL\n" + usage())
  }
  let target = targets[0]
  let text = if target.has_prefix("http://") || target.has_prefix("https://") {
    let client = make_client()
    match client.fetch([target]) {
      Ok(body) => body
      Err(e) => {
        fail(e.message())
        ""
      }
    }
  } else {
    read_local(target)
  }
  let plain = if text.contains("<html") ||
    text.contains("<body") ||
    text.contains("<p>") ||
    text.contains("<div") {
    @keenable.extract_text(text)
  } else {
    text
  }
  println(@keenable.summarize(plain, max_sentences~))
}

///|
async fn main {
  let args = @env.args()
  if args.length() < 2 {
    println(usage())
    @env.exit(2)
  }
  match args[1] {
    "search" => run_search(args[2:].to_owned())
    "fetch" => run_fetch(args[2:].to_owned())
    "extract" => run_extract(args[2:].to_owned())
    "summarize" => run_summarize(args[2:].to_owned())
    "help" | "--help" | "-h" => println(usage())
    other => {
      println("unknown command: " + other + "\n" + usage())
      @env.exit(2)
    }
  }
}
