///|
test "a stream retains revisions, handles invalid frames and checks numeric references" {
  let core : @core.Core[Int32, Int32] = @ui.app(
    init=() => @core.pure(0),
    update=(delta, count) => @core.pure(count + delta),
    view=(count, _) => {
      @ui.ui_page("counter", Literal(count.to_string()), [
        @ui.stack([
          @ui.ui_section("actions", [
            Button(@ui.ui_button("add", Literal("Add"), @ui.ui_event(1))),
          ]),
        ]),
      ])
    },
  )
  guard @driver.Driver::new(core) is Ok(driver) else { fail("no screen") }
  for
    invalid in [
      b"", b"\xff", b"[]", b"private", b"{\"cmd\":\"activate\",\"id\":\"add\",\"rev\":\"current\"}",
    ] {
    let r = reply(driver, invalid)
    assert_true(r is { "ok": false, "rev": 1, .. })
    assert_false(r.stringify().contains("private"))
    assert_eq(core.model(), 0)
  }
  let add = b"{\"cmd\":\"activate\",\"id\":\"add\",\"rev\":1}"
  assert_true(
    reply(driver, add) is { "ok": true, "rev": next, .. } && next != 1,
  )
  assert_true(reply(driver, add) is { "ok": false, .. })
  assert_eq(core.model(), 1)
  assert_true(
    reply(driver, b"{\"cmd\":\"content\"}\r")
    is { "ok": true, "title": { "text": "1", .. }, .. },
  )
}
