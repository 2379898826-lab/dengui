///|
test "shared section motion timeline includes interruption and exact recovery" (
  t : @test.Test,
) {
  let motion = @ui.motion(180, [Fade, Scale(97)], curve=EaseInOut)
  let samples = []
  let mut last : Double? = None
  let mut previous : Array[String] = ["a"]
  for
    (time, ids) in [
      (0, ["a"]),
      (10, ["b", "a"]),
      (110, ["c", "b", "a"]),
      (240, ["c", "b", "a"]),
      (290, ["d", "c", "b"]),
      (310, ["c", "d", "b"]),
      (430, ["c", "d"]),
      (609, ["e", "c", "d"]),
      (789, ["f", "e", "c"]),
    ] {
    let changed = previous != ids
    let since_previous_ms = last.map(t => time.to_double() - t)
    let animate = changed && motion.should_reveal(since_previous_ms?)
    let inserted = ids.filter(id => !previous.contains(id))
    samples.push(
      Json::object({
        "time": Json(time),
        "ids": Json(ids),
        "changed": Json(changed),
        "animate": Json(animate),
        "reveal": if animate {
          Json(inserted)
        } else {
          Json::array([])
        },
      }),
    )
    if changed {
      last = Some(time.to_double())
    }
    previous = ids
  }
  t.writeln(
    Json::object({ "motion": Json(motion), "samples": Json(samples) }).stringify(
      indent=2,
    ),
  )
  t.snapshot(filename="row_motion.json")
}

///|
test "an empty entry effect stays settled" {
  let motion = @ui.motion(100, [])
  assert_false(motion.should_reveal())
  assert_eq(motion.sample(0.0).progress, 1.0)
}

///|
test "native hosts share the MoonBit motion samples" (t : @test.Test) {
  let examples : Array[Json] = []
  for
    motion in [
      @ui.motion(220, [Fade, Rise(6)]),
      @ui.motion(180, [Fade, Scale(97)], curve=EaseInOut),
      @ui.motion(200, [Scale(120), Rise(-12)], curve=Linear),
      @ui.motion(0, [Fade, Rise(4)]),
    ] {
    let frames = []
    for part in 0..<=4 {
      let ms = motion.ms * part / 4
      frames.push(
        Json::object({
          "elapsed": Json(ms),
          "frame": Json(motion.sample(ms.to_double())),
        }),
      )
    }
    examples.push(
      Json::object({
        "motion": Json(motion),
        "samples": Json::array(frames),
        "burst": Json(motion.sample(0.0, since_previous_ms=100.0)),
      }),
    )
  }
  t.writeln(Json::array(examples).stringify(indent=2))
  t.snapshot(filename="motion.json")
}

///|
test "timing curves are monotone and interrupted values snap to rest" {
  for curve in [@ui.UiCurve::EaseOut, EaseInOut, Linear] {
    let m = @ui.motion(200, [Fade, Rise(8), Scale(80)], curve~)
    assert_eq(m.sample(-1.0).opacity, 0.0)
    assert_eq(m.sample(0.0, since_previous_ms=200.0).opacity, 0.0)
    assert_eq(m.sample(0.0, since_previous_ms=199.99), m.sample(200.0))
    assert_eq(m.sample(500.0).offset_y, 0.0)
    let mut previous = 0.0
    for i in 1..<=200 {
      let f = m.sample(i.to_double())
      assert_true(f.progress > previous && f.progress <= 1.0)
      previous = f.progress
    }
    let half = m.sample(100.0)
    let expected = if curve == EaseOut { 0.684643 } else { 0.5 }
    assert_true((half.progress - expected).abs() < 0.000001)
  }
}

///|
test "an agent can predict a value reveal without consuming the revision" {
  let session = @ui.UiSession::new()
  let group = @ui.stack(
    [@ui.ui_section("status", [Divider])],
    motion=@ui.motion(200, [Fade, Rise(4)], curve=Linear),
  )
  let page = @ui.ui_page("home", Literal("Home"), [group])
  assert_eq(session.present_layout(page), Ok(()))
  let before = session.inspect_ui()
  let sample : Json = { "cmd": "layout", "width": 360, "elapsed_ms": 50 }
  assert_true(
    session.command(sample)
    is {
      "groups": [{ "frame": { "offset_y": 3, "opacity": 0.25, .. }, .. }],
      ..
    },
  )
  for
    query in [
      Json::object({
        "cmd": "layout",
        "width": 360,
        "elapsed_ms": 50,
        "reduce_motion": true,
      }),
      {
        "cmd": "layout",
        "width": 360,
        "elapsed_ms": 0,
        "since_previous_ms": 100,
      },
    ] {
    assert_true(
      session.command(query)
      is {
        "groups": [
          { "frame": { "opacity": 1, "offset_y": 0, "scale": 1, .. }, .. },
        ],
        ..
      },
    )
  }
  for
    query in [
      Json::object({ "cmd": "layout", "width": 360, "elapsed_ms": -1 }),
      { "cmd": "layout", "width": 360, "elapsed_ms": "now" },
      { "cmd": "layout", "width": 360, "since_previous_ms": 0 },
      {
        "cmd": "layout",
        "width": 360,
        "elapsed_ms": 50,
        "since_previous_ms": -1,
      },
    ] {
    assert_true(session.command(query) is { "ok": false, .. })
  }
  assert_eq(session.inspect_ui(), before)
}
