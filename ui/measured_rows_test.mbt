///|
test "measured boundaries are half open, stable under changes and invalid readings" {
  let rows = @ui.MeasuredRows::new(5, estimate=10.0)
  for i in [-1, 5, 2147483647] {
    assert_false(rows.measure(i, 5.0))
  }
  for h in [0.0, -1.0, 10.0, 0.0 / 0.0, 1.0 / 0.0] {
    assert_false(rows.measure(1, h))
  }
  assert_true(rows.measure(0, 3.5))
  assert_true(rows.measure(1, 17.25))
  assert_eq(rows.offset(-1), 0.0)
  assert_eq(rows.offset(2), 20.75)
  assert_eq(rows.restore(@ui.RowAnchor::at(2), viewport=10.0), 20.75)
  assert_eq(rows.restore(@ui.RowAnchor::at(-1), viewport=10.0), 0.0)
  assert_eq(rows.restore(@ui.RowAnchor::at(99), viewport=20.0), 30.75)
  assert_eq(rows.offset(6), 50.75)
  let w = rows.window(scroll=3.5, viewport=17.25, overscan=0)
  assert_eq((w.first, w.start, w.end, w.offset), (1, 1, 2, 3.5))
  let a = rows.anchor(scroll=20.5, viewport=10.0)
  assert_eq((a.index, a.inset, a.bottom), (1, 17.0, false))
  assert_eq(rows.restore(a, viewport=10.0), 20.5)
  ignore(rows.measure(0, 5.0))
  assert_eq(rows.restore(a, viewport=10.0), 22.0)
  ignore(rows.measure(1, 6.0))
  assert_eq(rows.restore(a, viewport=10.0), 10.0)
  let next = @ui.MeasuredRows::new(5, estimate=80.0)
  assert_eq(next.restore(a, viewport=40.0), 97.0)
  assert_true(rows.measure(0, 10.0))
  assert_true(rows.measure(1, 10.0))
  assert_eq(rows.offset(5), 50.0)
  let invalid = @ui.MeasuredRows::new(-5, estimate=0.0)
  assert_eq(invalid.count, 0)
  assert_eq(invalid.window(scroll=50.0, viewport=10.0).end, 0)
  assert_eq(rows.window(scroll=0.0, viewport=0.0).end, 0)
  assert_eq(invalid.restore(a, viewport=10.0), 0.0)
  assert_eq(rows.anchor(scroll=0.0 / 0.0, viewport=8.0).index, 0)
  assert_false(invalid.anchor(scroll=0.0, viewport=10.0).bottom)
}

///|
test "sparse index reaches Int32 limit and keeps compressed bottom anchored" {
  let n = 2147483647
  let rows = @ui.MeasuredRows::new(n, estimate=80.0)
  assert_true(rows.measure(n - 1, 40.0))
  assert_true(rows.measure(0, 120.0))
  let w = rows.window(
    scroll=1.0 / 0.0,
    viewport=200.0,
    extent_limit=8000000.0,
    overscan=0,
  )
  assert_eq(
    (w.first, w.end, w.offset, w.extent),
    (n - 3, n, 7999800.0, 8000000.0),
  )
  let pinned = rows.anchor(
    scroll=7999800.0,
    viewport=200.0,
    extent_limit=8000000.0,
  )
  assert_true(pinned.bottom)
  assert_true(rows.measure(n - 1, 800.0))
  assert_eq(
    rows.restore(pinned, viewport=500.0, extent_limit=8000000.0),
    7999500.0,
  )
  let expanded = rows.window(
    scroll=7999500.0,
    viewport=500.0,
    extent_limit=8000000.0,
    overscan=2147483647,
  )
  assert_eq((expanded.start, expanded.first, expanded.end), (0, n - 1, n))
  let a = rows.anchor(scroll=3333.0, viewport=500.0, extent_limit=8000000.0)
  assert_true(
    (rows.restore(a, viewport=500.0, extent_limit=8000000.0) - 3333.0).abs() <
    0.0001,
  )
}

