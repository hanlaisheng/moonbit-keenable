///|
/// BM25 relevance ranking, computed entirely in MoonBit.
///
/// Given a query and a set of documents (search results, fetched
/// pages, or any local text), documents are scored with the
/// classic Okapi BM25 formula (k1 = 1.5, b = 0.75) over the
/// local tokenizer, then returned best-first with their scores.
/// The upstream search service only supplies candidate documents;
/// the relevance judgement here is local.

///|
/// A document scored against a query.
#derive(Debug)
pub struct ScoredResult {
  result : SearchResult
  score : Double
}

///|
/// BM25 inverse document frequency with the standard
/// +0.5 smoothing, floored at a small positive value so common
/// terms still contribute a little instead of going negative.
pub fn bm25_idf(doc_count : Int32, doc_freq : Int32) -> Double {
  let n = doc_count.to_double()
  let df = doc_freq.to_double()
  let raw = @math.ln(1.0 + (n - df + 0.5) / (df + 0.5))
  if raw < 0.01 {
    0.01
  } else {
    raw
  }
}

///|
/// Score every document against `query` with BM25.
/// Title terms count double (titles are dense relevance signal).
/// Returns scores aligned with the input order.
pub fn bm25_scores(
  query : String,
  docs : Array[SearchResult],
  k1~ : Double = 1.5,
  b~ : Double = 0.75,
) -> Array[Double] {
  let query_terms = unique_tokens(tokenize(query))
  if query_terms.is_empty() || docs.is_empty() {
    return docs.map(fn(_) { 0.0 })
  }
  // Per-document term frequencies and lengths.
  let doc_freqs : Array[Map[String, Int32]] = []
  let doc_lens : Array[Int32] = []
  let mut total_len = 0
  for doc in docs {
    let title_tokens = tokenize(doc.title)
    let body_tokens = tokenize(doc.snippet)
    // Title counted twice.
    let all = title_tokens + title_tokens + body_tokens
    doc_freqs.push(term_frequencies(all))
    doc_lens.push(all.length())
    total_len += all.length()
  }
  let avg_len = total_len.to_double() / docs.length().to_double()
  // Document frequency per query term.
  let dfs : Map[String, Int32] = Map([])
  for term in query_terms {
    let mut df = 0
    for freq in doc_freqs {
      if freq.get(term) is Some(_) {
        df += 1
      }
    }
    dfs[term] = df
  }
  let scores : Array[Double] = []
  for i, freq in doc_freqs {
    let dl = doc_lens[i].to_double()
    let norm = 1.0 - b + b * dl / avg_len
    let mut score = 0.0
    for term in query_terms {
      let tf = freq.get(term).unwrap_or(0).to_double()
      if tf > 0.0 {
        let idf = bm25_idf(docs.length(), dfs.get(term).unwrap_or(0))
        score += idf * (tf * (k1 + 1.0)) / (tf + k1 * norm)
      }
    }
    scores.push(score)
  }
  scores
}

///|
/// Re-rank search results against the query with local BM25.
/// Stable for equal scores (original upstream order kept).
pub fn rerank(
  query : String,
  docs : Array[SearchResult],
) -> Array[ScoredResult] {
  let scores = bm25_scores(query, docs)
  let scored : Array[ScoredResult] = []
  for i, doc in docs {
    scored.push({ result: doc, score: scores[i], })
  }
  // Insertion sort: result lists are small, and stability matters.
  let mut i = 1
  while i < scored.length() {
    let mut j = i
    while j > 0 && scored[j].score > scored[j - 1].score {
      let tmp = scored[j - 1]
      scored[j - 1] = scored[j]
      scored[j] = tmp
      j -= 1
    }
    i += 1
  }
  scored
}

///|
/// Render scored results with their local BM25 scores.
pub fn format_scored(scored : Array[ScoredResult]) -> String {
  if scored.is_empty() {
    return "No results."
  }
  let out = StringBuilder()
  for i, s in scored {
    out.write_string(
      (i + 1).to_string() +
      ". [" +
      format_score(s.score) +
      "] " +
      s.result.title +
      "\n",
    )
    out.write_string("   " + s.result.url + "\n")
    if s.result.snippet != "" {
      let snippet = if s.result.snippet.length() > 300 {
        s.result.snippet[0:300].to_owned() + "..."
      } else {
        s.result.snippet
      }
      out.write_string("   " + snippet + "\n")
    }
  }
  out.to_string()
}

///|
/// Fixed 3-decimal score rendering without printf.
pub fn format_score(score : Double) -> String {
  let scaled = (score * 1000.0).round().to_int()
  let whole = scaled / 1000
  let frac = scaled % 1000
  let frac_text = if frac < 10 {
    "00" + frac.to_string()
  } else if frac < 100 {
    "0" + frac.to_string()
  } else {
    frac.to_string()
  }
  whole.to_string() + "." + frac_text
}
