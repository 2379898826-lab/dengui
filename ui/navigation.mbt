///|
/// Navigation destinations are ordinary buttons in a dedicated section.
/// That keeps event validation, localized labels and non-adaptive hosts on
/// the same path as any other action.
pub struct UiNavigation {
  priv section : UiSection
  priv spec : NavigationSpec
}

///|
#derive(FromJson, ToJson)
priv struct NavigationSpec {
  section : String
  selected : String
  rail_width : Int32
}

///|
/// A typed destination. The reducer owns selection and may decline a change.
/// Use `ui_button` directly for an action with a confirmation.
pub fn[Event : ToJson] destination(
  id : String,
  label : UiText,
  event : Event,
  icon? : UiIcon,
  disabled~ : Bool = false,
) -> UiButton {
  ui_button(id, label, ui_event(event), icon~, disabled~)
}

///|
/// Choose between a bottom bar and a leading rail using the safe viewport.
/// The rail grows with the text size. The remaining space belongs to the
/// page, including both panes of a split detail.
pub fn navigation_rail_width(env : @core.Environment) -> Int32 {
  rail_width_for(env.safe_width(), env.font_scale)
}

///|
fn rail_width_for(width : Double, scale : Double) -> Int32 {
  let scale = scale.max(1.0)
  // Leave room for the default 804-unit list/detail pair before moving
  // the bar to the leading edge, so widening a tablet keeps both panes.
  if width >= 1024.0 * scale {
    (208.0 * scale).ceil().min(320.0).to_int()
  } else {
    0
  }
}

///|
/// Define the main destinations once for the built-in renderers. Provide
/// a distinct section ID and a stable button ID per destination. One
/// enabled destination must match `selected`. Keep this ID in your model
/// so a resize or a renderer change never dispatches a navigation event.
///
/// `@ui.navigation("routes", Literal("Library"), destinations, selected~, env~)`
pub fn navigation(
  id : String,
  title : UiText,
  destinations : Array[UiButton],
  selected~ : String,
  env~ : @core.Environment,
) -> UiNavigation {
  let items = destinations.map(b => {
    let role : UiButtonRole = match b.role {
      Destructive => Destructive
      _ if b.id == selected => Primary
      _ => Plain
    }
    UiItem::Button({ ..b, role, })
  })
  {
    section: ui_section(id, items, header=Some(title)),
    spec: { section: id, selected, rail_width: navigation_rail_width(env), },
  }
}

///|
/// The first group remains a normal one-section stack on older hosts.
/// Validate the extension before installing it or replacing live controls.
fn UiLayout::check_navigation(self : UiLayout) -> Result[Unit, String] {
  guard self.navigation is Some(nav) else { return Ok(()) }
  guard self.groups.get(0) is Some({ count: 1, columns: 1, .. }) &&
    self.screen.sections.get(0) is Some(section) &&
    nav.section == section.id &&
    section.header is Some(label) &&
    !text_is_empty(label) &&
    section.footer is None &&
    section.items.length() >= 2 &&
    (nav.rail_width == 0 || (nav.rail_width >= 208 && nav.rail_width <= 320)) else {
    return Err("invalid navigation section")
  }
  let mut found = false
  for item in section.items {
    guard item is Button(b) && b.role != Destructive && !text_is_empty(b.label) else {
      return Err("expected a labeled navigation destination")
    }
    if b.id == nav.selected {
      guard !b.disabled && !found else {
        return Err("expected one enabled navigation selection")
      }
      found = true
    }
  }
  if found {
    Ok(())
  } else {
    Err("missing navigation selection")
  }
}
