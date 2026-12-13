///|
/// A controlled, single-line plain text field. Return the latest text in
/// your screen slice after each edit. Use distinct IDs for distinct intents.
/// Example: `@ui.text_field("query", Literal("Search"), model.query)`.
pub fn text_field(
  id : String,
  title : UiText,
  value : String,
  placeholder? : UiText,
  disabled~ : Bool = false,
) -> UiItem {
  TextField(id~, title~, value~, placeholder~, disabled~)
}

///|
/// A controlled multiline editor. Bounds limit the visible height in lines.
/// Text beyond the last visible line scrolls. All edits use LF line breaks.
/// Supply `on_edit_area` to `app` to map edits to typed events.
pub fn text_area(
  id : String,
  title : UiText,
  value : String,
  placeholder? : UiText,
  disabled~ : Bool = false,
  min_lines~ : Int32 = 3,
  max_lines~ : Int32 = 8,
) -> UiItem {
  let min_lines = min_lines.clamp(min=1, max=64)
  let max_lines = max_lines.clamp(min=min_lines.max(2), max=64)
  TextArea(
    id~,
    title~,
    value=normalize_lines(value),
    placeholder~,
    disabled~,
    min_lines~,
    max_lines~,
  )
}

///|
fn normalize_lines(value : String) -> String {
  guard value.contains("\r") else { return value }
  value.replace_all(old="\r\n", new="\n").replace_all(old="\r", new="\n")
}

///|
fn single_line(value : String) -> Bool {
  !value.contains("\n") && !value.contains("\r")
}

///|
fn text_edit(id : String, value : String, multiline~ : Bool) -> Json {
  let marker = if multiline { "$dengui_text_area" } else { "$dengui_text" }
  let value = if multiline { normalize_lines(value) } else { value }
  Json::object(
    Map([(marker, Json::object({ "id": Json(id), "value": Json(value) }))]),
  )
}

///|
/// Decode a form's text edits and ordinary typed events in one AppSpec.
/// Check field IDs here and enforce model-dependent permissions in update.
///
/// ```mbt check
/// test {
///   let result : Result[String, String] = @ui.decode_form_event(
///     { "$dengui_text": { "id": "query", "value": "月" } },
///     (id, text) => if id == "query" { Ok(text) } else { Err("unknown field") },
///   )
///   assert_eq(result, Ok("月"))
/// }
/// ```
pub fn[Event : FromJson] decode_form_event(
  input : Json,
  on_edit : (String, String) -> Result[Event, String],
  on_edit_area? : (String, String) -> Result[Event, String],
) -> Result[Event, String] {
  let multiline = input is { "$dengui_text_area": _, .. }
  guard multiline || input is { "$dengui_text": _, .. } else {
    return decode_event(input)
  }
  let marker = if multiline { "$dengui_text_area" } else { "$dengui_text" }
  guard input is Object(envelope) &&
    envelope.length() == 1 &&
    envelope.get(marker) is Some(Object(edit)) &&
    edit.length() == 2 &&
    edit.get("id") is Some(String(id)) &&
    edit.get("value") is Some(String(value)) &&
    id.trim() != "" else {
    return Err("invalid text edit")
  }
  if multiline {
    guard on_edit_area is Some(edit_area) else {
      return Err("unexpected multiline edit")
    }
    return edit_area(id, normalize_lines(value))
  }
  guard single_line(value) else { return Err("invalid text edit") }
  on_edit(id, value)
}
