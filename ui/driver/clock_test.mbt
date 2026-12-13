///|
test "clock inspection stays read-only and simulates the exact timeout" {
  let app = request_app()
  let report = @driver.run(app, [
    {
      "cmd": "clock",
      "expect": { "now_ms": 0, "next_ms": 3000, "scheduled": 1, "rev": 1 },
    },
    {
      "cmd": "advance",
      "ms": 2999,
      "rev": "current",
      "from_ms": 0,
      "expect": { "fired": 0, "now_ms": 2999, "next_ms": 3000, "rev": 1 },
    },
    { "cmd": "content", "expect": { "title": { "text": "waiting" } } },
    {
      "cmd": "advance",
      "ms": 1,
      "rev": "current",
      "from_ms": 2999,
      "expect": {
        "fired": 1,
        "now_ms": 3000,
        "next_ms": Json::null(),
        "scheduled": 0,
      },
    },
    { "cmd": "content", "expect": { "title": { "text": "timed out" } } },
    {
      "cmd": "requests",
      "expect": { "total": 1, "items": [{ "kind": "network" }] },
    },
  ])
  assert_true(
    report
    is { "ok": true, "pending_effects": 0, "active_subscriptions": 1, .. },
    msg=report.stringify(),
  )
  assert_false(report.stringify().contains("private_"))
}

///|
test "validation does not move virtual time and from_ms rejects duplicate delivery" {
  let driver = @driver.Driver::new(request_app()).unwrap()
  let step : Json = { "cmd": "advance", "ms": 3, "from_ms": 0, "rev": 1 }
  assert_true(driver.command(step) is { "ok": true, "fired": 0, "rev": 1, .. })
  for
    bad in (
      [
        step,
        { "cmd": "advance", "rev": 1 },
        { "cmd": "advance", "rev": 1, "ms": -1 },
        { "cmd": "advance", "rev": 1, "ms": 2.5 },
        { "cmd": "advance", "rev": 1, "ms": 2147483648.0 },
        { "cmd": "advance", "ms": 3000 },
        { "cmd": "advance", "rev": 0, "ms": 3000 },
        { "cmd": "advance", "rev": "current", "ms": 3000 },
        { "cmd": "advance", "rev": 1, "ms": 3000, "max_steps": 0 },
        { "cmd": "advance", "rev": 1, "ms": 3000, "max_steps": 10001 },
        { "cmd": "advance", "rev": 1, "ms": 3000, "from_ms": "3" },
      ] : Array[Json]) {
    assert_true(driver.command(bad) is { "ok": false, "rev": 1, .. })
  }
  assert_true(
    driver.command({ "cmd": "clock" }) is { "now_ms": 3, "next_ms": 3000, .. },
  )
  let ready = driver.command({
    "cmd": "resolve",
    "rev": 1,
    "id": 1,
    "kind": "storage.get",
    "result": { "ok": true },
  })
  guard ready is { "ok": true, "rev": rev, .. } else { fail(ready.stringify()) }
  assert_true(
    driver.command({ "cmd": "advance", "rev": rev, "ms": 2147483647 })
    is { "fired": 0, "scheduled": 0, "now_ms": 2147483650.0, .. },
  )
}

///|
test "a recurring interval can update a screen, exhaust the budget, resume and stop" {
  let core : @core.Core[Int32, Int32] = @ui.app(
    init=() => @core.pure(0),
    update=(tick, _) => @core.pure(tick),
    subscriptions=(count, _) => {
      if count == 4 {
        []
      } else {
        [
          @core.sub_interval("private", 50, result => {
            match result {
              { "tick": Number(t, ..), .. } => Some(t.to_int())
              _ => None
            }
          }),
        ]
      }
    },
    view=(count, _) => @ui.ui_page("counter", Literal(count.to_string()), []),
  )
  let driver = @driver.Driver::new(core).unwrap()
  let paused = driver.command({
    "cmd": "advance",
    "ms": 500,
    "max_steps": 3,
    "rev": 1,
  })
  guard paused
    is {
      "ok": false,
      "now_ms": 150,
      "next_ms": 200,
      "fired": 3,
      "rev": after,
      ..
    } else {
    fail(paused.stringify())
  }
  assert_eq(core.model(), 3)
  assert_true(after != 1)
  assert_true(
    driver.command({ "cmd": "content" }) is { "title": { "text": "3", .. }, .. },
  )
  assert_true(
    driver.command({ "cmd": "advance", "ms": 350, "rev": 1 })
    is { "ok": false, .. },
  )
  let done = driver.command({ "cmd": "advance", "ms": 350, "rev": after })
  assert_true(
    done is { "ok": true, "now_ms": 500, "scheduled": 0, "fired": 1, .. },
  )
  assert_eq(core.model(), 4)
  assert_eq(core.active_subscriptions().length(), 0)
}

///|
test "manually delivered deadlines leave no stale work on the agent clock" {
  let report = @driver.run(request_app(), [
    {
      "cmd": "resolve",
      "rev": "current",
      "id": 2,
      "kind": "timer.after",
      "result": {},
    },
    { "cmd": "clock", "expect": { "scheduled": 0, "next_ms": Json::null() } },
    { "cmd": "advance", "ms": 4000, "rev": "current", "expect": { "fired": 0 } },
  ])
  assert_true(report is { "ok": true, .. }, msg=report.stringify())
}
