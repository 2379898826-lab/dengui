///|
/// Choose a supported locale using the host tag and its parents. Comparison
/// ignores ASCII case, outer whitespace and underscore vs hyphen. Return the
/// exact spelling supplied by the app. No implicit region or script mapping.
///
/// For example, `zh_Hans_CN` with `["en", "zh", "zh-Hans"]` selects
/// `Some("zh-Hans")`. Use `.unwrap_or("en")` for an application default.
pub fn Environment::match_locale(
  self : Environment,
  supported : Array[String],
) -> String? {
  fn normalize(tag : String) -> String {
    tag.trim().to_owned().replace_all(old="_", new="-").to_lower()
  }
  let mut candidate = normalize(self.locale)
  while !candidate.is_empty() {
    for tag in supported {
      if normalize(tag) == candidate {
        return Some(tag)
      }
    }
    guard candidate.rev_find("-") is Some(end) else { break }
    candidate = candidate[:end].to_owned()
  }
  None
}

///|
/// Respect the ordered languages supplied by a host, including each tag's
/// parents, before falling back to the app default. For example a browser
/// with ["fr", "ja-JP"] can still use a catalog containing ["en", "ja"].
pub fn preferred_locale(
  tags : Array[String],
  supported : Array[String],
) -> String? {
  let env = Environment::default()
  for locale in tags {
    let candidate = { ..env, locale, }
    if candidate.match_locale(supported) is Some(tag) {
      return Some(tag)
    }
  }
  None
}
