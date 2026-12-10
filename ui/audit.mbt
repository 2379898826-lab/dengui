///| Static verification, i18n key collection, and action lookup helpers for `dengui/ui`.

///|
fn text_is_empty(text : UiText) -> Bool {
  match text {
    Literal(s) => s.trim() == ""
    Key(k, _) => k.trim() == ""
  }
}

///|
fn push_key_from_text(
  text : UiText,
  out : Array[String],
  seen : Map[String, Bool],
) -> Unit {
  match text {
    Key(k, _) =>
      if !seen.contains(k) {
        seen[k] = true
        out.push(k)
      }
    Literal(_) => ()
  }
}

///|
fn collect_keys_opt_text(
  opt : UiText?,
  out : Array[String],
  seen : Map[String, Bool],
) -> Unit {
  if opt is Some(t) {
    push_key_from_text(t, out, seen)
  }
}

///|
fn collect_keys_action(
  action : UiAction,
  out : Array[String],
  seen : Map[String, Bool],
) -> Unit {
  if action.confirm is Some(c) {
    push_key_from_text(c.title, out, seen)
    collect_keys_opt_text(c.body, out, seen)
    push_key_from_text(c.confirm_label, out, seen)
    collect_keys_opt_text(c.cancel_label, out, seen)
  }
}

///|
fn collect_keys_button(
  btn : UiButton,
  out : Array[String],
  seen : Map[String, Bool],
) -> Unit {
  push_key_from_text(btn.label, out, seen)
  collect_keys_action(btn.action, out, seen)
}

///|
fn collect_keys_section(
  sec : UiSection,
  out : Array[String],
  seen : Map[String, Bool],
) -> Unit {
  collect_keys_opt_text(sec.header, out, seen)
  collect_keys_opt_text(sec.footer, out, seen)
  for item in sec.items {
    match item {
      Hero(h) => {
        push_key_from_text(h.title, out, seen)
        collect_keys_opt_text(h.subtitle, out, seen)
        if h.primary_action is Some(b) {
          collect_keys_button(b, out, seen)
        }
        if h.secondary_action is Some(b) {
          collect_keys_button(b, out, seen)
        }
      }
      Row(title~, subtitle~, value~, ..) => {
        push_key_from_text(title, out, seen)
        collect_keys_opt_text(subtitle, out, seen)
        collect_keys_opt_text(value, out, seen)
      }
      ActionRow(title~, subtitle~, value~, accessory~, action~, ..) => {
        push_key_from_text(title, out, seen)
        collect_keys_opt_text(subtitle, out, seen)
        collect_keys_opt_text(value, out, seen)
        if accessory is Badge(btext) {
          push_key_from_text(btext, out, seen)
        }
        collect_keys_action(action, out, seen)
      }
      Toggle(title~, subtitle~, action~, ..) => {
        push_key_from_text(title, out, seen)
        collect_keys_opt_text(subtitle, out, seen)
        collect_keys_action(action, out, seen)
      }
      Picker(title~, options~, ..) => {
        push_key_from_text(title, out, seen)
        for opt in options {
          push_key_from_text(opt.label, out, seen)
          collect_keys_action(opt.action, out, seen)
        }
      }
      Banner(b) => {
        push_key_from_text(b.text, out, seen)
        collect_keys_opt_text(b.retry_label, out, seen)
        if b.retry_action is Some(a) {
          collect_keys_action(a, out, seen)
        }
      }
      MetricStrip(items~, ..) =>
        for m in items {
          push_key_from_text(m.label, out, seen)
          push_key_from_text(m.value, out, seen)
        }
      Button(b) => collect_keys_button(b, out, seen)
      EmptyState(title~, body~, action~, ..) => {
        push_key_from_text(title, out, seen)
        push_key_from_text(body, out, seen)
        if action is Some(b) {
          collect_keys_button(b, out, seen)
        }
      }
      Divider => ()
    }
  }
}

///|
/// Collect all distinct `UiText::Key` keys referenced anywhere in `screen` (including sheets).
pub fn collect_i18n_keys(screen : UiScreen) -> Array[String] {
  let out : Array[String] = []
  let seen : Map[String, Bool] = Map([])
  push_key_from_text(screen.title, out, seen)
  for sec in screen.sections {
    collect_keys_section(sec, out, seen)
  }
  for sheet in screen.sheets {
    push_key_from_text(sheet.title, out, seen)
    for sec in sheet.sections {
      collect_keys_section(sec, out, seen)
    }
  }
  out
}

///|
fn action_matches_event(action : UiAction, event_type : String) -> Bool {
  match action.event_json {
    Some(Object(m)) =>
      match m.get("type") {
        Some(String(t)) => t == event_type
        _ => false
      }
    _ => false
  }
}

