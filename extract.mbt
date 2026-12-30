///|
/// HTML main-content extraction, implemented locally in MoonBit.
///
/// A small hand-written HTML scanner (no parser dependency):
/// - drops script/style/nav/header/footer/aside/form blocks,
///   comments and doctypes;
/// - keeps headings as Markdown `#` lines, paragraphs and list
///   items as text lines, links as their anchor text;
/// - decodes common HTML entities (&amp; &lt; &#39; &#x4E2D; ...);
/// - collapses whitespace and blank-line runs.
///
/// This runs on any HTML string — a fetched page, a local file,
/// a test fixture — with no network and no external service.

///|
fn is_tag_name_char(c : Char) -> Bool {
  c.is_ascii_alphabetic() || c.is_ascii_digit() || c == '-'
}

///|
/// Block-level tags whose whole subtree is boilerplate.
fn is_boilerplate_tag(name : String) -> Bool {
  match name {
    "script"
    | "style"
    | "nav"
    | "header"
    | "footer"
    | "aside"
    | "form"
    | "noscript"
    | "svg"
    | "iframe"
    | "button"
    | "select"
    | "textarea"
    | "head" => true
    _ => false
  }
}

///|
/// Heading level for h1..h6, else 0.
fn heading_level(name : String) -> Int32 {
  match name {
    "h1" => 1
    "h2" => 2
    "h3" => 3
    "h4" => 4
    "h5" => 5
    "h6" => 6
    _ => 0
  }
}

///|
/// Decode one entity body (between & and ;) to text.
/// Unknown entities are returned literally.
pub fn decode_entity(body : String) -> String {
  match body {
    "amp" => "&"
    "lt" => "<"
    "gt" => ">"
    "quot" => "\""
    "apos" => "'"
    "nbsp" => " "
    "copy" => "©"
    "reg" => "®"
    "hellip" => "…"
    "mdash" => "—"
    "ndash" => "–"
    "ldquo" => "“"
    "rdquo" => "”"
    "lsquo" => "‘"
    "rsquo" => "’"
    _ =>
      if body.has_prefix("#x") || body.has_prefix("#X") {
        match parse_radix(body[2:].to_owned(), 16) {
          Some(n) => n.unsafe_to_char().to_string()
          None => "&" + body + ";"
        }
      } else if body.has_prefix("#") {
        match parse_radix(body[1:].to_owned(), 10) {
          Some(n) => n.unsafe_to_char().to_string()
          None => "&" + body + ";"
        }
      } else {
        "&" + body + ";"
      }
  }
}

///|
fn parse_radix(s : String, radix : Int32) -> Int32? {
  if s == "" {
    return None
  }
  let mut value = 0
  for c in s {
    let digit = if c.is_ascii_digit() {
      c.to_int() - '0'.to_int()
    } else if c >= 'a' && c <= 'f' {
      c.to_int() - 'a'.to_int() + 10
    } else if c >= 'A' && c <= 'F' {
      c.to_int() - 'A'.to_int() + 10
    } else {
      return None
    }
    if digit >= radix {
      return None
    }
    value = value * radix + digit
    if value > 0x10FFFF {
      return None
    }
  }
  Some(value)
}

///|
/// Decode all entities in a text run.
pub fn decode_entities(text : String) -> String {
  let out = StringBuilder()
  let chars : Array[Char] = []
  for c in text {
    chars.push(c)
  }
  let mut i = 0
  while i < chars.length() {
    if chars[i] == '&' {
      // Look ahead for ';' within a sane window.
      let mut j = i + 1
      let mut found = -1
      while j < chars.length() && j - i <= 12 {
        if chars[j] == ';' {
          found = j
          break
        }
        if chars[j] == ' ' || chars[j] == '&' {
          break
        }
        j += 1
      }
      if found > i + 1 {
        let body = StringBuilder()
        let mut k = i + 1
        while k < found {
          body.write_char(chars[k])
          k += 1
        }
        out.write_string(decode_entity(body.to_string()))
        i = found + 1
        continue
      }
    }
    out.write_char(chars[i])
    i += 1
  }
  out.to_string()
}

