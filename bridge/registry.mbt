///|
/// Process-level type-erased registry connecting any `@core.AppSpec[Model, Event]`
/// to the 6-function foreign ABI (`snapshot`, `dispatch`, `resolve`, `set_env`,
/// `debug`, plus app-supplied `setup`). Target-independent: compiles identically
/// for native C-ABI and JS ESM.
priv struct Binding {
  snapshot : () -> String
  dispatch : (String) -> String
  resolve : (Int32, String) -> String
  set_env : (String) -> String
  debug : (String) -> String
  read_rows : (String, Int32, Int32, Int32) -> Json
}

///|
let current : Ref[Binding?] = { val: None, }

///|
fn unregistered() -> Json {
  Json::object({
    "version": Json::number(2.0),
    "ok": Json::boolean(false),
    "error": Json::string("no dengui app registered"),
  })
}

///|
fn unregistered_json() -> String {
  unregistered().stringify()
}

///|
/// Register an application specification as the active process runtime.
/// Returns the typed `@core.Core` handle for tests and embedders.
pub fn[Model, Event] register(
  spec : @core.AppSpec[Model, Event],
) -> @core.Core[Model, Event] {
  let core = @core.Core::new(spec)
  register_core(core)
  core
}

///|
/// Bind a fresh runtime before its first snapshot. For example, call
/// `@bridge.register_core(@core.Core::with_slices(spec, selectors))`
/// to use dependency-tracked projections through the same six exports.
pub fn[Model, Event] register_core(core : @core.Core[Model, Event]) -> Unit {
  current.val = Some({
    snapshot: () => core.host_step(Snapshot),
    dispatch: input => core.host_step(Dispatch(input)),
    resolve: (id, result) => core.host_step(Resolve(id, result)),
    set_env: env => core.host_step(SetEnvironment(env)),
    debug: fn(command_json) { core.debug_command(command_json) },
    read_rows: fn(key, offset, limit, generation) {
      match core.read_rows(key, offset~, limit~, generation~) {
        Ok(page) => page.to_json_value()
        Err(message) => Json::object({ "ok": false, "error": Json(message) })
      }
    },
  })
}

///|
/// Optional host binding for on-demand slices. Copy the generation from the
/// current descriptor, for example `@bridge.read_rows("feed", 0, 10, 1)`.
pub fn read_rows(
  key : String,
  offset : Int32,
  limit : Int32,
  generation : Int32,
) -> String {
  read_rows_value(key, offset, limit, generation).stringify()
}

///|
/// Same validated page for in-process renderers. Treat the result as
/// immutable. Copy it at the boundary to another runtime.
pub fn read_rows_value(
  key : String,
  offset : Int32,
  limit : Int32,
  generation : Int32,
) -> Json {
  match current.val {
    Some(b) => (b.read_rows)(key, offset, limit, generation)
    None => unregistered()
  }
}

///|
pub fn snapshot() -> String {
  match current.val {
    Some(b) => (b.snapshot)()
    None => unregistered_json()
  }
}

///|
pub fn dispatch(event_json : String) -> String {
  match current.val {
    Some(b) => (b.dispatch)(event_json)
    None => unregistered_json()
  }
}

///|
pub fn resolve(effect_id : Int32, result_json : String) -> String {
  match current.val {
    Some(b) => (b.resolve)(effect_id, result_json)
    None => unregistered_json()
  }
}

///|
pub fn set_env(env_json : String) -> String {
  match current.val {
    Some(b) => (b.set_env)(env_json)
    None => unregistered_json()
  }
}

///|
pub fn debug(command_json : String) -> String {
  match current.val {
    Some(b) => (b.debug)(command_json)
    None => unregistered_json()
  }
}
