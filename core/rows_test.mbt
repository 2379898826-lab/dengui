///|
test "lazy rows are bounded, generation-checked and isolated across hosts and replay" {
  let mut calls = 0
  let source : @core.Slice[DebugTestModel] = @core.Slice::rows(
    fn(m, e) { (m.items.length(), e.locale) },
    count=fn(_) { 2147483647 },
    item=fn(key, i) {
      calls += 1
      Json((key.0, key.1, i))
    },
  )
  let host = @core.Core::with_slices(
    debug_test_spec(),
    { "data": source },
    mirror=true,
  )
  let other = @core.Core::with_slices(debug_test_spec(), { "data": source })
  assert_true(host.read_rows("data") is Err(_))
  let first = host.snapshot()
  assert_true(
    first.slices["data"] is { "generation": 1, "count": 2147483647, .. },
  )
  ignore(other.snapshot())
  assert_eq(calls, 0)
  for (offset, limit) in [(-1, 1), (0, 0), (0, 101)] {
    assert_true(host.read_rows("data", offset~, limit~) is Err(_))
  }
  assert_true(host.read_rows("bad") is Err(_))
  assert_true(host.read_rows("data", generation=2) is Err(_))
  assert_eq(calls, 0)
  guard host.read_rows("data", offset=2147483645, limit=10, generation=1)
    is Ok(page) else {
    fail("last page")
  }
  assert_eq(calls, 2)
  assert_true(page.items is [[1, _, 2147483645], [1, _, 2147483646]])
  assert_true(page.to_json_value() is { "next_offset": Null, .. })
  assert_eq(host.rev(), first.rev)
  ignore(host.debug_command("{\"cmd\":\"trace_start\"}"))
  ignore(host.dispatch(AddItem("new")))
  assert_true(host.read_rows("data", generation=1) is Err(_))
  guard host.read_rows("data", limit=1, generation=2) is Ok(current) else {
    fail("generation")
  }
  assert_true(current.items is [[2, _, 0]])
  ignore(host.set_env_json("{\"locale\":\"ja\"}"))
  assert_true(host.read_rows("data", generation=2) is Err(_))
  let get = host.debug_command(
    (
      #|{"cmd":"slice_page","key":"data","generation":3,"offset":7,"limit":2}
    ),
  )
  assert_true(
    @json.parse(get)
    is { "next_offset": 9, "items": [[2, "ja", 7], [2, "ja", 8]], .. },
  )
  for g in ["1", "0", "-1", "3.1", "null"] {
    assert_true(
      @json.parse(
        host.debug_command(
          "{\"cmd\":\"slice_page\",\"key\":\"data\",\"generation\":" + g + "}",
        ),
      )
      is { "ok": false, .. },
    )
  }
  ignore(host.debug_command("{\"cmd\":\"trace_stop\"}"))
  let result = host.debug_command("{\"cmd\":\"trace_replay\"}")
  assert_true(@json.parse(result) is { "verified": true, "replayed": 2, .. })
  assert_eq(calls, 5)
  guard other.read_rows("data", limit=1, generation=1) is Ok(original) else {
    fail("shared cache")
  }
  assert_true(original.items is [[1, _, 0]])
}