///|
test "overrides cancel and reset on both sides of a block boundary" {
  for n in [31, 32, 33, 63, 64, 65, 289] {
    let rows = @ui.MeasuredRows::new(n, estimate=50.0)
    for i in 0..<n {
      assert_true(rows.measure(i, if i % 2 == 0 { 30.5 } else { 69.5 }))
    }
    for i in 0..<n {
      let top = i.to_double() * 50.0 - (i % 2).to_double() * 19.5
      assert_eq(rows.offset(i), top)
      let w = rows.window(
        scroll=top,
        viewport=rows.offset(i + 1) - top,
        overscan=0,
      )
      assert_eq((w.start, w.end, w.offset), (i, i + 1, top))
    }
    for i in 0..<n {
      assert_true(rows.measure(i, 50.0))
      assert_false(rows.measure(i, 50.0))
    }
    assert_eq(rows.offset(n), n.to_double() * 50.0)
    assert_true(rows.measure(n - 1, 45.0))
    assert_true(rows.measure(n - 1, 55.0))
    assert_true(rows.measure(n - 1, 50.0))
    assert_eq(rows.offset(n), n.to_double() * 50.0)
  }
}

///|
test "decimal row estimates agree at measured and untouched boundaries" {
  let rows = @ui.MeasuredRows::new(2000, estimate=80.1)
  for i in 0..<2000 {
    if i % 93 < 4 {
      ignore(rows.measure(i, 41.7 + (i % 7).to_double()))
    }
  }
  for i in 0..<1999 {
    let scroll = rows.offset(i)
    assert_eq(rows.anchor(scroll~, viewport=20.0).index, i)
  }
}

///|
test "a leading gap anchors the next visible card even after reflow" {
  let rows = @ui.MeasuredRows::new(100, estimate=97.0)
  let viewport = 400.0
  let gap = 12.0
  let top = rows.offset(32)
  let a = rows.anchor(scroll=top - 1.25, viewport~, gap~)
  assert_eq((a.index, a.inset), (32, -1.25))
  assert_eq(rows.anchor(scroll=top - gap, viewport~, gap~).index, 32)
  assert_eq(rows.anchor(scroll=top - gap - 0.25, viewport~, gap~).index, 31)
  assert_true(rows.measure(31, 173.5))
  assert_eq(rows.restore(a, viewport~), rows.offset(32) - 1.25)
  let narrow = @ui.MeasuredRows::new(100, estimate=147.0)
  assert_eq(narrow.restore(a, viewport~), narrow.offset(32) - 1.25)
  assert_eq(@ui.MeasuredRows::new(1, estimate=500.0).restore(a, viewport~), 0.0)
}

///|
test "compressed seek and recapture keep the requested leading row" {
  let rows = @ui.MeasuredRows::new(1000000, estimate=97.0)
  let viewport = 688.0
  let extent_limit = 8000000.0
  for k in 0..<1000 {
    let i = k * 79139 % 999980
    ignore(rows.measure(i, 80.5))
    let scroll = rows.restore(@ui.RowAnchor::at(i), viewport~, extent_limit~)
    let a = rows.anchor(scroll~, viewport~, extent_limit~)
    assert_eq(a.index, i)
    assert_true(a.inset < 0.000001)
    assert_eq(rows.window(scroll~, viewport~, extent_limit~).first, i)
  }
}

///|
test "quickcheck sparse prefix lookup agrees with linear measurement" {
  @qc.quick_check_fn(
    fn(ops : Array[Int32]) {
      let n = 257
      let rows = @ui.MeasuredRows::new(n, estimate=24.0)
      let heights = FixedArray::make(n, 24.0)
      for raw in ops {
        let seed = raw & 2147483647
        let i = seed % n
        let h = (seed / 37 % 401 + 1).to_double() / 4.0
        if rows.measure(i, h) != (heights[i] != h) {
          return false
        }
        heights[i] = h
        let viewport = (seed / 7 % 108 + 1).to_double()
        let y = (seed % 14000).to_double() / 2.0
        let w = rows.window(viewport~, scroll=y, overscan=0)
        let a = rows.anchor(viewport~, scroll=y)
        let mut total = 0.0
        for v in heights {
          total += v
        }
        let top = y.min((total - viewport).max(0.0))
        let mut first = 0
        let mut end = 0
        let mut prefix = 0.0
        let mut before = 0.0
        for v in heights {
          if prefix < top + viewport {
            end += 1
          }
          prefix += v
          if prefix <= top {
            first += 1
            before = prefix
          }
        }
        if w.extent != total ||
          w.first != first ||
          w.start != first ||
          w.offset != before ||
          w.end != end ||
          rows.restore(a, viewport~) != top {
          return false
        }
      }
      true
    },
    max_success=250,
    max_size=70,
  )
}
