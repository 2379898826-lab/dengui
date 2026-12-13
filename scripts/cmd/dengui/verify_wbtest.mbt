///|
test "mobile windows use device sizes and desktop windows use logical units" {
  for mobile in ["ios", "android"] {
    @test.assert_raise(() => capture_spec(mobile, width="360"))
    @test.assert_raise(() => capture_spec(mobile, height="820"))
  }
  for desktop in ["web", "macos"] {
    @test.assert_raise(() => capture_spec(desktop, device="emulator-5554"))
  }
  @test.assert_raise(() => capture_spec("android", device="usb"))
  @test.assert_raise(() => capture_spec("unknown"))
}

///|
test "window cases preserve shared actions, case actions and checks" {
  let cases = window_cases({
    "taps": ["open"],
    "expect": { "screen": "inbox", "enabled": ["save"] },
    "cases": [
      {
        "name": "narrow",
        "target": "web",
        "width": 390,
        "expect": { "hidden": ["row"] },
      },
      {
        "name": "wide",
        "target": "macos",
        "dark": true,
        "taps": ["row"],
        "expect": { "left_of": [["row", "save"]] },
      },
    ],
  })
  assert_eq(cases[0].spec.options.taps, ["open"])
  assert_eq(cases[0].spec.options.width, 390)
  assert_eq(cases[1].spec.options.taps, ["open", "row"])
  assert_true(cases[1].spec.options.dark)
  let row = ControlFrame::{
    id: "row",
    enabled: true,
    x: 5,
    y: 5,
    width: 40,
    height: 40,
  }
  let save = { ..row, id: "save", x: 45, }
  assert_eq(check_window("inbox", [save], cases[0].checks), [])
  assert_eq(check_window("inbox", [row, save], cases[1].checks), [])
  assert_eq(check_window("inbox", [row, save], cases[0].checks), [
    "expected hidden row",
  ])
  assert_eq(check_window("inbox", [save, row, row], cases[1].checks), [
    "expected one visible row, found 2",
  ])
  assert_eq(
    check_window("inbox", [row, { ..save, x: 44.5, }], cases[1].checks),
    ["expected row left of save"],
  )
  assert_eq(
    check_window("other", [row, { ..save, enabled: false, }], cases[1].checks).length(),
    2,
  )
  let checks = window_checks({
    "visible": ["row"],
    "disabled": ["save"],
    "above": [["row", "save"]],
  })
  assert_eq(
    check_window("inbox", [row, { ..save, enabled: false, y: 46, }], checks),
    [],
  )
  assert_true(row.within(45, 45))
  assert_false(row.within(42, 45))
  assert_false(ControlFrame::within({ ..row, y: -2, }, 45, 45))
  assert_false(ControlFrame::within({ ..row, height: 0, }, 45, 45))
}

///|
test "malformed matrix input never reaches an app build" {
  let ok : Json = { "name": "wide", "target": "web" }
  let invalid : Array[Json] = [
    { "cases": [] },
    { "cases": [ok, { "name": "WIDE", "target": "web" }] },
    { "cases": [{ "name": "../one", "target": "web" }] },
    { "cases": [{ "name": "test", "target": "web", "widh": 320 }] },
    { "cases": [{ "name": "test", "target": "web", "height": "100" }] },
    { "cases": [{ "name": "test", "target": "ios", "height": 800 }] },
    { "cases": [ok], "expect": { "visiible": ["open"] } },
    { "cases": [ok], "expect": { "visible": [""] } },
    { "cases": [ok], "expect": { "sheet": "" } },
    { "cases": [ok], "expect": { "sheet": false } },
    { "cases": [ok], "expect": { "split": "false" } },
    { "cases": [ok], "expect": { "above": [["a"]] } },
    { "cases": [ok], "expect": { "left_of": [["a", "a"]] } },
    { "cases": [ok], "taps": [""] },
    { "cases": [ok], "tap": ["go"] },
    { "cases": [ok], "expect": null },
  ]
  for item in invalid {
    @test.assert_raise(() => ignore(window_cases(item)))
  }
}

///|
test "window checks distinguish a local sheet, an inline selection and a closed page" {
  let detail = window_checks({ "sheet": "detail-3", "split": true })
  let closed = window_checks({ "sheet": null, "split": false })
  assert_eq(check_window("mail", [], closed), [])
  assert_eq(check_window("mail", [], detail, sheet="detail-3", split=true), [])
  assert_eq(check_window("mail", [], detail, sheet="detail-1").length(), 2)
  assert_eq(check_window("mail", [], closed, sheet="list").length(), 1)
  assert_false(valid_presentation(null, true))
  assert_false(valid_presentation("", false))
  assert_false(valid_presentation("edit", null))
  assert_true(valid_presentation("edit", true))
}

