///|
fn sanitize_alpha(raw : String, fallback : String) -> String {
  let buf = StringBuilder()
  for ch in raw {
    if (ch >= 'a' && ch <= 'z') || (ch >= 'A' && ch <= 'Z') {
      buf.write_char(ch)
    }
  }
  let s = buf.to_string()
  if s == "" {
    fallback
  } else {
    s
  }
}

///|
fn prop_i18n_emitters_deterministic(seed : (String, String, Int32)) -> Bool {
  let name = "Gen" + sanitize_alpha(seed.0, "App")
  let seg = sanitize_alpha(seed.1, "label").to_lower()
  let key = "screen." + seg
  let n = (if seed.2 < 0 { -seed.2 } else { seed.2 }) % 100
  let raw = Json::object({
    "name": Json::string(name),
    "default_locale": Json::string("en"),
    "locales": Json::array([
      Json::string("en"),
      Json::string("zh-Hans"),
      Json::string("ja"),
      Json::string("ar"),
    ]),
    "entries": Json::array([
      Json::object({
        "key": Json::string(key),
        "params": Json::array([
          Json::object({
            "name": Json::string("count"),
            "type": Json::string("int"),
          }),
        ]),
        "values": Json::object({
          "en": Json::string("Count {count} #\{n}"),
          "zh-Hans": Json::string("数量 {count} #\{n}"),
          "ja": Json::string("件数 {count} #\{n}"),
          "ar": Json::string("العدد {count} #\{n}"),
        }),
      }),
    ]),
  }).stringify()
  guard @i18n.parse_strings(raw) is Ok(spec) else { return false }
  guard @i18n.audit_strings(spec) is Ok(_) else { return false }
  let sw1 = @i18n.emit_swift(spec)
  let sw2 = @i18n.emit_swift(spec)
  let kt1 = @i18n.emit_kotlin(spec)
  let kt2 = @i18n.emit_kotlin(spec)
  let lp1 = @i18n.emit_apple_lproj(spec)
  let lp2 = @i18n.emit_apple_lproj(spec)
  let ar1 = @i18n.emit_android_res(spec)
  let ar2 = @i18n.emit_android_res(spec)
  let mb1 = @i18n.emit_moonbit(spec)
  let mb2 = @i18n.emit_moonbit(spec)
  let ts1 = @i18n.emit_ts(spec)
  let ts2 = @i18n.emit_ts(spec)
  let xc1 = @i18n.emit_xcstrings(spec)
  let xc2 = @i18n.emit_xcstrings(spec)
  sw1 == sw2 &&
  kt1 == kt2 &&
  lp1 == lp2 &&
  ar1 == ar2 &&
  mb1 == mb2 &&
  ts1 == ts2 &&
  xc1 == xc2 &&
  sw1.contains("Bundle.main.localizedString") &&
  kt1.contains("stringResource(R.string.screen_") &&
  kt1.contains("context.getString(R.string.screen_") &&
  lp1.length() == 4 &&
  ar1.length() == 4
}

///|
test "quickcheck i18n emitters are deterministic and emit all targets" {
  @qc.quick_check_fn(
    prop_i18n_emitters_deterministic,
    max_success=100,
    max_size=20,
  )
}

///|
fn prop_parse_strings_never_panics(garbage : String) -> Bool {
  if garbage.contains("\"name\"") {
    return true
  }
  @i18n.parse_strings(garbage) is Err(_)
}

///|
test "quickcheck parse_strings rejects arbitrary malformed inputs without panicking" {
  @qc.quick_check_fn(
    prop_parse_strings_never_panics,
    max_success=100,
    max_size=30,
  )
}

///|
fn prop_placeholder_parity_enforced(include_zh_param : Bool) -> Bool {
  let zh_val = if include_zh_param { "你好 {name}" } else { "你好" }
  let raw = Json::object({
    "name": Json::string("Parity"),
    "default_locale": Json::string("en"),
    "locales": Json::array([Json::string("en"), Json::string("zh-Hans")]),
    "entries": Json::array([
      Json::object({
        "key": Json::string("auth.hello"),
        "params": Json::array([
          Json::object({
            "name": Json::string("name"),
            "type": Json::string("string"),
          }),
        ]),
        "values": Json::object({
          "en": Json::string("Hello {name}"),
          "zh-Hans": Json::string(zh_val),
        }),
      }),
    ]),
  }).stringify()
  guard @i18n.parse_strings(raw) is Ok(spec) else { return false }
  match @i18n.audit_strings(spec) {
    Ok(_) => include_zh_param
    Err(_) => !include_zh_param
  }
}

///|
test "quickcheck audit_strings enforces placeholder parity across locales" {
  @qc.quick_check_fn(
    prop_placeholder_parity_enforced,
    max_success=32,
    max_size=5,
  )
}
