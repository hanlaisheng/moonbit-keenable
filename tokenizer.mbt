///|
/// Local tokenizer: the first stage of the MoonBit-side retrieval
/// intelligence layer. Pure MoonBit, no external service involved.
///
/// Rules:
/// - ASCII letter/digit runs become one lowercased word token.
/// - CJK characters (U+4E00..U+9FFF, U+3400..U+4DBF) become
///   unigram tokens, and adjacent CJK pairs also become bigram
///   tokens, which approximates Chinese word segmentation well
///   enough for BM25 / TF-IDF scoring.
/// - Everything else is a separator.
/// - A small bilingual stopword list is dropped by default.

///|
fn is_cjk(c : Char) -> Bool {
  let n = c.to_int()
  (n >= 0x4E00 && n <= 0x9FFF) || (n >= 0x3400 && n <= 0x4DBF)
}

///|
fn is_word_char(c : Char) -> Bool {
  c.is_ascii_alphabetic() || c.is_ascii_digit()
}

///|
fn lower_char(c : Char) -> Char {
  if c.is_ascii_uppercase() {
    (c.to_int() + 32).unsafe_to_char()
  } else {
    c
  }
}

///|
/// Bilingual stopwords dropped during tokenization.
pub fn is_stopword(token : String) -> Bool {
  match token {
    "the"
    | "a"
    | "an"
    | "and"
    | "or"
    | "of"
    | "to"
    | "in"
    | "is"
    | "are"
    | "was"
    | "were"
    | "be"
    | "been"
    | "for"
    | "on"
    | "with"
    | "as"
    | "by"
    | "at"
    | "from"
    | "it"
    | "its"
    | "this"
    | "that"
    | "these"
    | "those"
    | "you"
    | "your"
    | "we"
    | "our"
    | "they"
    | "their"
    | "he"
    | "she"
    | "his"
    | "her"
    | "not"
    | "but"
    | "if"
    | "then"
    | "than"
    | "so"
    | "such"
    | "into"
    | "over"
    | "under"
    | "的"
    | "了"
    | "和"
    | "是"
    | "在"
    | "我"
    | "有"
    | "就"
    | "不"
    | "人"
    | "都"
    | "一"
    | "一个"
    | "上"
    | "也"
    | "很"
    | "到"
    | "说"
    | "要"
    | "去"
    | "你"
    | "会"
    | "着"
    | "没有"
    | "看"
    | "好"
    | "自己"
    | "这"
    | "他"
    | "她"
    | "它"
    | "们"
    | "那"
    | "里"
    | "为"
    | "与"
    | "及"
    | "或"
    | "被"
    | "把"
    | "让"
    | "给"
    | "对"
    | "从"
    | "而" => true
    _ => false
  }
}

///|
/// Tokenize text into index terms. Stopwords are dropped unless
/// `keep_stopwords` is set. Single ASCII letters are dropped
/// (noise), single digits are kept.
pub fn tokenize(text : String, keep_stopwords~ : Bool = false) -> Array[String] {
  let tokens : Array[String] = []
  let word = StringBuilder()
  let mut prev_cjk : Char? = None
  fn flush_word(
    word : StringBuilder,
    tokens : Array[String],
    keep : Bool,
  ) -> Unit {
    if !word.is_empty() {
      let w = word.to_string()
      word.reset()
      let keep_it = if w.length() == 1 {
        w.has_prefix("0") ||
        w.has_prefix("1") ||
        w.has_prefix("2") ||
        w.has_prefix("3") ||
        w.has_prefix("4") ||
        w.has_prefix("5") ||
        w.has_prefix("6") ||
        w.has_prefix("7") ||
        w.has_prefix("8") ||
        w.has_prefix("9")
      } else {
        true
      }
      if keep_it && (keep || !is_stopword(w)) {
        tokens.push(w)
      }
    }
  }
  for c in text {
    if is_word_char(c) {
      word.write_char(lower_char(c))
      prev_cjk = None
    } else if is_cjk(c) {
      flush_word(word, tokens, keep_stopwords)
      let uni = c.to_string()
      if keep_stopwords || !is_stopword(uni) {
        tokens.push(uni)
      }
      match prev_cjk {
        Some(p) => {
          let bi = p.to_string() + uni
          if keep_stopwords || !is_stopword(bi) {
            tokens.push(bi)
          }
        }
        None => ()
      }
      prev_cjk = Some(c)
    } else {
      flush_word(word, tokens, keep_stopwords)
      prev_cjk = None
    }
  }
  flush_word(word, tokens, keep_stopwords)
  tokens
}

///|
/// Term-frequency map of a token list.
pub fn term_frequencies(tokens : Array[String]) -> Map[String, Int32] {
  let freq : Map[String, Int32] = Map([])
  for t in tokens {
    freq[t] = freq.get(t).unwrap_or(0) + 1
  }
  freq
}

///|
/// Distinct tokens, first-seen order preserved.
pub fn unique_tokens(tokens : Array[String]) -> Array[String] {
  let seen : Map[String, Bool] = Map([])
  let out : Array[String] = []
  for t in tokens {
    if seen.get(t) is None {
      seen[t] = true
      out.push(t)
    }
  }
  out
}