///|
/// Extract readable main content from HTML as Markdown-ish text.
pub fn extract_text(html : String) -> String {
  let chars : Array[Char] = []
  for c in html {
    chars.push(c)
  }
  let n = chars.length()
  let out = StringBuilder()
  let mut i = 0
  // Stack of open boilerplate tags; text is dropped while non-empty.
  let skip_stack : Array[String] = []
  let pending_space = false
  let at_line_start = true
  fn emit_text(
    out : StringBuilder,
    text : String,
    pending_space : Ref[Bool],
    at_line_start : Ref[Bool],
  ) -> Unit {
    for c in decode_entities(text) {
      if c == ' ' || c == '\t' || c == '\n' || c == '\r' {
        if !at_line_start.val {
          pending_space.val = true
        }
      } else {
        if pending_space.val {
          out.write_char(' ')
          pending_space.val = false
        }
        out.write_char(c)
        at_line_start.val = false
      }
    }
  }
  fn newline(
    out : StringBuilder,
    pending_space : Ref[Bool],
    at_line_start : Ref[Bool],
  ) -> Unit {
    if !at_line_start.val {
      out.write_char('\n')
      at_line_start.val = true
      pending_space.val = false
    }
  }
  let pending_ref = Ref(pending_space)
  let line_ref = Ref(at_line_start)
  while i < n {
    if chars[i] == '<' {
      // Comment or doctype: skip to --> or >.
      if i + 3 < n &&
        chars[i + 1] == '!' &&
        chars[i + 2] == '-' &&
        chars[i + 3] == '-' {
        let mut j = i + 4
        while j + 2 < n &&
              !(chars[j] == '-' && chars[j + 1] == '-' && chars[j + 2] == '>') {
          j += 1
        }
        i = if j + 2 < n { j + 3 } else { n }
        continue
      }
      // Parse tag.
      let mut j = i + 1
      let mut closing = false
      if j < n && chars[j] == '/' {
        closing = true
        j += 1
      }
      let name_builder = StringBuilder()
      while j < n && is_tag_name_char(chars[j]) {
        name_builder.write_char(lower_char(chars[j]))
        j += 1
      }
      let name = name_builder.to_string()
      // Skip attributes up to '>' (quote-aware).
      let mut quote : Char? = None
      while j < n {
        let c = chars[j]
        match quote {
          Some(q) => if c == q { quote = None }
          None =>
            if c == '"' || c == '\'' {
              quote = Some(c)
            } else if c == '>' {
              break
            }
        }
        j += 1
      }
      let self_closing = j > i && chars[j - 1] == '/'
      i = if j < n { j + 1 } else { n }
      if name == "" {
        continue
      }
      if is_boilerplate_tag(name) {
        if closing {
          // Pop up to and including the matching open tag.
          let mut k = skip_stack.length() - 1
          while k >= 0 {
            if skip_stack[k] == name {
              while skip_stack.length() > k {
                ignore(skip_stack.pop())
              }
              break
            }
            k -= 1
          }
        } else if !self_closing {
          skip_stack.push(name)
        }
        continue
      }
      if !skip_stack.is_empty() {
        continue
      }
      let level = heading_level(name)
      if level > 0 {
        newline(out, pending_ref, line_ref)
        if !closing {
          let mut h = 0
          while h < level {
            out.write_char('#')
            h += 1
          }
          out.write_char(' ')
          line_ref.val = false
          pending_ref.val = false
        }
      } else {
        match name {
          "p"
          | "div"
          | "section"
          | "article"
          | "main"
          | "blockquote"
          | "pre"
          | "table"
          | "tr"
          | "ul"
          | "ol"
          | "figure"
          | "figcaption" => newline(out, pending_ref, line_ref)
          "li" => {
            newline(out, pending_ref, line_ref)
            if !closing {
              out.write_string("- ")
              line_ref.val = false
              pending_ref.val = false
            }
          }
          "br" | "hr" => newline(out, pending_ref, line_ref)
          _ => ()
        }
      }
    } else {
      // Text run up to next '<'.
      let start = i
      while i < n && chars[i] != '<' {
        i += 1
      }
      if skip_stack.is_empty() {
        let run = StringBuilder()
        let mut k = start
        while k < i {
          run.write_char(chars[k])
          k += 1
        }
        emit_text(out, run.to_string(), pending_ref, line_ref)
      }
    }
  }
  // Collapse 3+ newlines, trim.
  let raw = out.to_string()
  let cleaned = StringBuilder()
  let mut blank_run = 0
  for line in raw.split("\n") {
    let trimmed = line.trim().to_owned()
    if trimmed == "" {
      blank_run += 1
      if blank_run <= 1 {
        cleaned.write_char('\n')
      }
    } else {
      blank_run = 0
      cleaned.write_string(trimmed)
      cleaned.write_char('\n')
    }
  }
  cleaned.to_string().trim().to_owned()
}
