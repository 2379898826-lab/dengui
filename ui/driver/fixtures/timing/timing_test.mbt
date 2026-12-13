///|
test "cancel clears both the pending timeout and the next tick" {
  let result = @driver.run(@timing.runtime(), [
    { "cmd": "activate", "rev": "current", "id": "start" },
    { "cmd": "advance", "rev": "current", "ms": 1999, "expect": { "fired": 1 } },
    { "cmd": "activate", "rev": "current", "id": "stop" },
    {
      "cmd": "advance",
      "rev": "current",
      "ms": 10000,
      "expect": { "fired": 0, "scheduled": 0 },
    },
    { "cmd": "requests", "expect": { "items": [] } },
    { "cmd": "content", "expect": { "title": { "text": "Ready" } } },
  ])
  assert_true(result is { "ok": true, .. }, msg=result.stringify())
}
