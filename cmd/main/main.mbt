///|
fn main {
  let client = @keenable.Client::public("moonbit-keenable-demo")
  println("search url: " + client.search_url())
  println("fetch url: " + client.fetch_url())
  println("body: " + @keenable.search_body("MoonBit language", 5))
  let r = @keenable.parse_result(
    "{\"title\":\"MoonBit\",\"url\":\"https://www.moonbitlang.com\",\"snippet\":\"AI-native language\"}",
  )
  println(r.summary())
}
