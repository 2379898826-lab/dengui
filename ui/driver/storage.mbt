///|
// Flush is explicit. A restart with unflushed writes models interruption.
// Neither command accesses the machine's local storage.
fn[Model, Event] Driver::flush_storage(
  self : Driver[Model, Event],
  input : Json,
) -> Json {
  guard input is Object(fields) &&
    integer(fields.get("max_steps").unwrap_or(1000), 1, 10000) is Some(limit) else {
    return self.error("expected max_steps in 1..10000")
  }
  let result = self.storage.flush(self.core, self.records, max_steps=limit, on_step=step => {
    self.clock.record(step)
    self.render_step(step)
  })
  let state = match result {
    Ok(_) => self.session.command({ "cmd": "state" })
    Err(message) => self.error(message)
  }
  if state is Object(fields) {
    fields["processed"] = Json(self.storage.processed())
  }
  state
}

///|
// Keep the environment, historical audit and committed records. Reuse the
// session counter so stale UI actions cannot target a fresh request with
// the same numeric ID. Validate the new mount before discarding the old one.
fn[Model, Event] Driver::restart(self : Driver[Model, Event]) -> Json {
  guard self.factory is Some(create) else {
    return self.error("restart requires a fresh core factory")
  }
  let core = create()
  let initial = core.set_env(self.core.environment())
  guard initial.slices.get(self.key) is Some(screen) else {
    return self.error(
      "restart requires a fresh core with the configured UI slice",
    )
  }
  if @ui.UiSession::new().present_json(screen) is Err(_) {
    return self.error("invalid initial UI on restart")
  }
  self.session.clear()
  self.clock = @testing.VirtualClock::new()
  self.storage = @testing.StorageQueue::new()
  self.core = core
  if self.present(initial) is Err(message) {
    return self.error(message)
  }
  self.session.command({ "cmd": "state" })
}
