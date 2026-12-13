///|
test "storage responses hide keys, clear timeouts and reject stale commands after restart" {
  let app = @driver.Driver::new(request_app(), restart=request_app).unwrap()
  for
    bad in (
      [
        { "cmd": "flush_storage" },
        { "cmd": "flush_storage", "rev": 2 },
        { "cmd": "flush_storage", "rev": 1, "max_steps": 0 },
        { "cmd": "flush_storage", "rev": 1, "max_steps": 1.5 },
        { "cmd": "flush_storage", "rev": 1, "max_steps": 10001 },
        { "cmd": "restart", "rev": 0 },
        { "cmd": "restart", "rev": "current" },
      ] : Array[Json]) {
    assert_true(app.command(bad) is { "ok": false, "rev": 1, .. })
  }
  let flush = app.command({ "cmd": "flush_storage", "rev": 1 })
  guard flush is { "ok": true, "processed": 1, "rev": rev, .. } else {
    fail(flush.stringify())
  }
  assert_false(flush.stringify().contains("private_"))
  assert_true(app.command({ "cmd": "clock" }) is { "scheduled": 0, .. })
  assert_true(
    app.command({ "cmd": "content" })
    is { "title": { "text": "restored", .. }, .. },
  )
  ignore(app.command({ "cmd": "advance", "rev": rev, "ms": 3200 }))
  let restarted = app.command({ "cmd": "restart", "rev": rev })
  guard restarted is { "ok": true, "rev": fresh, .. } else {
    fail(restarted.stringify())
  }
  assert_true(fresh != rev)
  assert_true(
    app.command({ "cmd": "clock" })
    is { "scheduled": 1, "now_ms": 0, "next_ms": 3000, .. },
  )
  assert_true(
    app.command({
      "cmd": "resolve",
      "rev": rev,
      "kind": "storage.get",
      "id": 1,
      "result": { "ok": true },
    })
    is { "ok": false, .. },
  )
  assert_true(
    app.command({ "cmd": "flush_storage", "rev": rev }) is { "ok": false, .. },
  )
  assert_true(
    app.command({ "cmd": "content" })
    is { "title": { "text": "waiting", .. }, .. },
  )
  ignore(
    app.command({
      "cmd": "resolve",
      "rev": fresh,
      "kind": "storage.get",
      "id": 1,
      "result": { "ok": false },
    }),
  )
  assert_true(
    app.command({ "cmd": "flush_storage", "rev": fresh })
    is { "processed": 0, .. },
  )
}

///|
test "only a valid fresh factory can restart a session" {
  let core = request_app()
  let no_factory = @driver.Driver::new(core).unwrap()
  assert_true(
    no_factory.command({ "cmd": "restart", "rev": 1 }) is { "ok": false, .. },
  )
  let app = @driver.Driver::new(request_app(), restart=() => core).unwrap()
  assert_true(
    app.command({ "cmd": "restart", "rev": 1 }) is { "ok": false, .. },
  )
  assert_true(
    app.command({ "cmd": "flush_storage", "rev": 1 }) is { "processed": 1, .. },
  )
}

///|
test "bounded recursive storage callbacks resume without executing other effects" {
  let core : @core.Core[Int32, Int32] = @ui.app(
    init=() => {
      @core.with_effect(0, @core.effect_storage_get("hidden", _ => Some(1)))
    },
    update=(n, _) => {
      if n < 4 {
        @core.with_effect(
          n,
          @core.effect_storage_set(
            "hidden",
            "secret",
            on_result=Some(_ => Some(n + 1)),
          ),
        )
      } else {
        @core.with_effect(n, @core.effect_timer_after(15, _ => Some(1)))
      }
    },
    view=(n, _) => @ui.ui_page("page", Literal(n.to_string()), []),
  )
  let app = @driver.Driver::new(core).unwrap()
  let paused = app.command({ "cmd": "flush_storage", "rev": 1, "max_steps": 2 })
  guard paused is { "ok": false, "processed": 2, "rev": rev, .. } else {
    fail(paused.stringify())
  }
  assert_false(paused.stringify().contains("secret"))
  assert_false(paused.stringify().contains("hidden"))
  let done = app.command({ "cmd": "flush_storage", "rev": rev, "max_steps": 2 })
  guard done is { "ok": true, "processed": 2, "rev": rev, .. } else {
    fail(done.stringify())
  }
  assert_true(
    app.command({ "cmd": "clock" }) is { "scheduled": 1, "next_ms": 15, .. },
  )
  guard app.command({ "cmd": "advance", "rev": rev, "ms": 15 })
    is { "fired": 1, "rev": rev, .. } else {
    fail("timer")
  }
  assert_true(
    app.command({ "cmd": "flush_storage", "rev": rev })
    is { "processed": 3, .. },
  )
}
