///|
test "the editor survives a cold restart without persisting its preview mode" {
  let report = @driver.run(
    @storage.runtime(),
    [
      { "cmd": "flush_storage", "rev": "current", "expect": { "processed": 1 } },
      { "cmd": "edit", "rev": "current", "id": "title", "value": "风" },
      { "cmd": "edit", "rev": "current", "id": "title", "value": "风和月" },
      { "cmd": "flush_storage", "rev": "current", "expect": { "processed": 2 } },
      { "cmd": "activate", "rev": "current", "id": "preview" },
      { "cmd": "restart", "rev": "current" },
      { "cmd": "flush_storage", "rev": "current", "expect": { "processed": 1 } },
      { "cmd": "content", "expect": { "title": { "text": "Ready" } } },
      { "cmd": "activate", "rev": "current", "id": "preview" },
      {
        "cmd": "content",
        "expect": { "title": { "text": "Preview · 风和月" } },
      },
    ],
    restart=@storage.runtime,
  )
  assert_true(
    report is { "ok": true, "pending_effects": 0, .. },
    msg=report.stringify(),
  )
  assert_false(report.stringify().contains("dengui.fixture.draft"))
}
