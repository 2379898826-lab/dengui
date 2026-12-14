///|
/// Appearance for interactive items inside a composition. Automatic with no
/// custom content keeps the host's existing native control.
pub(all) enum UiControlStyle {
  Automatic
  Plain
  Outlined
  Filled
}

///|
/// Read-only input to the content builder. A picker invokes the builder
/// once per option. Only the original semantic item supplies actions.
pub struct UiControlLabel {
  id : String
  title : UiText
  value : String?
  selected : Bool
  disabled : Bool
}

///|
/// Reuse the localized name. Label contents are scoped to their control.
pub fn UiControlLabel::label(self : UiControlLabel) -> UiNode {
  text(self.id, self.title, weight=if self.selected { 650 } else { 500 })
}

///|
#derive(FromJson, ToJson)
priv struct ControlSpec {
  style : String
  vertical : Bool
}

///|
fn UiItem::control_labels(self : UiItem) -> Array[UiControlLabel] {
  match self {
    Button(b) =>
      [
        {
          id: b.id,
          title: b.label,
          value: None,
          selected: false,
          disabled: b.disabled,
        },
      ]
    Toggle(id~, title~, checked~, ..) =>
      [{ id, title, value: None, selected: checked, disabled: false, }]
    Picker(id~, options~, selected~, ..) =>
      options.map(option => UiControlLabel::{
        id,
        title: option.label,
        value: Some(option.value),
        selected: option.value == selected,
        disabled: false,
      })
    _ => []
  }
}

///|
/// Apply a preset to an item containing a button, toggle or picker.
pub fn UiNode::style(self : UiNode, style : UiControlStyle) -> UiNode {
  let name = match style {
    Automatic => "automatic"
    Plain => "plain"
    Outlined => "outlined"
    Filled => "filled"
  }
  let control = if name == "automatic" && self.children.is_empty() {
    None
  } else {
    Some(ControlSpec::{
      style: name,
      vertical: self.spec.control.map(c => c.vertical).unwrap_or(false),
    })
  }
  { ..self, spec: { ..self.spec, control, }, }
}

///|
/// Replace only the visible label. Use passive text, images and layouts.
/// Picker labels follow the original option order, horizontally by default.
pub fn UiNode::content(
  self : UiNode,
  build : (UiControlLabel) -> UiNode,
  vertical~ : Bool = false,
  gap~ : Int32 = 8,
) -> UiNode {
  guard self.spec.kind == "item" && self.leaf is Some(item) else {
    return { ..self, spec: { ..self.spec, kind: "invalid", }, }
  }
  let labels = item.control_labels()
  guard !labels.is_empty() && labels.length() < 512 else {
    return { ..self, spec: { ..self.spec, kind: "invalid", }, }
  }
  let style = self.spec.control.map(c => c.style).unwrap_or("automatic")
  {
    ..self,
    children: labels.map(build),
    spec: {
      ..self.spec,
      gap: gap.clamp(min=0, max=512),
      control: Some({ style, vertical, }),
    },
  }
}

///|
fn ControlSpec::valid(self : ControlSpec, item : UiItem, count : Int32) -> Bool {
  guard self.style is ("automatic" | "plain" | "outlined" | "filled") else {
    return false
  }
  let size = match item {
    Button(b) if !text_is_empty(b.label) => 1
    Toggle(title~, ..) if !text_is_empty(title) => 1
    Picker(title~, options~, ..) if !text_is_empty(title) &&
      options.length() >= 2 &&
      options.iter().all(o => !text_is_empty(o.label)) => options.length()
    _ => return false
  }
  count == size || (count == 0 && self.style != "automatic")
}
