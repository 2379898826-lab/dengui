///|
test "one million orders stay indexed across source changes" {
  let app = @catalog.runtime()
  guard @driver.Driver::new(app) is Ok(d) else { fail("catalog") }
  let query : Json = { "cmd": "rows", "limit": 1 }
  guard d.command(query)
    is {
      "rev": 1,
      "total": 1000000,
      "generation": 1,
      "items": [{ "id": "order-0", "value": { "text": "$10.00", .. }, .. }],
      ..
    } else {
    fail("initial order")
  }
  assert_true(
    d.command({ "cmd": "activate", "id": "reverse", "rev": 1 })
    is { "ok": true, "rev": 3, .. },
  )
  let cents = @gui_bench.cents(999999)
  let price = "$\{cents / 100}.\{cents / 10 % 10}\{cents % 10}"
  guard d.command(query)
    is {
      "generation": 2,
      "items": [
        { "id": "order-999999", "value": { "text": String(amount), .. }, .. },
      ],
      ..
    } else {
    fail("last order")
  }
  assert_eq(amount, price)
  assert_true(
    d.command({
      "cmd": "activate_row",
      "key": "orders",
      "rev": 3,
      "generation": 1,
      "id": "order-0",
      "index": 0,
    })
    is { "ok": false, .. },
  )
  assert_true(
    d.command({
      "cmd": "activate_row",
      "key": "orders",
      "rev": 3,
      "generation": 2,
      "id": "order-999999",
      "index": 0,
    })
    is { "ok": true, "rev": 5, .. },
  )
  assert_eq(app.model().selected, Some(999999))
  assert_true(
    d.command({ "cmd": "activate", "id": "size", "rev": 5 })
    is { "ok": true, .. },
  )
  assert_true(
    d.command(query)
    is { "total": 10000, "items": [{ "id": "order-9999", .. }], .. },
  )
  assert_eq(app.model().selected, None)
}
