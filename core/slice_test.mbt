///|
test "first dispatch, empty batch and environment update all bootstrap the host" {
  let spec = prop_spec()
  let a = @core.Core::new(spec)
  let b = @core.Core::with_slices(
    spec,
    { "room": @core.Slice::select(fn(m, _) { m.room }, Json::string) },
    mirror=true,
  )
  let c = @core.Core::new(spec)
  for
    step in [
      a.dispatch(Bump),
      b.dispatch_batch([]),
      c.set_env_json("{\"viewport_width\":320}"),
    ] {
    assert_true(step.changed)
    assert_eq(step.changed_slices, ["compact", "counter", "room"])
    assert_eq(Json::object(step.slices), step.view_model)
  }
  assert_false(a.snapshot().changed)
  assert_false(b.snapshot().changed)
  assert_false(c.snapshot().changed)
}

///|
test "startup and subscription callbacks prune requests cancelled in the same step" {
  let effects : Array[@core.Effect[PropEvent]] = [
    @core.effect_debounce("search", 50, fn() { Some(Bump) }).with_timeout(60, fn() {
      None
    }),
    @core.effect_cancel_key("search"),
  ]
  let base = prop_spec()
  let spec = {
    ..base,
    init: fn() { (base.init)().and_effects(effects) },
    update: fn(_, m) { @core.pure(m).and_effects(effects) },
    subscriptions: fn(_, _) {
      [@core.sub_interval("tick", 100, fn(_) { Some(Tick) })]
    },
  }
  let core = @core.Core::new(spec)
  let startup = core.snapshot()
  let sub_id = core.active_subscriptions()[0].id
  for
    step in [
      startup,
      core.resolve(sub_id, "{}"),
      @core.Core::new(spec).set_env_json("{}"),
    ] {
    assert_true(step.effects.is_empty())
    assert_true(step.cancelled_effects.is_empty())
    assert_eq(step.pending_effects, 0)
    assert_eq(step.active_subscriptions, 1)
  }
}

///|
test "selectors share definitions but isolate caches, env, mirror and removal" {
  let mut calls = 0
  let selectors : Map[String, @core.Slice[PropModel]] = {
    "counter": @core.Slice::select(fn(m, env) { (m.counter, env.locale) }, fn(
      key,
    ) {
      calls += 1
      Json::string(key.1 + (key.0 / 2).to_string())
    }),
  }
  let a = @core.Core::with_slices(prop_spec(), selectors, mirror=true)
  let b = @core.Core::with_slices(prop_spec(), selectors, mirror=true)
  selectors.clear()
  assert_eq(calls, 2)
  let initial = a.view_model()
  let first = a.snapshot()
  assert_eq(first.changed_slices, ["compact", "counter", "room"])
  assert_eq(initial, Json::object(first.slices))
  assert_eq(first.slices["counter"], Json::string("0"))
  assert_false(a.snapshot().changed)
  ignore(b.snapshot())
  ignore(a.dispatch(ToggleBanner(true)))
  assert_eq(calls, 2)
  assert_false(a.dispatch(Bump).changed)
  assert_eq(calls, 3)
  let step = a.dispatch_batch([Bump, ToggleBanner(false)])
  assert_eq(calls, 4)
  assert_eq(step.changed_slices, ["banner", "counter"])
  assert_eq(step.slices["banner"], Json::null())
  assert_eq(@core.json_path(a.view_model(), "banner"), None)
  assert_eq(@core.json_path(initial, "counter"), Some(Json::string("0")))
  assert_eq(@core.json_path(b.view_model(), "counter"), Some(Json::string("0")))
  ignore(b.dispatch(ToggleBanner(true)))
  assert_eq(calls, 4)
  let env_step = a.set_env_json("{\"locale\":\"zh\",\"viewport_width\":360}")
  assert_eq(env_step.changed_slices, ["compact", "counter"])
  assert_eq(env_step.slices["counter"], Json::string("zh1"))
  assert_eq(calls, 5)
}

