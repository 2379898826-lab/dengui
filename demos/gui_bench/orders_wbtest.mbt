///|
test "one million amounts are a stable descending permutation" {
  let model = Orders::new(1000000)
  model.toggle_sort()
  let seen = FixedArray::make(1000000, false)
  let mut prior = 501000
  let mut last = -1
  for id in model.indices {
    let value = (id.to_int64() * 7919L % 500000L + 1000L).to_int()
    if value > prior || (value == prior && id <= last) || seen[id] {
      fail("wrong order or duplicate index")
    }
    seen[id] = true
    prior = value
    last = id
  }
  model.toggle_sort()
  assert_eq(model.indices[999999], 999999)
  assert_true(
    model.window(0.0, 756)
    is { "rows": [[0, 1000, 0], [1, 8919, 37], ..], "sorted": false, .. },
  )
}
