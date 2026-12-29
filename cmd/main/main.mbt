///|
/// moonbit-keenable CLI: real web search and page fetch through
/// the Keenable API, implemented in MoonBit.
///
/// Usage:
///   keenable search <query...> [-n <count>]
///   keenable fetch <url> [url...]
///
/// Set KEENABLE_API_KEY for the keyed tier; without it the
/// keyless public tier is used (identified by KEENABLE_TITLE,
/// default "moonbit-keenable-cli").

///|
fn usage() -> String {
  "usage:\n" +
  "  keenable search <query...> [-n <count>]\n" +
  "  keenable fetch <url> [url...]\n" +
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
    Ok(results) => println(@keenable.format_results(results))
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
async fn main {
  let args = @env.args()
  if args.length() < 2 {
    println(usage())
    @env.exit(2)
  }
  match args[1] {
    "search" => run_search(args[2:].to_owned())
    "fetch" => run_fetch(args[2:].to_owned())
    "help" | "--help" | "-h" => println(usage())
    other => {
      println("unknown command: " + other + "\n" + usage())
      @env.exit(2)
    }
  }
}
