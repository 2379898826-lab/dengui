///|
fn request_app() -> @core.Core[String, String] {
  @ui.app(
    init=() => {
      @core.with_effect(
        "waiting",
        @core.effect_storage_get("private_storage_key", data => {
          if data is { "ok": true, .. } {
            Some("restored")
          } else {
            None
          }
        }).with_timeout(3000, () => Some("timed out")),
      )
    },
    view=(m, _) => @ui.ui_page("status", Literal(m), []),
    update=(event, _) => @core.pure(event),
    subscriptions=(m, _) => {
      if m == "done" {
        []
      } else {
        [
          @core.sub_network("private_network_key", data => {
            match data {
              { "online": true, .. } => Some("done")
              { "online": false, .. } => Some("offline")
              _ => None
            }
          }),
        ]
      }
    },
  )
}

///|
test "an agent can resolve a timeout and stream offline without calling a platform" {
  let app = request_app()
  let report = @driver.run(app, [
    {
      "cmd": "requests",
      "expect": {
        "total": 3,
        "items": [
          { "id": 1, "type": "effect", "kind": "storage.get" },
          { "id": 2, "type": "effect", "kind": "timer.after" },
          { "id": 3, "type": "subscription", "kind": "network" },
        ],
      },
    },
    {
      "cmd": "requests",
      "offset": 1,
      "limit": 1,
      "expect": { "items": [{ "id": 2 }] },
    },
    { "cmd": "requests", "offset": 2147483647, "expect": { "items": [] } },
    {
      "cmd": "resolve",
      "rev": "current",
      "id": 2,
      "kind": "timer.after",
      "result": Json::null(),
    },
    { "cmd": "content", "expect": { "title": { "text": "timed out" } } },
    { "cmd": "requests", "expect": { "total": 1, "items": [{ "id": 3 }] } },
    {
      "cmd": "resolve",
      "rev": "current",
      "id": 3,
      "kind": "network",
      "result": { "online": false },
    },
    { "cmd": "content", "expect": { "title": { "text": "offline" } } },
    {
      "cmd": "resolve",
      "rev": "current",
      "id": 3,
      "kind": "network",
      "result": { "online": true },
    },
    { "cmd": "requests", "expect": { "total": 0 } },
  ])
  assert_true(
    report
    is { "ok": true, "pending_effects": 0, "active_subscriptions": 0, .. },
    msg=report.stringify(),
  )
  assert_false(report.stringify().contains("private_"))
  assert_eq(app.model(), "done")
}

///|
test "rejected replies never consume an operation or disclose the supplied result" {
  let app = request_app()
  let driver = @driver.Driver::new(app).unwrap()
  let bad : Array[Json] = [
    { "cmd": "requests", "limit": 101 },
    { "cmd": "requests", "offset": -1 },
    {
      "cmd": "resolve",
      "rev": 0,
      "id": 1,
      "kind": "storage.get",
      "result": "private_data",
    },
    {
      "cmd": "resolve",
      "rev": 1,
      "id": 1.5,
      "kind": "storage.get",
      "result": "private_data",
    },
    { "cmd": "resolve", "rev": 1, "id": 1, "kind": "storage.get" },
    {
      "cmd": "resolve",
      "rev": 1,
      "id": 1,
      "kind": "network",
      "result": "private_data",
    },
    {
      "cmd": "resolve",
      "rev": 1,
      "id": 3,
      "kind": "storage.get",
      "result": "private_data",
    },
    {
      "cmd": "resolve",
      "rev": 1,
      "id": 4,
      "kind": "storage.get",
      "result": "private_data",
    },
  ]
  for command in bad {
    let reply = driver.command(command)
    assert_true(reply is { "ok": false, "rev": 1, .. })
    assert_false(reply.stringify().contains("private"))
  }
  assert_eq(app.pending_effects().length(), 2)
  assert_true(
    driver.command({
      "cmd": "resolve",
      "rev": 1,
      "id": 1,
      "kind": "storage.get",
      "result": { "ok": true },
    })
    is { "ok": true, "rev": 2, .. },
  )
  assert_eq(app.model(), "restored")
  for id in [1, 2] {
    assert_true(
      driver.command({
        "cmd": "resolve",
        "rev": 2,
        "id": Json(id),
        "kind": Json(if id == 1 { "storage.get" } else { "timer.after" }),
        "result": Json::null(),
      })
      is { "ok": false, "rev": 2, .. },
    )
  }
  assert_eq(app.model(), "restored")
}
