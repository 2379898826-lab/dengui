///|
test "native navigation shares the safe-width policy and destination buttons" (
  t : @test.Test,
) {
  let app = @navigation.runtime()
  ignore(app.snapshot())
  let value = app.set_env_json(
      "{\"viewport_width\":1024,\"viewport_height\":720}",
    ).slices["main"]
  t.writeln(value.stringify())
  t.snapshot(filename="navigation.json")
}

///|
test "routes share app state, ignore stale activations and resize without events" {
  let app = @navigation.runtime()
  guard @driver.Driver::new(app) is Ok(driver) else { fail("initial state") }
  let read = driver.command({ "cmd": "activate", "id": "open", "rev": 1 })
  guard read is { "sheet": "story", "rev": rev, .. } else {
    fail(read.stringify())
  }
  assert_true(
    driver.command({ "cmd": "activate", "id": "profile", "rev": rev })
    is { "ok": false, .. },
  )
  let model = app.model()
  let resize = driver.command({
    "cmd": "viewport",
    "width": 1024,
    "height": 700,
    "rev": rev,
  })
  guard resize
    is {
      "split": true,
      "navigation": { "rail_width": 208, .. },
      "rev": new_rev,
      ..
    } else {
    fail(resize.stringify())
  }
  assert_true(model == app.model())
  assert_true(
    driver.command({ "cmd": "activate", "id": "saved", "rev": rev })
    is { "ok": false, .. },
  )
  assert_true(
    driver.command({ "cmd": "activate", "id": "saved", "rev": new_rev })
    is { "sheet": Null, "navigation": { "selected": "saved", .. }, .. },
  )
  assert_true(app.model() is { route: Saved, reading: false, saved: false, .. })
}

///|
test "multiline editors share the MoonBit wire format with native hosts" (
  t : @test.Test,
) {
  let app = @navigation.runtime()
  ignore(app.snapshot())
  let page = app.dispatch(Go(Profile)).slices["main"]
  t.writeln(page.stringify())
  t.snapshot(filename="fields.json")
  guard @driver.Driver::new(app) is Ok(driver) else { fail("form") }
  let input : Json = {
    "cmd": "edit",
    "id": "note",
    "value": "山\r\n月🌙\r",
    "rev": 1,
  }
  guard driver.command(input) is { "ok": true, .. } else { fail("edit") }
  assert_eq(app.model().note, "山\n月🌙\n")
  assert_true(driver.command(input) is { "ok": false, .. })
  assert_true(
    driver.command({ "cmd": "content" }).stringify().contains("text_area"),
  )
  assert_false(
    driver.command({ "cmd": "content" }).stringify().contains("月🌙"),
  )
}
