///|
fn startup_spec() -> @core.AppSpec[Int32, Int32] {
  @core.AppSpec::new(
    init=() => {
      @core.with_effect(0, @core.effect_debounce("load", 150, () => Some(7)))
    },
    update=(event, _) => {
      if event == 2 {
        @core.with_effects(event, [
          @core.effect_cancel_key("load"),
          @core.effect_timer_after(10, _ => Some(3)),
        ])
      } else {
        @core.pure(event)
      }
    },
    view_model=(model, env) => Json((model, env.viewport_width)),
    view_slices=(model, _) => {
      if model == 0 {
        { "initial": Json("init"), "static": Json("keep") }
      } else {
        { "current": Json(model), "static": Json("keep") }
      }
    },
    subscriptions=(model, env) => {
      if model == 2 {
        []
      } else if env.viewport_width == 0 {
        [@core.sub_network("online", _ => Some(1))]
      } else {
        [@core.sub_interval("clock", 20, _ => Some(4))]
      }
    },
    decode_event=raw => {
      if raw is Number(n, ..) {
        Ok(n.to_int())
      } else {
        Err("expected number")
      }
    },
  )
}

///|
test "cold environment renders and subscribes once at the first real viewport" {
  let base = startup_spec()
  let subscriptions = []
  let sizes = []
  let app = @core.Core::with_slices(
    {
      ..base,
      subscriptions: (m, env) => {
        subscriptions.push(env.viewport_width)
        (base.subscriptions)(m, env)
      },
    },
    {
      "main": @core.Slice::select((_, e) => e.viewport_width, width => {
        sizes.push(width)
        Json(width)
      }),
    },
  )
  let first = app.set_env_json("{\"viewport_width\":390}")
  assert_eq(sizes, [390.0])
  assert_eq(subscriptions, [390.0])
  assert_eq(first.rev, 1)
  assert_eq(first.view_model, Json((0, 390.0)))
  assert_eq(first.changed_slices, ["initial", "main", "static"])
  assert_eq(first.effects.length(), 1)
  assert_eq(first.sub_ops.length(), 1)
  assert_true(first.sub_ops[0] is Start(id=2, key="clock", ..))
  assert_eq(first.active_subscriptions, 1)
  assert_false(app.snapshot().changed)
  assert_true(app.set_env_json("{\"viewport_width\":390}").sub_ops.is_empty())
  assert_eq(sizes, [390.0])
}

///|
test "first event or batch cancels startup requests and emits only the final subscription set" {
  for mirror in [true, false] {
    for batch in [true, false] {
      let app = @core.Core::with_slices(startup_spec(), {}, mirror~)
      let first = if batch {
        app.dispatch_batch([1, 2])
      } else {
        app.dispatch(2)
      }
      assert_eq(first.rev, 1)
      assert_eq(first.changed_slices, ["current", "static"])
      assert_eq(
        Json::object(first.slices),
        Json::object({ "current": 2, "static": "keep" }),
      )
      assert_true(first.sub_ops.is_empty())
      assert_eq(first.active_subscriptions, 0)
      assert_true(first.cancelled_effects.is_empty())
      assert_eq(first.effects.length(), 1)
      assert_eq(first.effects[0].id, 2)
      assert_eq(first.pending_effects, 1)
      assert_true(app.resolve_checked(1, kind="timer.after", {}) is Err(_))
      let ready = app.resolve_checked(2, kind="timer.after", {}).unwrap()
      assert_eq(ready.rev, 2)
      assert_true(ready.sub_ops[0] is Start(id=3, key="online", ..))
      assert_eq(app.model(), 3)
    }
  }
}

///|
test "exported and local traces replay the initial mount without a phantom snapshot" {
  for env in [true, false] {
    let app = @core.Core::new(startup_spec())
    ignore(app.debug_command("{\"cmd\":\"trace_start\"}"))
    let first = if env {
      app.set_env_json("{\"viewport_width\":412}")
    } else {
      app.dispatch_json("[1,2]").unwrap()
    }
    assert_eq(first.rev, 1)
    ignore(app.resolve(first.effects[0].id, "{}"))
    ignore(app.debug_command("{\"cmd\":\"trace_stop\"}"))
    let exported = parse_obj(app.debug_command("{\"cmd\":\"trace_export\"}"))
    assert_true(
      exported["entries"] is [{ "cold_start": true, "rev_after": 1, .. }, _],
    )
    for
      input in [
        Json::object({ "cmd": "trace_replay" }),
        Json::object({ "cmd": "trace_replay", "entries": exported["entries"] }),
      ] {
      let replay = parse_obj(app.debug_command(input.stringify()))
      assert_eq(replay["verified"], Json(true))
      assert_eq(replay["replayed"], Json(2))
      assert_eq(replay["view_model"], app.view_model())
    }
  }
}

///|
test "a trace without the cold marker still starts on a mounted core" {
  let app = @core.Core::new(startup_spec())
  let input : Json = {
    "cmd": "trace_replay",
    "entries": [
      { "op": "dispatch", "event": 2, "rev_after": 2 },
      { "op": "resolve", "id": 3, "result": {}, "rev_after": 3 },
    ],
  }
  let replay = parse_obj(app.debug_command(input.stringify()))
  assert_eq(replay["verified"], Json(true))
  assert_eq(replay["replayed"], Json(2))
}

///|
test "one live subscription per key, independent of field order, with the latest callback" {
  let base = startup_spec()
  let app = @core.Core::new({
    ..base,
    subscriptions: (m, _) => {
      [
        @core.sub_network("stream", _ => Some(99)),
        {
          kind: "ws",
          key: "stream",
          payload: if m == 0 {
            {
              "url": "wss://example.com",
              "headers": { "room": "1", "id": "2" },
            }
          } else {
            {
              "headers": { "id": "2", "room": "1" },
              "url": "wss://example.com",
            }
          },
          on_event: _ => Some(m + 1),
        },
      ]
    },
  })
  let start = app.snapshot()
  assert_eq(start.sub_ops.length(), 1)
  assert_true(start.sub_ops[0] is Start(kind="ws", ..))
  let id = app.active_subscriptions()[0].id
  assert_true(app.dispatch(1).sub_ops.is_empty())
  let recv = app.resolve_checked(id, kind="ws", {}).unwrap()
  assert_eq(app.model(), 2)
  assert_true(recv.sub_ops.is_empty())
  assert_eq(app.active_subscriptions()[0].id, id)
}
