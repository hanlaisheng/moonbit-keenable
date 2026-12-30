///|
/// Extractive summarization, computed entirely in MoonBit.
///
/// Sentences are split on Chinese and English terminators, scored
/// by TF-IDF term weight plus a position prior (earlier sentences
/// in an article carry more of its thesis), and the top N are
/// emitted in original order. No model call, no network: the same
/// code summarizes a fetched page or a local file offline.

///|
/// Split text into sentences. Terminators: 。！？.!? and newlines
/// (Markdown headings and list markers are stripped first).
pub fn split_sentences(text : String) -> Array[String] {
  let sentences : Array[String] = []
  let current = StringBuilder()
  fn flush(current : StringBuilder, sentences : Array[String]) -> Unit {
    let s = current.to_string().trim().to_owned()
    current.reset()
    // Drop Markdown heading markers and list bullets.
    let mut cleaned = s
    while cleaned.has_prefix("#") {
      cleaned = cleaned[1:].trim_start().to_owned()
    }
    if cleaned.has_prefix("- ") {
      cleaned = cleaned[2:].to_owned()
    }
    if cleaned.length() >= 4 {
      sentences.push(cleaned)
    }
  }
  for c in text {
    match c {
      '。' | '！' | '？' | '!' | '?' => {
        current.write_char(c)
        flush(current, sentences)
      }
      '.' => {
        current.write_char(c)
        flush(current, sentences)
      }
      '\n' => flush(current, sentences)
      _ => current.write_char(c)
    }
  }
  flush(current, sentences)
  sentences
}

///|
/// Score sentences by TF-IDF + position prior. Returns scores
/// aligned with the input order.
pub fn sentence_scores(sentences : Array[String]) -> Array[Double] {
  if sentences.is_empty() {
    return []
  }
  let token_lists = sentences.map(fn(s) { tokenize(s) })
  // Document frequency across sentences.
  let df : Map[String, Int32] = Map([])
  for tokens in token_lists {
    for term in unique_tokens(tokens) {
      df[term] = df.get(term).unwrap_or(0) + 1
    }
  }
  let total = sentences.length().to_double()
  let scores : Array[Double] = []
  for i, tokens in token_lists {
    if tokens.is_empty() {
      scores.push(0.0)
      continue
    }
    let freq = term_frequencies(tokens)
    let mut sum = 0.0
    for term, count in freq {
      let idf = @math.ln(1.0 + total / df.get(term).unwrap_or(1).to_double())
      sum += count.to_double() * idf
    }
    // Length-normalized so long sentences don't win by bulk.
    let base = sum / @math.pow(tokens.length().to_double(), 0.5)
    // Position prior: first sentences matter more, decaying.
    let position = 1.0 + 0.5 / (1.0 + i.to_double())
    scores.push(base * position)
  }
  scores
}

///|
/// Extractive summary: top `max_sentences` sentences by local
/// TF-IDF score, in original order, joined with spaces.
pub fn summarize(text : String, max_sentences~ : Int32 = 3) -> String {
  let sentences = split_sentences(text)
  if sentences.is_empty() {
    return ""
  }
  if sentences.length() <= max_sentences {
    return sentences.join(" ")
  }
  let scores = sentence_scores(sentences)
  let order : Array[Int32] = []
  let mut i = 0
  while i < sentences.length() {
    order.push(i)
    i += 1
  }
  // Insertion sort indices by score descending (stable).
  let mut a = 1
  while a < order.length() {
    let mut b = a
    while b > 0 && scores[order[b]] > scores[order[b - 1]] {
      let tmp = order[b - 1]
      order[b - 1] = order[b]
      order[b] = tmp
      b -= 1
    }
    a += 1
  }
  let chosen : Array[Int32] = []
  let mut k = 0
  while k < max_sentences && k < order.length() {
    chosen.push(order[k])
    k += 1
  }
  chosen.sort()
  chosen.map(fn(idx) { sentences[idx] }).join(" ")
}