///|
test "safe-area, font and motion overrides cannot silently disappear" {
  let web = capture_spec(
    "web",
    width="874",
    height="402",
    safe_area?=inset_argument("0,62,21,62"),
    font_scale="1.5",
    reduce_motion=true,
    locale="ar_EG",
    rtl=true,
  )
  assert_eq(web.options.locale, "ar-EG")
  assert_true(web.options.rtl)
  @test.assert_raise(() => capture_spec("web", locale="en\" data-id=\"invalid"))
  assert_eq(web.options.font_scale, Some(1.5))
  assert_eq(web.options.safe_area, [0, 62, 21, 62])
  assert_true(web.options.reduce_motion)
  for
    bad in [
      "0,1", "0,-1,0,0", "0,1,0,1,0", "null,3,2,1", "370,0,370,0", "0,470,0,470",
    ] {
    @test.assert_raise(() => capture_spec("web", safe_area?=inset_argument(bad)))
  }
  for bad in ["0", "false", "-1", "1;overflow:hidden"] {
    @test.assert_raise(() => capture_spec("web", font_scale=bad))
  }
  @test.assert_raise(() => capture_spec("macos", font_scale="1.5"))
  for mobile in ["android", "ios"] {
    assert_eq(capture_spec(mobile).options.font_scale, None)
    assert_eq(
      capture_spec(mobile, font_scale="1.6").options.font_scale,
      Some(1.6),
    )
    for bad in ["0.01", "4.1", "false"] {
      @test.assert_raise(() => capture_spec(mobile, font_scale=bad))
    }
  }
  for target in ["macos", "android", "ios"] {
    @test.assert_raise(() => capture_spec(target, safe_area=[0, 1, 0, 1]))
    assert_true(capture_spec(target, reduce_motion=true).options.reduce_motion)
    let native = capture_spec(target, rtl=true, locale="ar_EG")
    assert_true(native.options.rtl)
    assert_eq(native.options.locale, "ar-EG")
    @test.assert_raise(() => capture_spec(target, locale="en/US"))
  }
}

///|
test "shared control bounds include device rounding but never mask a small target" {
  let minimum = window_checks({ "min_size": { "primary": [72, 44] } })
  let first = ControlFrame::{
    id: "primary",
    enabled: true,
    x: 8,
    y: 5,
    width: 72,
    height: 44,
  }
  let second = { ..first, id: "secondary", enabled: false, }
  assert_eq(check_window("app", [first], minimum), [])
  assert_eq(
    check_window("app", [{ ..first, height: 43.9, }], minimum).length(),
    1,
  )
  assert_eq(
    check_window("app", [{ ..first, width: 71.9, }], minimum).length(),
    1,
  )
  assert_eq(check_window("app", [second], minimum).length(), 1)
  for
    axis in [
      "top", "bottom", "left", "right", "width", "height", "center_x", "center_y",
    ] {
    let pairs : Map[String, Json] = Map([])
    pairs[axis] = [["primary", "secondary"]]
    let checks = window_checks({ "aligned": Json::object(pairs) })
    assert_eq(check_window("app", [first, second], checks), [])
    assert_eq(check_window("app", [first, first, second], checks).length(), 1)
    let off = { ..second, x: 14, y: 20, width: 90, height: 50, }
    assert_eq(check_window("app", [first, off], checks).length(), 1)
  }
  let same = window_checks({
    "aligned": {
      "center_y": [["primary", "secondary"]],
      "width": [["primary", "secondary"]],
    },
    "left_of": [["primary", "secondary"]],
  })
  assert_eq(
    check_window(
      "app",
      [first, { ..second, x: 100, y: 3, height: 48, width: 73, }],
      same,
    ),
    [],
  )
  assert_eq(
    check_window(
      "app",
      [first, { ..second, x: 100, y: 6.1, width: 73.1, }],
      same,
    ).length(),
    2,
  )
}

///|
test "malformed geometry checks fail before opening a window" {
  let invalid : Array[Json] = [
    { "min_size": {} },
    { "min_size": { "save": [44] } },
    { "min_size": { "save": [44, 0] } },
    { "min_size": { "save": [-1, 44] } },
    { "min_size": { "": [44, 44] } },
    { "min_size": { "a": ["44", 44] } },
    { "min_size": { "save": [1, 2, 3] } },
    { "aligned": {} },
    { "aligned": { "x": [["a", "b"]] } },
    { "aligned": { "width": [] } },
    { "aligned": { "top": [["a"]] } },
    { "aligned": { "top": [["a", "a"]] } },
    { "aligned": { "center_x": [["", "b"]] } },
  ]
  for raw in invalid {
    @test.assert_raise(() => ignore(window_checks(raw)))
  }
}

