///|
fn sanitize_ident(raw : String, fallback : String) -> String {
  let buf = StringBuilder()
  for ch in raw {
    if (ch >= 'a' && ch <= 'z') || (ch >= 'A' && ch <= 'Z') {
      buf.write_char(ch)
    }
  }
  let out = buf.to_string()
  if out == "" {
    fallback
  } else {
    out
  }
}

///|
fn prop_codegen_valid_and_deterministic(seed : (String, Bool)) -> Bool {
  let tag = sanitize_ident(seed.0, "Feature")
  let name = "Gen" + tag
  let with_banner = seed.1
  let fields : Array[Json] = [
    Json::object({ "name": Json::string("count"), "type": Json::string("int") }),
    Json::object({
      "name": Json::string("tab"),
      "type": Json::string("TabKind"),
    }),
  ]
  if with_banner {
    fields.push(
      Json::object({
        "name": Json::string("banner"),
        "type": Json::string("optional<string>"),
      }),
    )
  }
  let raw = Json::object({
    "name": Json::string(name),
    "enums": Json::array([
      Json::object({
        "name": Json::string("TabKind"),
        "cases": Json::array([Json::string("main"), Json::string("detail")]),
      }),
    ]),
    "structs": Json::array([]),
    "view_model": Json::array(fields),
    "events": Json::array([
      Json::object({
        "name": Json::string("set_tab"),
        "fields": Json::array([
          Json::object({
            "name": Json::string("tab"),
            "type": Json::string("TabKind"),
          }),
        ]),
      }),
    ]),
  }).stringify()
  guard @codegen.parse_schema(raw) is Ok(schema) else { return false }
  let sw1 = @codegen.emit_swift(schema)
  let sw2 = @codegen.emit_swift(schema)
  let ts1 = @codegen.emit_ts(schema)
  let mb1 = @codegen.emit_moonbit(schema)
  let kt1 = @codegen.emit_kotlin(schema)
  let kt2 = @codegen.emit_kotlin(schema)
  sw1 == sw2 &&
  kt1 == kt2 &&
  sw1.contains(name + "ViewModel") &&
  ts1.contains(name + "ViewModel") &&
  mb1.contains(name + "ViewModel") &&
  kt1.contains("data class " + name + "ViewModel") &&
  kt1.contains("sealed interface " + name + "Event") &&
  mb1.contains("decode_event")
}

///|
test "quickcheck codegen emitters are deterministic and well-typed" {
  @qc.quick_check_fn(
    prop_codegen_valid_and_deterministic,
    max_success=100,
    max_size=20,
  )
}

///|
fn prop_parse_schema_never_panics(garbage : String) -> Bool {
  if garbage.contains("\"view_model\"") {
    return true
  }
  @codegen.parse_schema(garbage) is Err(_)
}

///|
test "quickcheck parse_schema rejects arbitrary malformed input cleanly" {
  @qc.quick_check_fn(
    prop_parse_schema_never_panics,
    max_success=100,
    max_size=30,
  )
}

///|
fn prop_kotlin_companion_enum_never_collides(seed : (String, String)) -> Bool {
  let c1 = sanitize_ident(seed.0, "wire").to_lower()
  let c2 = sanitize_ident(seed.1, "codec").to_lower()
  let cases_str : Array[String] = ["companion"]
  let seen : Map[String, Bool] = { "Companion": true }
  for candidate in [c1, c2] {
    let pascal = @codegen.to_pascal_case(candidate)
    if pascal != "" && !seen.contains(pascal) {
      seen[pascal] = true
      cases_str.push(candidate)
    }
  }
  let raw = Json::object({
    "name": Json::string("PropComp"),
    "enums": Json::array([
      Json::object({
        "name": Json::string("RoleKind"),
        "cases": Json::array(cases_str.map(Json::string)),
      }),
    ]),
    "structs": Json::array([]),
    "view_model": Json::array([
      Json::object({
        "name": Json::string("role"),
        "type": Json::string("RoleKind"),
      }),
    ]),
    "events": Json::array([]),
  }).stringify()
  guard @codegen.parse_schema(raw) is Ok(schema) else { return false }
  let kt = @codegen.emit_kotlin(schema)
  if !kt.contains("  Companion(\"companion\")") {
    return false
  }
  // Enum must not declare an unnamed companion object when Companion is a case
  if kt.contains("  companion object {\n    fun fromWire") {
    return false
  }
  // Chosen companion object name must not collide with any enum entry
  for entry_pascal, _ in seen {
    if kt.contains("  companion object " + entry_pascal + " {") {
      return false
    }
  }
  kt.contains("  companion object ") &&
  kt.contains("    fun fromWire(raw: String): RoleKind?")
}

///|
test "quickcheck kotlin enum with companion case picks non-colliding companion object" {
  @qc.quick_check_fn(
    prop_kotlin_companion_enum_never_collides,
    max_success=100,
    max_size=20,
  )
}
