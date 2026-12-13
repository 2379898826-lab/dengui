///|
test "match_locale prefers longest supported tag and returns catalog spelling" {
  let env = @core.parse_environment("{\"locale\":\" ZH_hans_CN \"}")
  assert_eq(env.match_locale(["zh", "zh-Hans", "en"]), Some("zh-Hans"))
  assert_eq(env.match_locale(["zh", "zh-Hans-CN"]), Some("zh-Hans-CN"))
  assert_eq(env.match_locale(["en", "zh"]), Some("zh"))
  assert_eq(env.match_locale(["zh-Hant", "en"]), None)
}

///|
test "match_locale leaves fallback to the caller" {
  let env = @core.parse_environment("{\"locale\":\"en-GB-u-ca-gregory\"}")
  assert_eq(env.match_locale(["en", "en-GB"]), Some("en-GB"))
  assert_eq(env.match_locale(["en-US", "e"]), None)
  assert_eq(env.match_locale([]), None)
  assert_eq(@core.Environment::default().match_locale(["", "zh"]), None)
}

///|
test "preferred_locale respects host order and supported parents" {
  assert_eq(
    @core.preferred_locale(["fr", "ja-JP", "en"], ["en", "ja"]),
    Some("ja"),
  )
  assert_eq(@core.preferred_locale(["zh_CN", "ja"], ["ja", "zh"]), Some("zh"))
  assert_eq(@core.preferred_locale([], ["ja"]), None)
}
