///|
test "a paged row opens a controlled detail with a separate source" {
  let app = @fixtures.runtime()
  guard @driver.Driver::new(app) is Ok(driver) else { fail("missing app") }
  let open : Json = {
    "cmd": "activate_row",
    "id": "message-999999",
    "index": 999999,
    "key": "messages",
    "generation": 1,
    "rev": 1,
  }
  let state = driver.command(open)
  guard state
    is { "sheet": "detail-999999", "row_source": "lines", "rev": rev, .. } else {
    fail(state.stringify())
  }
  assert_false(state.stringify().contains("on_dismiss"))
  assert_false(state.stringify().contains("selected_row"))
  assert_true(
    driver.command({ "cmd": "rows", "key": "messages" }) is { "ok": false, .. },
  )
  assert_true(
    driver.command({ "cmd": "rows" })
    is {
      "items": [{ "label": { "text": "Part 1 of message 1000000", .. }, .. }, _],
      ..
    },
  )
  let close : Json = { "cmd": "dismiss", "rev": rev }
  assert_true(
    driver.command(close) is { "sheet": Null, "row_source": "messages", .. },
  )
  assert_eq(app.model().dismissed, 1)
  assert_true(driver.command(close) is { "ok": false, .. })
  assert_eq(app.model().dismissed, 1)
  assert_true(
    driver.command({ "cmd": "rows", "limit": 1 }) is { "generation": 1, .. },
  )
}

///|
test "saving and closing does not also dispatch dismissal" {
  let app = @fixtures.runtime()
  let result = @driver.run(app, [
    {
      "cmd": "activate_row",
      "id": "message-3",
      "key": "messages",
      "generation": 1,
      "index": 3,
      "rev": "current",
    },
    { "cmd": "viewport", "width": 940, "rev": "current" },
    { "cmd": "activate", "id": "save", "rev": "current" },
  ])
  assert_true(result is { "ok": true, .. })
  assert_eq(app.model().saved, 1)
  assert_eq(app.model().dismissed, 0)
  assert_eq(app.model().selected, None)
  ignore(app.dispatch(Open(4)))
  ignore(app.dispatch(Close(3)))
  assert_eq(app.model().selected, Some(4))
}

///|
test "shared wire fixture for native dismissal and explicit save" (
  t : @test.Test,
) {
  let app = @fixtures.runtime()
  ignore(app.snapshot())
  t.writeln(app.dispatch(Open(3)).slices["main"].stringify(indent=2))
  t.snapshot(filename="detail.json")
}

///|
test "split detail survives resize, re-selection and stale agent input" (
  t : @test.Test,
) {
  let app = @fixtures.runtime()
  guard @driver.Driver::new(app) is Ok(d) else { fail("missing driver") }
  let view = (width, scale, inset) => {
    d.command({
      "cmd": "viewport",
      "width": Json(width),
      "height": 600,
      "font_scale": Json(scale),
      "safe_area": { "leading": Json(inset) },
      "rev": match d.command({ "cmd": "state" }) {
        { "rev": rev, .. } => rev
        _ => Json::null()
      },
    })
  }
  let open = (i : Int32, rev : Json) => {
    d.command({
      "cmd": "activate_row",
      "id": Json("message-\{i}"),
      "index": Json(i),
      "key": "messages",
      "generation": 1,
      "rev": rev,
    })
  }
  let contents : Json = { "cmd": "content", "pane": "page" }
  let page : Json = { "cmd": "rows", "key": "messages", "limit": 1 }
  assert_true(open(3, 1) is { "sheet": "detail-3", .. })
  assert_true(d.command(contents) is { "ok": false, .. })
  assert_true(view(820, 1.0, 17) is { "sheet": "detail-3", .. })
  assert_true(d.command(page) is { "ok": false, .. })
  guard view(820, 1.0, 16)
    is {
      "sheet": "detail-3",
      "split": true,
      "page_row_source": "messages",
      "row_source": "lines",
      "rev": first,
      ..
    } else {
    fail("missing split")
  }
  assert_true(
    d.command({ "cmd": "layout" })
    is { "pane_width": 392, "groups": [{ "columns": 1, .. }], .. },
  )
  assert_true(d.command(contents) is { "title": { "text": "Inbox", .. }, .. })
  assert_true(
    d.command({ "cmd": "content", "pane": "detail" })
    is { "title": { "text": "Message 4", .. }, .. },
  )
  assert_true(
    d.command(page)
    is {
      "key": "messages",
      "total": 1000000,
      "selected_row": "message-3",
      "items": [{ "selected": false, .. }],
      ..
    },
  )
  assert_true(
    d.command({ "cmd": "rows" }) is { "key": "lines", "total": 2, .. },
  )
  guard open(999999, first) is { "sheet": "detail-999999", "rev": second, .. } else {
    fail("page should remain interactive")
  }
  assert_true(
    d.command({ "cmd": "rows", "key": "messages", "offset": 999999, "limit": 1 })
    is {
      "selected_row": "message-999999",
      "generation": 1,
      "items": [{ "selected": true, .. }],
      ..
    },
  )
  assert_true(
    d.command({
      "cmd": "row_control",
      "key": "messages",
      "index": 999999,
      "generation": 1,
    })
    is { "control": { "selected": true, .. }, .. },
  )
  assert_true(
    d.command({ "cmd": "dismiss", "rev": first }) is { "ok": false, .. },
  )
  assert_true(
    d.command({ "cmd": "rows", "key": "lines", "limit": 1 })
    is {
      "items": [{ "label": { "text": "Part 1 of message 1000000", .. }, .. }],
      ..
    },
  )
  guard view(820, 1.5, 16) is { "rev": compact, .. } else {
    fail("missing revision")
  }
  assert_true(open(5, second) is { "ok": false, .. })
  assert_true(open(5, compact) is { "ok": false, .. })
  assert_true(d.command(page) is { "ok": false, .. })
  assert_eq(app.model().selected, Some(999999))
  assert_eq(app.model().dismissed, 0)
  guard view(1280, 1.5, 16) is { "rev": wide, "split": true, .. } else {
    fail("missing split after re-expansion")
  }
  assert_true(
    d.command({ "cmd": "dismiss", "rev": wide }) is { "sheet": Null, .. },
  )
  assert_eq(app.model().dismissed, 1)
  let slice = app.dispatch(Open(3)).slices["main"]
  t.writeln(slice.stringify(indent=2))
  t.snapshot(filename="split.json")
}
