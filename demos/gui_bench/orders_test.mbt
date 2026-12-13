///|
test "bench scroll windows and stable sort round trips" (b : @bench.T) {
  for n in [10000, 1000000] {
    let model = @gui_bench.Orders::new(n)
    let mut scroll = 0
    b.bench(name="list_window_wire_\{n}", fn() {
      scroll = (scroll + 117) % (if n == 10000 { 519244 } else { 7999244 })
      b.keep(model.window(scroll.to_double(), 756).stringify())
    })
    b.bench(name="list_sort_restore_\{n}", fn() {
      model.toggle_sort()
      model.toggle_sort()
      b.keep(model)
    })
  }
}
