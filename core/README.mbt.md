# Incremental ViewModel slices

Use `Core::with_slices` when profiling shows that a small edit rebuilds
an unrelated list. Keep cheap or dynamic slices in `AppSpec.view_slices`.
Each `Slice::select` describes an immutable input and a pure renderer.
MoonBit checks the renderer against the selected type. The runtime compares
inputs using `Eq` and skips rendering and encoding when they match.

This example keeps the summary stable while the draft changes. Run it with
`moon test core --target native --deny-warn` or substitute `js` or `wasm-gc`.

```mbt check
///|
test "edit a draft without rendering the summary" {
  let spec : @core.AppSpec[(Int32, String), String] = @core.AppSpec::new(
    init=fn() { @core.pure((42, "")) },
    update=fn(text, model) { @core.pure((model.0, text)) },
    view_model=fn(_, _) { Json::null() },
    view_slices=fn(model, _) { { "draft": Json::string(model.1) } },
    decode_event=fn(input) {
      match input {
        String(text) => Ok(text)
        _ => Err("expected draft text")
      }
    },
  )
  let core = @core.Core::with_slices(
    spec,
    {
      "summary": @core.Slice::select(
        fn(model, env) { (model.0, env.is_compact()) },
        fn(input) {
          let (count, compact) = input
          Json::string(
            if compact {
              count.to_string()
            } else {
              "\{count} messages"
            },
          )
        },
      ),
    },
    mirror=true,
  )
  assert_eq(core.snapshot().changed_slices, ["draft", "summary"])
  assert_eq(core.dispatch("hello").changed_slices, ["draft"])
  let step = core.set_env_json("{\"viewport_width\":390}")
  assert_eq(step.changed_slices, ["summary"])
  assert_eq(step.slices["summary"], Json::string("42"))
  assert_eq(
    @core.json_path(step.view_model, "draft"),
    Some(Json::string("hello")),
  )
}
```

## Choosing dependencies

- Include every fact the renderer reads. If formatting depends on locale,
  select `env.locale` alongside the data. A changed input that renders to
  identical JSON produces no delta.
- Keep selected values, emitted JSON and events immutable. For large lists
  updated by replacement, the [chat example](../demos/chat_realtime/chat_realtime.mbt)
  uses array identity in its input equality. Never edit such arrays in place.
  A small revision counter also works if every relevant write advances it.
- Tracked keys are fixed and override dynamic keys of the same name. Omit
  these names from `view_slices` to avoid wasted work. Remove dynamic slices
  by omitting their keys. The host interprets a top-level null as deletion.
- By default `spec.view_model` still supplies the root. With `mirror=true`
  the root contains every current slice and the runtime skips that callback.
  The v2 wire format still sends the full root on each changed step. For
  very large screens keep the root small and subscribe to slices directly.

## Store part of a model

`AppSpec::with_storage` adds an initial read and serialized saves. The
application still owns its event format and business logic. A persisted
value needs `Eq`, `FromJson` and `ToJson`. Use immutable values so an edit
cannot mutate the checkpoint shared with an earlier request.

```mbt check
///|
test "restore only the text, keeping the latest active tab" {
  let spec : @core.AppSpec[(String, Int32), Int32] = @core.AppSpec::new(
    init=() => @core.pure(("", 0)),
    update=(tab, m) => @core.pure((m.0, tab)),
    view_model=(m, _) => Json(m),
    decode_event=_ => Err("typed events only"),
  )
  let draft : @core.Storage[(String, Int32), String] = @core.storage(
    "editor.draft",
    select=m => m.0,
    restore=(m, text) => (text, m.1),
  )
  let core = @core.Core::new(spec.with_storage(draft))
  let read = core.snapshot().effects[0]
  ignore(core.dispatch(@core.StoredEvent::send(2)))
  let step = core
    .resolve_checked(read.id, kind="storage.get", {
      "ok": true,
      "found": true,
      "value": "{\"version\":1,\"data\":\"moon\"}",
    })
    .unwrap()
  assert_eq(core.model().model, ("moon", 2))
  assert_eq(core.model().status, Ready)
  assert_true(step.effects.is_empty())
}
```

Use `@core.local_state("key")` when the whole model is appropriate to
save. The wire value is one string containing `{"version":1,"data":...}`.
Allocate one owner per key. Keep existing keys with a different encoding
separate. The default platform stores are Web localStorage, Apple
UserDefaults and Android SharedPreferences. Use them for small, non-sensitive
data. A write acknowledgement means the host accepted the change. Data in
flight may be lost on termination. This API does not coordinate concurrent
tabs, processes, or multiple application instances.

- A missing record leaves defaults alone. A late read preserves transient
  state. Any edit to the selected data wins over a late value, including a
  change followed by a reset. Supply `merge=(initial, saved, current) => ...`
  when independently editable fields need a three-way merge.
- At most one write is pending. Once it completes, the latest selected
  value is compared with the one sent. Unchanged values skip the next save.
- Increase `version` when the data format changes. A `migrate` callback
  receives an older positive version and the original `Json`. Returning
  `Ok(data)` upgrades the record and schedules a rewrite. A newer version,
  missing upgrade, or rejected migration yields `UnsupportedVersion`.
- Route an application event to `Retry` with `storage_action` to reread a
  failed record or retry the latest failed save. Ordinary edits stay in
  memory during failures. `ReplaceInvalid` permits explicit replacement
  only after `InvalidRecord`. It cannot overwrite an unsupported version.
  A blank key or nonpositive version yields `InvalidConfiguration`.

See the [typed editor](../ui/driver/fixtures/storage/storage.mbt) and
[restart tests](../testing/storage_test.mbt) for complete examples.

## Host and test integration

`Core::host_step` accepts `Snapshot`, `Dispatch(json)`, `Resolve(id, json)`
and `SetEnvironment(json)`. It returns a v2 string in the same call that
advances the runtime, while the encoded projections still match that
revision. The built-in bridge uses this path automatically. For a retained
typed result, use `StepResult::to_json_string` to encode that result even
after later steps have run. See the [equivalence tests](./wire_test.mbt).

Pass a fresh runtime to `@bridge.register_core(core)` for a host or
`@testing.TestApp::from_core(core)` for headless tests. Each takes its
own instance. Definitions can be reused across instances without sharing
cached inputs. The [debug protocol](../docs/agent-native-v2.md) exposes
the current slice names, payload lengths, paths and cache counters.
