///|
/// moonbit-keenable: MoonBit client helpers for the Keenable AI
/// search / fetch API (https://keenable.ai).
/// Transport is left to the caller (any HTTP client), because
/// MoonBit targets wasm, native and JS with different stacks.

///|
#derive(Debug, Eq)
pub struct SearchResult {
  title : String
  url : String
  snippet : String
}

///|
#derive(Debug)
pub struct Client {
  api_key : String
  base_url : String
  app_title : String
}

///|
pub fn Client::new(api_key : String, app_title : String) -> Client {
  { api_key, base_url: "https://api.keenable.ai", app_title, }
}

///|
/// Keyless public tier: no API key, identified by app title only.
pub fn Client::public(app_title : String) -> Client {
  { api_key: "", base_url: "https://api.keenable.ai", app_title, }
}

///|
pub fn Client::is_keyed(self : Client) -> Bool {
  self.api_key != ""
}

///|
pub fn Client::search_url(self : Client) -> String {
  if self.is_keyed() {
    self.base_url + "/v1/search"
  } else {
    self.base_url + "/v1/search/public"
  }
}

///|
pub fn Client::fetch_url(self : Client) -> String {
  if self.is_keyed() {
    self.base_url + "/v1/fetch"
  } else {
    self.base_url + "/v1/fetch/public"
  }
}

///|
/// Headers as (name, value) pairs.
pub fn Client::headers(self : Client) -> Array[(String, String)] {
  let headers : Array[(String, String)] = [("Content-Type", "application/json")]
  if self.is_keyed() {
    headers.push(("X-API-Key", self.api_key))
  } else {
    headers.push(("X-Keenable-Title", self.app_title))
  }
  headers
}

///|
/// Escape a string for embedding in JSON.
pub fn json_escape(s : String) -> String {
  let out = StringBuilder()
  for c in s {
    match c {
      '"' => out.write_string("\\\"")
      '\\' => out.write_string("\\\\")
      '\n' => out.write_string("\\n")
      '\r' => out.write_string("\\r")
      '\t' => out.write_string("\\t")
      _ => out.write_char(c)
    }
  }
  out.to_string()
}

///|
/// Request body for POST /v1/search[/public].
pub fn search_body(query : String, max_results : Int32) -> String {
  let n = if max_results < 1 {
    1
  } else if max_results > 50 {
    50
  } else {
    max_results
  }
  "{\"query\":\"" +
  json_escape(query) +
  "\",\"max_results\":" +
  n.to_string() +
  "}"
}

///|
/// Request body for POST /v1/fetch[/public].
pub fn fetch_body(urls : Array[String]) -> String {
  let parts : Array[String] = []
  for u in urls {
    parts.push("\"" + json_escape(u) + "\"")
  }
  "{\"urls\":[" + parts.join(",") + "]}"
}

///|
/// Extract a string field value from a JSON object fragment.
pub fn extract_field(json : String, field : String) -> String {
  let needle = "\"" + field + "\""
  match json.find(needle) {
    None => ""
    Some(i) => {
      let rest = json[i + needle.length():]
      match rest.find("\"") {
        None => ""
        Some(j) => {
          let out = StringBuilder()
          let mut k = j + 1
          let mut done = false
          while k < rest.length() && !done {
            let c = rest[k]
            if c == '\\' && k + 1 < rest.length() {
              match rest[k + 1] {
                'n' => out.write_char('\n')
                't' => out.write_char('\t')
                'r' => out.write_char('\r')
                n => out.write_char(Char::from_int(n.to_int()))
              }
              k += 2
            } else if c == '"' {
              done = true
            } else {
              out.write_char(Char::from_int(c.to_int()))
              k += 1
            }
          }
          out.to_string()
        }
      }
    }
  }
}

///|
pub fn parse_result(fragment : String) -> SearchResult {
  {
    title: extract_field(fragment, "title"),
    url: extract_field(fragment, "url"),
    snippet: extract_field(fragment, "snippet"),
  }
}

///|
pub fn SearchResult::summary(self : SearchResult) -> String {
  "- " + self.title + "\n  " + self.url
}
