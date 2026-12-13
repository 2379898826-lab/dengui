///|
test "bench measured scrolling and direct seeks" (b : @bench.T) {
  let n = 1000000
  let rows = @ui.MeasuredRows::new(n, estimate=80.0)
  b.bench(name="measure_10000_consecutive", fn() {
    let fresh = @ui.MeasuredRows::new(n, estimate=80.0)
    for i in 0..<10000 {
      ignore(fresh.measure(i, 60.25 + (i % 57).to_double()))
    }
    b.keep(fresh)
  })
  for i in 0..<n {
    ignore(rows.measure(i, 60.25 + (i % 57).to_double()))
  }
  let mut i = 0
  b.bench(name="seek_measured_million", fn() {
    i = (i + 7919) % n
    let scroll = rows.restore(
      @ui.RowAnchor::at(i),
      viewport=640.0,
      extent_limit=8000000.0,
    )
    b.keep(rows.window(scroll~, viewport=640.0, extent_limit=8000000.0))
  })
}