///|
test "agent reads a projected path without triggering a render or consuming a diff" {
  let core = @core.Core::with_slices(debug_test_spec(), {
    "panel": @core.Slice::select(fn(m, _) { m.status }, fn(status) {
      Json::object({
        "items": Json::array([Json::string(status), Json::null()]),
      })
    }),
  })
  ignore(core.snapshot())
  let slices = parse_obj(core.debug_command("{\"cmd\":\"slices\"}"))
  assert_eq(
    @core.json_path(Json::object(slices), "slices.0.tracked"),
    Some(Json::boolean(true)),
  )
  let stats = core.debug_command("{\"cmd\":\"stats\"}")
  let item = parse_obj(
    core.debug_command(
      (
        #|{"cmd":"slice","key":"panel","path":"items.0"}
      ),
    ),
  )
  assert_eq(item["value"], Json::string("idle"))
  let nothing = parse_obj(
    core.debug_command(
      (
        #|{"cmd":"slice","key":"panel","path":"items.1"}
      ),
    ),
  )
  assert_eq(nothing["found"], Json::boolean(true))
  assert_eq(nothing["value"], Json::null())
  let missing = parse_obj(
    core.debug_command(
      (
        #|{"cmd":"slice","key":"panel","path":"items.2"}
      ),
    ),
  )
  assert_eq(missing["found"], Json::boolean(false))
  assert_eq(stats, core.debug_command("{\"cmd\":\"stats\"}"))
  assert_true(
    core.debug_command("{\"cmd\":\"view_model_diff\"}").contains("added"),
  )
}

///|
test "agents can page nested slices without rerendering or advancing a diff" {
  let core = @core.Core::with_slices(debug_test_spec(), {
    "panel": @core.Slice::select(fn(m, _) { m.items.length() }, fn(n) {
      Json::object({
        "items": Json::array(
          Array::makei(n + 20, i => if i == 20 { Json::null() } else { Json(i) }),
        ),
      })
    }),
  })
  ignore(core.snapshot())
  let stats = core.debug_command("{\"cmd\":\"stats\"}")
  let start = parse_obj(
    core.debug_command(
      (
        #|{"cmd":"slice_page","key":"panel","path":"items"}
      ),
    ),
  )
  assert_eq(start["total"], Json(21))
  assert_true(start["items"] is Array(xs) && xs.length() == 20)
  assert_eq(start["next_offset"], Json(20))
  let follow = Json::object({
    "cmd": "slice_page",
    "key": "panel",
    "path": "items",
    "offset": start["next_offset"],
    "limit": 10,
    "if_rev": start["rev"],
  }).stringify()
  let last = parse_obj(core.debug_command(follow))
  assert_true(last["items"] is [Null])
  assert_eq(last["next_offset"], Json::null())
  let past = parse_obj(
    core.debug_command(
      (
        #|{"cmd":"slice_page","key":"panel","path":"items","offset":2147483647}
      ),
    ),
  )
  assert_true(past["items"] is [])
  assert_eq(past["next_offset"], Json::null())
  for
    raw in [
      "{\"cmd\":\"slice_page\",\"key\":\"panel\"}", "{\"cmd\":\"slice_page\",\"key\":\"bad\"}",
      "{\"cmd\":\"slice_page\",\"key\":\"panel\",\"path\":\"items\",\"limit\":101}",
      "{\"cmd\":\"slice_page\",\"key\":\"panel\",\"path\":\"items\",\"limit\":1.5}",
      "{\"cmd\":\"slice_page\",\"key\":\"panel\",\"path\":\"items\",\"limit\":0}",
      "{\"cmd\":\"slice_page\",\"key\":\"panel\",\"path\":\"items\",\"offset\":-1}",
      "{\"cmd\":\"slice_page\",\"key\":\"panel\",\"path\":\"items\",\"offset\":2.5}",
      "{\"cmd\":\"slice\",\"key\":\"panel\",\"if_rev\":\"1\"}",
    ] {
    assert_eq(parse_obj(core.debug_command(raw))["ok"], Json::boolean(false))
  }
  assert_eq(stats, core.debug_command("{\"cmd\":\"stats\"}"))
  assert_true(
    core.debug_command("{\"cmd\":\"view_model_diff\"}").contains("added"),
  )
  ignore(core.dispatch(AddItem("later")))
  assert_eq(parse_obj(core.debug_command(follow))["ok"], Json::boolean(false))
}

