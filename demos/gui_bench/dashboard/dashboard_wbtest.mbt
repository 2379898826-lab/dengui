///|
test "fixture scales, filters, restores and folds search case" {
  for n in [30, 300, 1000, 3000] {
    let c = runtime(n)
    let initial = c.snapshot()
    guard initial.slices["catalog"] is Array(data) else { fail("no catalog") }
    assert_eq(data.length(), n)
    assert_true(data[0] is ["Aria Klein", 0, 0, 1000])
    assert_true(data[1] is [_, 3, 37, 8919])
    let filtered = c.dispatch(Filter(3))
    assert_eq(filtered.changed_slices, ["rows"])
    guard filtered.slices["rows"] is Array(rows) else { fail("no rows") }
    assert_eq(rows.length(), n - (n + 2) / 4)
    assert_true(rows is [0, 2, 3, 4, ..])
    assert_eq(c.dispatch(Search("zz")).slices["rows"], Json::array([]))
    let found = c.dispatch(Search("ARiA"))
    assert_true(found.slices["rows"] is [0, ..])
    assert_eq(c.dispatch(Search("aria")).changed_slices, [])
    let result = c.dispatch_batch([Reset, Sort])
    guard result.slices["rows"] is Array(ids) else {
      fail("missing sorted rows")
    }
    let mut last = 501000
    for id in ids {
      guard id is Number(i, ..) else { fail("not an index") }
      let next = @orders.cents(i.to_int())
      assert_true(next < last)
      last = next
    }
    assert_eq(ids.length(), n)
    assert_eq(c.dispatch(Sort).slices["rows"], initial.slices["rows"])
  }
}

///|
test "messages replace the page, compare and reset touch only chart" {
  let c = runtime(30)
  let snap = c.snapshot()
  assert_true(snap.slices["chart"] is [[40, 0], ..])
  assert_true(c.dispatch(Compare).slices["chart"] is [[40, 126], ..])
  assert_eq(c.dispatch(Period(2)).changed_slices, ["chart"])
  assert_eq(c.dispatch(Reset).slices["chart"], snap.slices["chart"])
  assert_eq(c.dispatch(Menu).changed_slices, [])
  let feed = c.dispatch(Navigate(6))
  assert_false(c.model().menu)
  assert_eq(feed.changed_slices, ["feed"])
  assert_true(feed.slices["feed"] is [["Leo Kim", "08:00", _], ..])
  assert_eq(c.dispatch(Navigate(0)).slices["feed"], Json::array([]))
  let before = c.rev()
  for
    raw in [
      "{\"event\":[\"Period\",-1]}", "{\"event\":[\"Filter\",4]}", "{\"event\":[\"Navigate\",9]}",
      "{\"event\":\"Tick\"}",
    ] {
    assert_true(c.dispatch_json(raw) is Err(_))
  }
  assert_eq(c.rev(), before)
}

///|
test "10 Hz updates have a bounded payload, stop resets and stale timers are ignored" {
  let c = runtime(3000)
  let snap = c.snapshot()
  ignore(c.dispatch(Live))
  guard c.active_subscriptions()
    is [{ id, kind: "interval", payload: { "ms": 100, .. }, .. }] else {
    fail("no clock")
  }
  for i in 1..<=100 {
    let result = c.resolve(id, "{}")
    assert_eq(result.changed_slices, ["metrics"])
    assert_true(result.to_json_string().length() < 600)
    if i == 1 || i == 98 {
      assert_true(
        result.slices["metrics"] is ["$84,481", "2,448", "3.59%", "$97.70"],
      )
    }
  }
  let stopped = c.dispatch(Live)
  assert_eq(stopped.slices["metrics"], snap.slices["metrics"])
  assert_eq(stopped.active_subscriptions, 0)
  ignore(c.dispatch(Live))
  ignore(c.resolve(id, "{}"))
  assert_eq(c.model().tick, 0)
}
