///|
test "compressed scroll reaches every boundary with bounded rows" {
  for count in [0, 1, 14, 15, 10000, 1000000] {
    for height in [1, 52, 756, 1500] {
      let mut prev = 0
      for i in 0..<=100 {
        let w = @ui.row_window(
          count,
          row_height=52,
          viewport=height,
          scroll=i.to_double() * 80000.0,
          extent_limit=8000000,
        )
        assert_true(
          w.start >= 0 &&
          w.start <= w.first &&
          w.first <= w.end &&
          w.end <= count,
        )
        assert_true(w.first >= prev && w.extent <= 8000000.0)
        assert_true(w.end - w.start <= (height + 51) / 52 + 9)
        if i == 0 {
          assert_eq(w.start, 0)
        }
        if i == 100 {
          assert_eq(w.end, count)
          assert_eq(w.offset + (w.end - w.start).to_double() * 52.0, w.extent)
        }
        prev = w.first
      }
    }
  }
}

///|
test "partial rows, negative bounce and invalid dimensions" {
  let w = @ui.row_window(
    30,
    row_height=52,
    viewport=52,
    scroll=52.5,
    overscan=0,
  )
  assert_eq((w.first, w.end, w.offset), (1, 3, 52.0))
  assert_eq(@ui.row_window(5, row_height=0, viewport=80, scroll=10.0).end, 0)
  assert_eq(@ui.row_window(5, row_height=24, viewport=0, scroll=10.0).end, 0)
  assert_eq(
    @ui.row_window(5, row_height=24, viewport=48, scroll=-8.0, overscan=-1).end,
    2,
  )
  assert_eq(
    @ui.row_window(5, row_height=24, viewport=48, scroll=0.0 / 0.0).first,
    0,
  )
}