///|
test "array pages invalidate after updates and removal even at the same path" {
  let spec = {
    ..debug_test_spec(),
    view_slices: fn(m, _) {
      if m.items.length() == 3 {
        Map([])
      } else {
        {
          "items": Json::object({
            "names": Json(m.items),
            "ids": Json([m.items.length(), 0]),
          }),
        }
      }
    },
  }
  let c = @core.Core::new(spec)
  let names =
    #|{"cmd":"slice_page","key":"items","path":"names","limit":1}
  let ids =
    #|{"cmd":"slice_page","key":"items","path":"ids","limit":1}
  ignore(c.snapshot())
  assert_true(parse_obj(c.debug_command(ids))["items"] is [1])
  ignore(c.dispatch(AddItem("second")))
  assert_true(parse_obj(c.debug_command(ids))["items"] is [2])
  assert_true(parse_obj(c.debug_command(names))["items"] is ["alpha"])
  ignore(c.dispatch(AddItem("third")))
  assert_eq(parse_obj(c.debug_command(names))["ok"], Json::boolean(false))
  ignore(c.dispatch(AddItem("fourth")))
  assert_eq(parse_obj(c.debug_command(names))["total"], Json(4))
}

///|
test "typed dispatch, batch, env and resolve replay from an isolated slice checkpoint" {
  let core = @core.Core::with_slices(
    debug_test_spec(),
    {
      "status": @core.Slice::select(fn(m, _) { m.status }, Json::string),
      "items": @core.Slice::select(fn(m, _) { m.items }, fn(items) {
        Json::array(items.map(Json::string))
      }),
      "locale": @core.Slice::select(fn(_, e) { e.locale }, Json::string),
    },
    mirror=true,
  )
  ignore(core.snapshot())
  ignore(core.dispatch(AddItem("pre")))
  ignore(core.debug_command("{\"cmd\":\"trace_start\"}"))
  let events = [AddItem("a"), AddItem("b")]
  ignore(core.dispatch_batch(events))
  events.clear()
  let request = core.dispatch(Fetch)
  ignore(core.resolve(request.effects[0].id, "\"ok\""))
  ignore(core.set_env({ ..@core.Environment::default(), locale: "zh", }))
  ignore(core.debug_command("{\"cmd\":\"trace_stop\"}"))
  let expected = core.view_model()
  let exported = parse_obj(core.debug_command("{\"cmd\":\"trace_export\"}"))
  assert_eq(exported["ok"], Json::boolean(false))
  ignore(core.dispatch(AddItem("post")))
  let stats = core.debug_command("{\"cmd\":\"stats\"}")
  for _ in 0..<2 {
    let replay = parse_obj(core.debug_command("{\"cmd\":\"trace_replay\"}"))
    assert_eq(replay["verified"], Json::boolean(true))
    assert_eq(replay["replayed"], Json::number(4.0))
    assert_eq(replay["view_model"], expected)
  }
  assert_eq(stats, core.debug_command("{\"cmd\":\"stats\"}"))
  assert_false(core.dispatch_batch([]).changed)
  assert_eq(
    @core.json_path(core.view_model(), "items.4"),
    Some(Json::string("post")),
  )
}

