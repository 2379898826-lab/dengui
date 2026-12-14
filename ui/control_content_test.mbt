///|
fn preferences(styled~ : Bool = true) -> @ui.UiLayout {
  let action = @ui.ui_event(1, confirm={
    title: Literal("Apply changes?"),
    body: None,
    confirm_label: Literal("OK"),
    cancel_label: Some(Literal("Cancel")),
    destructive: false,
  })
  let save = @ui.item(Button(@ui.ui_button("save", Literal("Save"), action)))
  let locked = @ui.item(
    Button(
      @ui.ui_button("locked", Literal("Locked"), @ui.ui_event(2), disabled=true),
    ),
  )
  let notify = @ui.item(
    Toggle(
      id="notify",
      title=Literal("Notifications"),
      subtitle=None,
      checked=true,
      action=@ui.ui_event(3),
    ),
  )
  let mode = @ui.item(
    Picker(id="mode", title=Literal("Mode"), style=Menu, selected="a", options=[
      { value: "a", label: Literal("Day"), action: @ui.ui_event(4), },
      { value: "b", label: Literal("Night"), action: @ui.ui_event(5), },
    ]),
  )
  let nodes = if styled {
    [
      save
      .style(Filled)
      .content(c => {
        @ui.row([c.label(), @ui.text("hint", Literal("Now"))], gap=6)
      }),
      locked.style(Outlined),
      notify
      .content(c => {
        @ui.text(c.id, if c.selected { Literal("On") } else { Literal("Off") })
      })
      .style(Plain),
      mode
      .style(Outlined)
      .content(
        c => {
          @ui.column([
            c.label(),
            @ui.text(
              "mark",
              if c.selected {
                Literal("Current")
              } else {
                Literal("Choose")
              },
            ),
          ])
        },
        gap=10,
      ),
    ]
  } else {
    [save, locked, notify, mode]
  }
  @ui.ui_page("settings", Literal("Settings"), [
    @ui.compose("controls", @ui.column(nodes, gap=12)),
  ])
}

///|
test "control content fixture for all hosts" (t : @test.Test) {
  t.writeln(preferences().to_json_value().stringify())
  t.snapshot(filename="control_content.json")
}

///|
test "control appearance preserves actions, confirmation, state and the flat fallback" {
  let page = preferences()
  assert_eq(page.screen, preferences(styled=false).screen)
  for typed in [true, false] {
    let session = @ui.UiSession::new()
    assert_eq(
      if typed {
        session.present_layout(page)
      } else {
        session.present_json(page.to_json_value())
      },
      Ok(()),
    )
    assert_true(
      session.command({ "cmd": "control", "id": "notify" })
      is { "control": { "role": "toggle", "selected": true, .. }, .. },
    )
    assert_true(
      session.command({ "cmd": "control", "id": "mode", "option": "a" })
      is { "control": { "role": "option", "selected": true, .. }, .. },
    )
    assert_true(
      session.command({ "cmd": "activate", "id": "locked", "rev": 1 })
      is { "ok": false, .. },
    )
    assert_true(
      session.command({ "cmd": "activate", "id": "save", "rev": 1 })
      is { "confirm": Object(_), "event_json"? : None, .. },
    )
    assert_true(
      session.command({ "cmd": "confirm", "rev": 2 })
      is { "event_json": { "event": 1, .. }, .. },
    )
    assert_true(
      session.command({
        "cmd": "activate",
        "id": "mode",
        "option": "b",
        "rev": 3,
      })
      is { "event_json": { "event": 5, .. }, .. },
    )
    assert_true(
      session.command({ "cmd": "activate", "id": "notify", "rev": 4 })
      is { "event_json": { "event": 3, .. }, .. },
    )
  }
}

///|
test "interactive and invalid label content cannot replace a live session" {
  let session = @ui.UiSession::new()
  let page = preferences()
  assert_eq(session.present_layout(page), Ok(()))
  let original = session.inspect_ui()
  let action = @ui.item(
    Button(@ui.ui_button("other", Literal("Other"), @ui.ui_event(9))),
  )
  for
    node in [
      action.content(_ => action),
      @ui.item(Divider).style(Filled),
      action.content(_ => @ui.image("art", "../x.png", Literal("x"))),
    ] {
    let bad = @ui.ui_page("bad", Literal("Bad"), [@ui.compose("invalid", node)])
    assert_true(session.present_layout(bad) is Err(_))
    assert_true(session.present_json(bad.to_json_value()) is Err(_))
  }
  let wire = page.to_json_value()
  guard wire
    is {
      "sections": [
        { "composition": { "children": [_, _, _, Object(picker)], .. }, .. },
      ],
      ..
    } else {
    fail("picker")
  }
  guard picker["children"] is Array(labels) else { fail("labels") }
  picker["children"] = [labels[0]]
  assert_true(session.present_json(wire) is Err(_))
  assert_eq(session.inspect_ui(), original)
}
