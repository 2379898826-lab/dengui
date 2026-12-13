///|
test "stopping a live request rejects a delayed callback even at the fresh revision" {
  let app = @network.runtime()
  let report = @driver.run(app, [
    {
      "cmd": "resolve",
      "rev": "current",
      "kind": "network",
      "id": 1,
      "result": { "online": false },
    },
    { "cmd": "content", "expect": { "title": { "text": "Offline" } } },
    { "cmd": "activate", "rev": "current", "id": "stop" },
    { "cmd": "requests", "expect": { "total": 0 } },
    {
      "cmd": "resolve",
      "rev": "current",
      "kind": "network",
      "id": 1,
      "result": { "online": true },
    },
  ])
  assert_true(
    report is { "ok": false, "failed_step": 4, "active_subscriptions": 0, .. },
  )
  assert_eq(app.model(), "Stopped")
}
