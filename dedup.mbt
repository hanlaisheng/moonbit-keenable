///|
/// Near-duplicate detection for search results, computed
/// entirely in MoonBit.
///
/// Each result is reduced to a set of token shingles (adjacent
/// token pairs over title + snippet). Pairwise Jaccard similarity
/// over shingle sets decides duplication; exact URL duplicates
/// (after light normalization) always merge. The higher-scored
/// copy survives, so dedup composes with local BM25 reranking:
/// rerank first, then dedup keeps the best-ranked copy.

///|
/// Normalize a URL for duplicate comparison: lowercase scheme and
/// host, drop fragment, drop trailing slash, drop common tracking
/// parameters (utm_*, ref, spm).
pub fn normalize_url(url : String) -> String {
  let mut s = url.trim().to_owned()
  match s.find("#") {
    Some(i) => s = s[0:i].to_owned()
    None => ()
  }
  // Split query string, filter tracking params.
  let mut base = s
  let kept : Array[String] = []
  match s.find("?") {
    Some(i) => {
      base = s[0:i].to_owned()
      let query = s[i + 1:].to_owned()
      for pair in query.split("&") {
        let name = match pair.find("=") {
          Some(eq) => pair[0:eq].to_owned()
          None => pair.to_owned()
        }
        let lname = lower_ascii(name)
        if !lname.has_prefix("utm_") && lname != "ref" && lname != "spm" {
          kept.push(pair.to_owned())
        }
      }
    }
    None => ()
  }
  // Lowercase scheme + host.
  let lowered = match base.find("://") {
    Some(i) => {
      let rest = base[i + 3:].to_owned()
      match rest.find("/") {
        Some(slash) =>
          lower_ascii(base[0:i + 3].to_owned()) +
          lower_ascii(rest[0:slash].to_owned()) +
          rest[slash:].to_owned()
        None => lower_ascii(base)
      }
    }
    None => base
  }
  let mut out = lowered
  if out.length() > 1 && out.has_suffix("/") {
    out = out[0:out.length() - 1].to_owned()
  }
  if kept.is_empty() {
    out
  } else {
    out + "?" + kept.join("&")
  }
}

///|
fn lower_ascii(s : String) -> String {
  let out = StringBuilder()
  for c in s {
    out.write_char(lower_char(c))
  }
  out.to_string()
}

///|
/// Token shingles (adjacent pairs) of a text; falls back to
/// unigrams for very short texts.
pub fn shingles(text : String) -> Map[String, Bool] {
  let tokens = tokenize(text)
  let set : Map[String, Bool] = Map([])
  if tokens.length() < 2 {
    for t in tokens {
      set[t] = true
    }
    return set
  }
  let mut i = 0
  while i + 1 < tokens.length() {
    set[tokens[i] + " " + tokens[i + 1]] = true
    i += 1
  }
  set
}

///|
/// Jaccard similarity of two shingle sets, in [0, 1].
pub fn jaccard(a : Map[String, Bool], b : Map[String, Bool]) -> Double {
  if a.is_empty() && b.is_empty() {
    return 1.0
  }
  if a.is_empty() || b.is_empty() {
    return 0.0
  }
  let mut inter = 0
  for k, _ in a {
    if b.get(k) is Some(_) {
      inter += 1
    }
  }
  let union = a.length() + b.length() - inter
  inter.to_double() / union.to_double()
}

///|
/// Similarity of two results: 1.0 for same normalized URL,
/// otherwise shingle Jaccard over title + snippet.
pub fn result_similarity(a : SearchResult, b : SearchResult) -> Double {
  if a.url != "" && normalize_url(a.url) == normalize_url(b.url) {
    return 1.0
  }
  jaccard(
    shingles(a.title + " " + a.snippet),
    shingles(b.title + " " + b.snippet),
  )
}

///|
/// Remove near-duplicates from scored results, keeping the
/// first (highest-ranked) copy of each cluster. `threshold`
/// is the Jaccard similarity at or above which two results are
/// considered duplicates (default 0.6).
pub fn dedup_scored(
  scored : Array[ScoredResult],
  threshold~ : Double = 0.6,
) -> Array[ScoredResult] {
  let kept : Array[ScoredResult] = []
  for candidate in scored {
    let mut duplicate = false
    for existing in kept {
      if result_similarity(candidate.result, existing.result) >= threshold {
        duplicate = true
        break
      }
    }
    if !duplicate {
      kept.push(candidate)
    }
  }
  kept
}

///|
/// Remove near-duplicates from plain results (input order kept).
pub fn dedup(
  docs : Array[SearchResult],
  threshold~ : Double = 0.6,
) -> Array[SearchResult] {
  let scored = docs.map(fn(d) { { result: d, score: 0.0, } })
  dedup_scored(scored, threshold~).map(fn(s) { s.result })
}
