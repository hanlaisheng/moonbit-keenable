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
/// String value of `field` in a parsed JSON object.
/// Returns "" when the field is missing, null, or not a string,
/// so a null title can never leak the next field name as its value.
fn json_string_field(obj : Map[String, Json], field : String) -> String {
  match obj.get(field) {
    Some(Json::String(value)) => value
    _ => ""
  }
}

///|
/// Extract a string field value from a JSON object, using a real
/// JSON parser (moonbitlang/core/json). Null, missing, numeric,
/// boolean and nested values all yield "" instead of being
/// misread as the following quoted token. Invalid JSON yields "".
pub fn extract_field(json : String, field : String) -> String {
  let parsed = @json.parse(json) catch { _ => Json::null() }
  match parsed {
    Json::Object(obj) => json_string_field(obj, field)
    _ => ""
  }
}

///|
/// Convert one parsed JSON value into a SearchResult.
/// Non-object values yield an empty result.
fn result_of_json(value : Json) -> SearchResult {
  match value {
    Json::Object(obj) =>
      {
        title: json_string_field(obj, "title"),
        url: json_string_field(obj, "url"),
        snippet: json_string_field(obj, "snippet"),
      }
    _ => { title: "", url: "", snippet: "", }
  }
}

///|
/// Parse one search result object (JSON text) into a SearchResult.
/// Null or missing title/url/snippet become "", escapes and
/// unicode sequences are decoded by the JSON parser, and extra
/// nested fields are ignored. Invalid JSON yields an empty result.
pub fn parse_result(fragment : String) -> SearchResult {
  let parsed = @json.parse(fragment) catch { _ => Json::null() }
  result_of_json(parsed)
}

///|
/// Parse a whole search response into results. Accepts both the
/// API envelope {"results": [ ... ]} and a bare top-level array.
/// Empty, missing or malformed result lists yield an empty array.
pub fn parse_results(response : String) -> Array[SearchResult] {
  let parsed = @json.parse(response) catch { _ => Json::null() }
  let items : Array[Json] = match parsed {
    Json::Array(arr) => arr
    Json::Object(obj) =>
      match obj.get("results") {
        Some(Json::Array(arr)) => arr
        _ => []
      }
    _ => []
  }
  items.map(result_of_json)
}

///|
pub fn SearchResult::summary(self : SearchResult) -> String {
  "- " + self.title + "\n  " + self.url
}