///|
test "incremental and eager scale fixtures emit identical steps across edits and sync" {
  let eager = @core.Core::new(scale_spec(100, 5000))
  let fast = incremental_scale_core()
  assert_eq(eager.snapshot().to_json_value(), fast.snapshot().to_json_value())
  let events : Array[ScaleEvent] = [
    EditDraft("你好🌙"),
    EditDraft("你好🌙"),
    SwitchConv(17),
    AppendMsg(conv=0, body="offscreen"),
    AppendMsg(conv=17, body="visible"),
    EditDraft(""),
    SwitchConv(0),
  ]
  for ev in events {
    assert_eq(
      eager.dispatch(ev).to_json_value(),
      fast.dispatch(ev).to_json_value(),
    )
  }
  let batch : Array[ScaleEvent] = [
    EditDraft("x"),
    AppendMsg(conv=1, body="sync"),
    SwitchConv(1),
  ]
  assert_eq(
    eager.dispatch_batch(batch).to_json_value(),
    fast.dispatch_batch(batch).to_json_value(),
  )
}

///|
test "quickcheck eager and selected slices agree across typed operations" {
  @qc.quick_check_fn(
    fn(ops : Array[Int32]) {
      let eager = @core.Core::new(prop_spec())
      let fast = @core.Core::with_slices(prop_spec(), {
        "counter": @core.Slice::select(fn(m, _) { m.counter }, fn(n) {
          Json::number(n.to_double())
        }),
        "room": @core.Slice::select(fn(m, _) { m.room }, Json::string),
        "compact": @core.Slice::select(
          fn(_, e) { e.is_compact() },
          Json::boolean,
        ),
      })
      if eager.snapshot().to_json_value() != fast.snapshot().to_json_value() {
        return false
      }
      for raw in ops {
        let ev = match raw & 3 {
          0 => Bump
          1 => ToggleBanner((raw & 4) == 0)
          2 => SwitchRoom(raw.to_string())
          _ => ToggleSub((raw & 4) == 0)
        }
        if eager.dispatch(ev).to_json_value() !=
          fast.dispatch(ev).to_json_value() {
          return false
        }
      }
      true
    },
    max_success=150,
    max_size=30,
  )
}

///|
test "removing the last dynamic slice preserves fixed keys and old checkpoints" {
  let base = prop_spec()
  let spec = {
    ..base,
    view_slices: (m, _) => {
      if m.show_banner {
        { "transient": Json::null() }
      } else {
        Map([])
      }
    },
  }
  let c = @core.Core::with_slices(
    spec,
    { "count": @core.Slice::select((m, _) => m.counter, n => Json(n)) },
    mirror=true,
  )
  let first = c.snapshot()
  assert_eq(first.changed_slices, ["count"])
  let visible = c.dispatch(ToggleBanner(true))
  assert_eq(visible.changed_slices, ["transient"])
  assert_true(visible.view_model is { "transient": Null, "count": 0, .. })
  ignore(c.debug_command("{\"cmd\":\"trace_start\"}"))
  let removed = c.dispatch_batch([Bump, ToggleBanner(false)])
  assert_eq(removed.changed_slices, ["count", "transient"])
  assert_eq(removed.slices["transient"], Json::null())
  assert_eq(removed.view_model, Json::object({ "count": 1 }))
  assert_false(c.dispatch(ToggleBanner(false)).changed)
  assert_eq(c.dispatch(Bump).changed_slices, ["count"])
  assert_false(c.dispatch_batch([]).changed)
  ignore(c.debug_command("{\"cmd\":\"trace_stop\"}"))
  let replay = parse_obj(c.debug_command("{\"cmd\":\"trace_replay\"}"))
  assert_eq(replay["verified"], Json(true))
  assert_eq(replay["view_model"], Json::object({ "count": 2 }))
  assert_true(visible.view_model is { "transient": Null, "count": 0, .. })
  assert_eq(first.view_model, Json::object({ "count": 0 }))
  assert_eq(c.dispatch(ToggleBanner(true)).changed_slices, ["transient"])
}
