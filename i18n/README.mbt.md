# `dengui/i18n`

Pure-MoonBit build-time localization auditor and multi-platform compiler (`Apple .lproj/Localizable.strings`, `.xcstrings`, `Swift 6`, `Android strings.xml`, `Jetpack Compose / Context Kotlin`, `MoonBit`, and `TypeScript`).

## Example

```mbt check
///|
test "parse, audit, and emit cross-platform strings" {
  let raw =
    #|{
    #|  "name": "Demo",
    #|  "default_locale": "en",
    #|  "locales": ["en", "zh-Hans"],
    #|  "entries": [
    #|    {
    #|      "key": "auth.greeting",
    #|      "params": [{ "name": "name", "type": "string" }],
    #|      "values": {
    #|        "en": "Hello, {name}",
    #|        "zh-Hans": "你好，{name}"
    #|      }
    #|    }
    #|  ]
    #|}
  let spec = match @i18n.parse_strings(raw) {
    Ok(s) => s
    Err(e) => fail(e)
  }
  match @i18n.audit_strings(spec) {
    Ok(summary) => {
      inspect(summary.entry_count, content="1")
      inspect(summary.locale_count, content="2")
    }
    Err(errs) => fail(errs.join("; "))
  }
  assert_true(@i18n.emit_swift(spec).contains("Bundle.main.localizedString"))
  assert_true(
    @i18n.emit_kotlin(spec).contains("stringResource(R.string.auth_greeting"),
  )
}
```
