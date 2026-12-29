///|
/// Real HTTP transport for the Keenable API, built on
/// `moonbitlang/core/async/http`. Available on native and JS
/// targets; the pure request/response helpers in keenable.mbt
/// stay target-agnostic.

///|
fn Client::http_headers(self : Client) -> @http.Headers {
  let headers : @http.Headers = { "Content-Type": "application/json" }
  if self.is_keyed() {
    headers["X-API-Key"] = self.api_key
  } else {
    headers["X-Keenable-Title"] = self.app_title
  }
  headers
}

///|
/// POST JSON to a Keenable endpoint; returns (status, body).
/// Transport exceptions are caught and returned as errors.
async fn Client::post(
  self : Client,
  url : String,
  body : String,
) -> Result[(Int32, String), KeenableError] {
  let proxy : @http.Proxy? = if self.proxy_url != "" {
    Some(
      @http.Proxy::Proxy(
        self.proxy_url,
        username=self.proxy_username,
        password=self.proxy_password,
      ),
    )
  } else {
    None
  }
  let result = @http.request_text(
    Post,
    url,
    body,
    headers=self.http_headers(),
    proxy?,
  ) catch {
    e => return Err(Transport(e.to_string()))
  }
  let (response, message_body) = result
  Ok((response.code, message_body.text()))
}

///|
/// Search the web through Keenable. Sends a real HTTPS POST to
/// /v1/search (keyed) or /v1/search/public (keyless) and parses
/// the live response into SearchResult values.
pub async fn Client::search(
  self : Client,
  query : String,
  max_results~ : Int32 = 5,
) -> Result[Array[SearchResult], KeenableError] {
  if query.trim() == "" {
    return Err(InvalidInput("query must not be empty"))
  }
  match self.post(self.search_url(), search_body(query, max_results)) {
    Ok((status, body)) => decode_search_response(status, body)
    Err(e) => Err(e)
  }
}

///|
/// Fetch page contents through Keenable. Sends a real HTTPS
/// POST to /v1/fetch[/public]; returns the JSON response body.
pub async fn Client::fetch(
  self : Client,
  urls : Array[String],
) -> Result[String, KeenableError] {
  if urls.is_empty() {
    return Err(InvalidInput("at least one URL is required"))
  }
  match self.post(self.fetch_url(), fetch_body(urls)) {
    Ok((status, body)) => decode_fetch_response(status, body)
    Err(e) => Err(e)
  }
}