///|
test "select windows in matrix order, fail on a typo, never include command paths in cards" {
  let cases = window_cases({
    "cases": [
      { "name": "book", "target": "web" },
      { "name": "phone", "target": "ios" },
      { "name": "split", "target": "macos" },
    ],
  })
  assert_eq(select_windows(cases, None).length(), 3)
  assert_eq(select_windows(cases, Some("split, book")).map(item => item.name), [
    "book", "split",
  ])
  for invalid in ["", "  ", "phone,", "phone,phone", "tablet", ",book"] {
    @test.assert_raise(() => ignore(select_windows(cases, Some(invalid))))
  }
  let issue = render_issue(
    "Failure: /path:23: FAILED: command failed (exit -9): /home/tool --user=private\ncommand log",
  )
  assert_eq(issue, "renderer process exited with code -9")
  assert_eq(
    render_issue(
      "FAILED: iOS capture failed\n/private/tests: DecodingError.typeMismatch: payload",
    ),
    "iOS capture could not decode its request",
  )
  assert_eq(
    render_issue(
      "Android capture failed\nINSTRUMENTATION_RESULT: shortMsg=Process crashed.\n/private/tmp",
    ),
    "Android capture process crashed",
  )
  assert_eq(
    render_issue(
      "Android capture failed\nExpected one visible, enabled control with ID private-id",
    ),
    "Android capture could not find one visible, enabled tap target",
  )
  assert_false(render_issue("Error: /home/user/window").contains("/home"))
  let card = render_failure_card(cases[0], "<bad & >")
  assert_true(card.contains("&lt;bad &amp; &gt;"))
  assert_true(card.contains("--only book"))
  assert_false(card.contains("<img"))
}

///|
test "read back measured preferences and reject captures with missing overrides" {
  let fields : Map[String, Json] = {
    "locale": "ar-EG",
    "rtl": true,
    "reduce_motion": true,
    "font_scale": 1.6,
  }
  let ios = capture_spec(
    "ios",
    locale="ar_eg",
    rtl=true,
    font_scale="1.6",
    reduce_motion=true,
  )
  let android = { ..ios, target: "android", }
  assert_true(
    ios.options.native_request(bundle="demo")
    is {
      "bundle": "demo",
      "font_scale": 1.6,
      "rtl": true,
      "reduce_motion": true,
      ..
    },
  )
  assert_true(
    android.options.native_request()
    is { "font_scale": 1.6, "bundle"? : None, .. },
  )
  assert_true(
    capture_spec("android").options.native_request()
    is { "font_scale"? : None, "reduce_motion": false, .. },
  )
  android.check_preferences(fields)
  @test.assert_raise(() => ios.check_preferences(fields))
  fields["dynamic_type"] = "UICTContentSizeCategoryAccessibilityM"
  fields["font_scale"] = 1.647
  ios.check_preferences(fields)
  @test.assert_raise(() => android.check_preferences(fields))
  fields["reduce_motion"] = false
  @test.assert_raise(() => ios.check_preferences(fields))
  fields["reduce_motion"] = true
  fields["rtl"] = false
  @test.assert_raise(() => ios.check_preferences(fields))
  fields["rtl"] = true
  fields["locale"] = "ar"
  @test.assert_raise(() => ios.check_preferences(fields))
  fields["locale"] = "ar-EG"
  fields["font_scale"] = 1.6
  fields["safe_area"] = [0, 24, 0, 8]
  let web = {
    ..ios,
    target: "web",
    options: { ..ios.options, safe_area: [0, 24, 0, 8], },
  }
  web.check_preferences(fields)
  fields["safe_area"] = [0, 8, 0, 24]
  @test.assert_raise(() => web.check_preferences(fields))
}

///|
async test "window builds are local to one run and ABI and can retry after failure" {
  let artifacts = Map([])
  let failed = build_once(artifacts, SimulatorApp, () => fail("compile failed")) catch {
    _ => "retry"
  }
  assert_eq(failed, "retry")
  assert_true(artifacts.is_empty())
  let mut compiled = 0
  for
    key in [
      WebDocument,
      MacApp,
      SimulatorApp,
      EmulatorApk("arm64-v8a"),
      EmulatorApk("x86_64"),
    ] {
    let first = build_once(artifacts, key, () => {
      compiled += 1
      compiled.to_string()
    })
    let next = build_once(artifacts, key, () => fail("unexpected rebuild"))
    assert_eq(next, first)
  }
  assert_eq(compiled, 5)
  assert_eq(build_once({}, SimulatorApp, () => "fresh"), "fresh")
}
