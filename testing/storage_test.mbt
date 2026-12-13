///|
fn storage_spec() -> @core.AppSpec[String, String] {
  @core.AppSpec::new(
    init=() => @core.pure(""),
    update=(event, _) => @core.pure(event),
    view_model=(model, _) => Json(model),
    decode_event=raw => if raw is String(s) { Ok(s) } else { Err("bad event") },
  )
}

///|
test "a fresh process sees committed values only and independent stores remain isolated" {
  let spec = storage_spec().with_storage(@core.local_state("notes"))
  let storage = @testing.MemoryStorage::new()
  let app = @testing.TestApp::start(spec, storage~)
  app.dispatch_json("\"1\"")
  assert_eq(
    app.flush_storage(max_steps=1),
    Err("storage reached max_steps after 1 operations"),
  )
  assert_eq(storage.get("notes"), None)
  assert_eq(app.model().status, Saving)
  app.dispatch_json("\"🪴\"")
  assert_eq(app.flush_storage(), Ok(2))
  app.dispatch_json("\"unconfirmed\"")
  let next = @testing.TestApp::start(spec, storage~)
  assert_eq(next.flush_storage(), Ok(1))
  assert_eq(next.model().model, "🪴")
  assert_eq(next.model().status, Ready)
  let blank = @testing.TestApp::start(
    spec,
    storage=@testing.MemoryStorage::new(),
  )
  assert_eq(blank.flush_storage(), Ok(1))
  assert_eq(blank.model().model, "")
  let manual = @testing.TestApp::start(spec)
  assert_true(manual.flush_storage() is Err(_))
  manual.resolve_storage_get(None)
  assert_eq(manual.model().status, Ready)
}

///|
test "untracked writes, reads and removes keep their effect order, malformed writes fail" {
  let base = storage_spec()
  let storage = @testing.MemoryStorage::new(initial={ "draft": "v0" })
  let app = @testing.TestApp::start(
    {
      ..base,
      init: () => {
        @core.with_effects("", [
          @core.effect_storage_get("draft", data => {
            match data {
              { "value": String(s), .. } => Some(s)
              _ => Some("bad")
            }
          }),
          @core.effect_storage_set("draft", "v1"),
          @core.effect_storage_get("draft", data => {
            match data {
              { "value": String(s), .. } => Some(s)
              _ => Some("bad")
            }
          }),
          @core.effect_storage_remove("draft"),
          @core.effect_storage_get("draft", data => {
            if data is { "found": false, .. } {
              Some("gone")
            } else {
              None
            }
          }),
          @core.effect(
            "storage.set",
            { "key": "draft" },
            on_result=Some(reply => {
              if reply is { "ok": false, .. } {
                Some("invalid")
              } else {
                None
              }
            }),
          ),
          @core.effect(
            "storage.set",
            { "value": "test" },
            on_result=Some(reply => {
              if reply is { "ok": false, .. } {
                Some("rejected")
              } else {
                None
              }
            }),
          ),
          @core.effect(
            "http.request",
            {},
            on_result=Some(_ => Some("unexpected")),
          ),
        ])
      },
      update: (event, model) => @core.pure(model + event),
    },
    storage~,
  )
  assert_true(app.flush_storage(max_steps=0) is Err(_))
  assert_eq(app.flush_storage(), Ok(7))
  assert_eq(app.model(), "v0v1goneinvalidrejected")
  assert_eq(storage.get("draft"), None)
  assert_eq(app.core().pending_effects().length(), 1)
  assert_eq(app.flush_storage(), Ok(0))
}

///|
test "manual replies, cancellations and timer timeouts leave no phantom commits" {
  let base = storage_spec()
  let spec = {
    ..base,
    init: () => {
      @core.with_effects("", [
        @core.effect_storage_set(
          "one",
          "manual",
          on_result=Some(_ => Some("manual")),
        ),
        @core.effect_storage_set(
          "two",
          "cancelled",
          on_result=Some(_ => Some("wrong")),
        ).with_key("obsolete"),
        @core.effect_storage_set(
          "three",
          "timeout",
          on_result=Some(_ => Some("wrong")),
        ).with_timeout(10, () => Some("timeout")),
      ])
    },
    update: (event, _) => {
      match event {
        "manual" =>
          @core.with_effect(event, @core.effect_cancel_key("obsolete"))
        "timeout" =>
          @core.with_effect(
            event,
            @core.effect_storage_get("four", _ => Some("loaded")).with_timeout(
              20,
              () => Some("wrong"),
            ),
          )
        "loaded" =>
          @core.with_effect(
            event,
            @core.effect_timer_after(5, _ => Some("tick")),
          )
        _ => @core.pure(event)
      }
    },
  }
  let storage = @testing.MemoryStorage::new()
  let app = @testing.TestApp::start(spec, storage~)
  app.resolve_storage_set(ok=false)
  assert_eq(app.model(), "manual")
  assert_eq(app.try_advance_ms(10), Ok(1))
  assert_eq(app.model(), "timeout")
  assert_eq(app.flush_storage(), Ok(1))
  assert_eq(app.model(), "loaded")
  assert_eq(app.next_ms(), Some(15L))
  assert_eq(app.try_advance_ms(30), Ok(1))
  assert_eq(app.model(), "tick")
  assert_eq(app.next_ms(), None)
  for key in ["one", "two", "three", "four"] {
    assert_eq(storage.get(key), None)
  }
}

///|
test "storage observers can stop and resume without reentrant or duplicate commits" {
  let base = storage_spec()
  let core = @core.Core::new({
    ..base,
    init: () => {
      @core.with_effects("", [
        @core.effect_storage_set("key", "one", on_result=Some(_ => Some("one"))),
        @core.effect_storage_set("key", "two", on_result=Some(_ => Some("two"))),
      ])
    },
  })
  let storage = @testing.MemoryStorage::new()
  let queue = @testing.StorageQueue::new()
  queue.record(core.snapshot())
  let interrupted = queue.flush(core, storage, on_step=_ => {
    if storage.get("key") != Some("one") || queue.flush(core, storage) is Ok(_) {
      return Err("nested")
    }
    Err("interrupt")
  })
  assert_eq(interrupted, Err("interrupt"))
  assert_eq(queue.processed(), 1)
  assert_eq(queue.flush(core, storage), Ok(1))
  assert_eq(storage.get("key"), Some("two"))
  assert_eq(core.model(), "two")
}
