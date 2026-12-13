///|
test "progress supports localized text, unknown amounts and large ranges" {
  let unknown = @ui.progress(
    "task",
    Key("task.name", {}),
    label=Key("task.busy", {}),
  )
  let screen = @ui.ui_screen("jobs", Literal("Jobs"), [
    @ui.ui_section("s", [unknown]),
  ])
  assert_eq(@ui.collect_i18n_keys(screen), ["task.name", "task.busy"])
  assert_eq(@ui.UiItem::from_json_value(unknown.to_json_value()), Ok(unknown))
  assert_true(unknown.to_json_value() is { "completed": Null, .. })
  for
    (n, total, expected) in [
      (-5, 0, "0%"),
      (5, 4, "100%"),
      (1, 3, "33%"),
      (2147483646, 2147483647, "99%"),
      (2147483647, 2147483647, "100%"),
    ] {
    let p = @ui.progress("p", Literal("Progress"), completed=n, total~)
    let json = p.to_json_value()
    assert_true(
      json is { "label": { "text": String(t), .. }, .. } && t == expected,
    )
    assert_eq(@ui.UiItem::from_json_value(json), Ok(p))
  }
  assert_false(
    @ui.audit_safety(
      @ui.ui_screen("j", Literal("Jobs"), [
        @ui.ui_section("s", [unknown, unknown]),
      ]),
    ).is_empty(),
  )
}

///|
test "malformed progress never becomes a display or control" {
  let p = @ui.progress("p", Literal("Progress"), completed=1, total=4)
  guard p.to_json_value() is Object(base) else { fail("item") }
  let values : Array[(String, Json)] = [
    ("total", 0),
    ("completed", -1),
    ("completed", 5),
    ("completed", 1.5),
    ("completed", "2"),
    ("total", 2147483648.0),
    ("title", Json::null()),
    ("label", false),
    ("id", ""),
  ]
  for (field, v) in values {
    let obj = base.copy()
    obj[field] = v
    assert_true(@ui.UiItem::from_json_value(Json::object(obj)) is Err(_))
  }
  let session = @ui.UiSession::new()
  let screen = @ui.ui_screen("jobs", Literal("Jobs"), [@ui.ui_section("s", [p])])
  assert_eq(session.present(screen), Ok(()))
  assert_true(
    session.command({ "cmd": "content" })
    is {
      "items": [
        { "item": { "kind": "progress", "completed": 1, "total": 4, .. }, .. },
      ],
      ..
    },
  )
  assert_true(
    session.command({ "cmd": "activate", "id": "p", "rev": 1 })
    is { "ok": false, .. },
  )
}
