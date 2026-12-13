///|
/// A single state-changing host call. Payloads use the same JSON dialect
/// as the bridge, including batched dispatch and row actions.
pub(all) enum HostRequest {
  Snapshot
  Dispatch(String)
  Resolve(Int32, String)
  SetEnvironment(String)
}

///|
/// Run a request and encode the v2 reply before another step can advance
/// the core. This reuses the exact JSON retained for change detection.
/// Use the typed methods and StepResult::to_json_string for detached steps.
pub fn[Model, Event] Core::host_step(
  self : Core[Model, Event],
  request : HostRequest,
) -> String {
  let step = match request {
    Snapshot => self.snapshot()
    Dispatch(input) =>
      match self.dispatch_json(input) {
        Ok(step) => step
        Err(message) =>
          return Json::object({
            "version": 2,
            "ok": false,
            "error": Json(message),
          }).stringify()
      }
    Resolve(id, result) => self.resolve(id, result)
    SetEnvironment(env) => self.set_env_json(env)
  }
  // Keep fields and order identical to StepResult::to_json_value. Only
  // generated JSON fragments can be inserted directly. Arbitrary input,
  // including slice names, always goes through the JSON encoder.
  let pieces = [
    "{\"version\":2,\"rev\":",
    step.rev.to_string(),
    ",\"changed\":",
    step.changed.to_string(),
    ",\"effects\":",
    if step.effects.is_empty() {
      "[]"
    } else {
      Json::array(step.effects.map(e => e.to_json_value())).stringify()
    },
    ",\"pending_effects\":",
    step.pending_effects.to_string(),
    ",\"sub_ops\":",
    if step.sub_ops.is_empty() {
      "[]"
    } else {
      Json::array(step.sub_ops.map(op => op.to_json_value())).stringify()
    },
    ",\"active_subscriptions\":",
    step.active_subscriptions.to_string(),
    ",\"changed_slices\":",
    if step.changed_slices.is_empty() {
      "[]"
    } else {
      Json::array(step.changed_slices.map(Json::string)).stringify()
    },
    ",\"slices\":",
  ]
  self.append_slices(pieces, step.slices)
  pieces.push(",\"cancelled_effects\":")
  pieces.push(
    if step.cancelled_effects.is_empty() {
      "[]"
    } else {
      Json::array(
        step.cancelled_effects.map(id => Json::number(id.to_double())),
      ).stringify()
    },
  )
  if step.changed {
    pieces.push(",\"view_model\":")
    if self.mirror && step.view_model is Object(vm) {
      self.append_slices(pieces, vm)
    } else if self.mirror {
      pieces.push(step.view_model.stringify())
    } else {
      pieces.push(self.last_vm_str)
    }
  }
  pieces.push("}")
  pieces.join("")
}

///|
fn[Model, Event] Core::append_slices(
  self : Core[Model, Event],
  pieces : Array[String],
  slices : Map[String, Json],
) -> Unit {
  if slices.is_empty() {
    pieces.push("{}")
    return
  }
  pieces.push("{")
  let mut comma = false
  for key, _ in slices {
    if comma {
      pieces.push(",")
    }
    pieces.push(Json::string(key).stringify())
    pieces.push(":")
    // Removed keys are absent from the cache and encoded as JSON null.
    pieces.push(self.last_slices.get(key).unwrap_or("null"))
    comma = true
  }
  pieces.push("}")
}