///|
fn find_action_in_sections(
  sections : Array[UiSection],
  event_type : String,
) -> UiAction? {
  for sec in sections {
    for item in sec.items {
      match item {
        Hero(h) => {
          if h.primary_action is Some(b) &&
            action_matches_event(b.action, event_type) {
            return Some(b.action)
          }
          if h.secondary_action is Some(b) &&
            action_matches_event(b.action, event_type) {
            return Some(b.action)
          }
        }
        ActionRow(action~, ..) =>
          if action_matches_event(action, event_type) {
            return Some(action)
          }
        Toggle(action~, ..) =>
          if action_matches_event(action, event_type) {
            return Some(action)
          }
        Picker(options~, ..) =>
          for opt in options {
            if action_matches_event(opt.action, event_type) {
              return Some(opt.action)
            }
          }
        Banner(b) =>
          if b.retry_action is Some(a) && action_matches_event(a, event_type) {
            return Some(a)
          }
        Button(b) =>
          if action_matches_event(b.action, event_type) {
            return Some(b.action)
          }
        EmptyState(action=Some(b), ..) =>
          if action_matches_event(b.action, event_type) {
            return Some(b.action)
          }
        _ => ()
      }
    }
  }
  None
}

///|
/// Find the first `UiAction` in `screen` (or its sheets) dispatching `{"type": event_type}`.
pub fn find_action(screen : UiScreen, event_type : String) -> UiAction? {
  if find_action_in_sections(screen.sections, event_type) is Some(a) {
    return Some(a)
  }
  for sheet in screen.sheets {
    if find_action_in_sections(sheet.sections, event_type) is Some(a) {
      return Some(a)
    }
  }
  None
}

///|
fn audit_action_valid(
  action : UiAction,
  sheet_ids : Map[String, Bool],
  ctx : String,
  errors : Array[String],
) -> Unit {
  if action.event_json is None &&
    action.open_sheet is None &&
    !action.dismiss_sheet {
    errors.push(ctx + ": action must dispatch an event or open/dismiss a sheet")
  }
  if action.open_sheet is Some(sid) && !sheet_ids.contains(sid) {
    errors.push(ctx + ": open_sheet references unknown sheet '" + sid + "'")
  }
}

///|
fn audit_button(
  btn : UiButton,
  sheet_ids : Map[String, Bool],
  ctx : String,
  errors : Array[String],
) -> Unit {
  let bctx = ctx + ".button(" + btn.id + ")"
  if btn.role is Destructive && btn.action.confirm is None {
    errors.push(bctx + ": destructive button missing confirm dialog")
  }
  audit_action_valid(btn.action, sheet_ids, bctx, errors)
}

///|
fn audit_sections(
  sections : Array[UiSection],
  sheet_ids : Map[String, Bool],
  scope : String,
  errors : Array[String],
) -> Unit {
  for sec in sections {
    let sctx = scope + ".section(" + sec.id + ")"
    if sec.items.is_empty() {
      errors.push(sctx + ": empty section is disallowed")
    }
    for item in sec.items {
      match item {
        Hero(h) => {
          let hctx = sctx + ".hero(" + h.id + ")"
          if h.primary_action is Some(b) {
            audit_button(b, sheet_ids, hctx, errors)
          }
          if h.secondary_action is Some(b) {
            audit_button(b, sheet_ids, hctx, errors)
          }
        }
        ActionRow(id~, tone~, action~, ..) => {
          let rctx = sctx + ".action_row(" + id + ")"
          if tone is Destructive && action.confirm is None {
            errors.push(
              rctx + ": destructive action_row missing confirm dialog",
            )
          }
          audit_action_valid(action, sheet_ids, rctx, errors)
        }
        Toggle(id~, action~, ..) =>
          audit_action_valid(
            action,
            sheet_ids,
            sctx + ".toggle(" + id + ")",
            errors,
          )
        Picker(id~, selected~, options~, ..) => {
          let pctx = sctx + ".picker(" + id + ")"
          if options.length() < 2 {
            errors.push(pctx + ": picker must have at least 2 options")
          }
          let mut found = false
          for opt in options {
            if opt.value == selected {
              found = true
            }
            audit_action_valid(
              opt.action,
              sheet_ids,
              pctx + ".option(" + opt.value + ")",
              errors,
            )
          }
          if !found {
            errors.push(
              pctx + ": selected value '" + selected + "' not found in options",
            )
          }
        }
        Banner(b) =>
          if b.retry_action is Some(a) {
            audit_action_valid(
              a,
              sheet_ids,
              sctx + ".banner(" + b.id + ")",
              errors,
            )
          }
        Button(b) => audit_button(b, sheet_ids, sctx, errors)
        EmptyState(action=Some(b), ..) =>
          audit_button(b, sheet_ids, sctx + ".empty_state", errors)
        _ => ()
      }
    }
  }
}

///|
/// Verify structural and UX safety invariants on a `UiScreen`.
/// Returns an empty array when valid, or human-readable violation strings.
pub fn audit_safety(screen : UiScreen) -> Array[String] {
  let errors : Array[String] = []
  if text_is_empty(screen.title) {
    errors.push("screen(" + screen.id + "): empty title")
  }
  let sheet_ids : Map[String, Bool] = Map([])
  for sheet in screen.sheets {
    sheet_ids[sheet.id] = true
  }
  audit_sections(
    screen.sections,
    sheet_ids,
    "screen(" + screen.id + ")",
    errors,
  )
  for sheet in screen.sheets {
    if text_is_empty(sheet.title) {
      errors.push("sheet(" + sheet.id + "): empty title")
    }
    audit_sections(sheet.sections, sheet_ids, "sheet(" + sheet.id + ")", errors)
  }
  errors
}
