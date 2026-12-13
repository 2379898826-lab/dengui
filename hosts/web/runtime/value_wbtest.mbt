///|
extern "js" fn matches_wire(value : BrowserValue, wire : String) -> Bool =
  #|(value,wire) => {
  #|  function same(a,b) {
  #|    if (Object.is(a,b)) return true;
  #|    if (!a || !b || typeof a !== "object" || typeof b !== "object" ||
  #|        Object.getPrototypeOf(a) !== Object.getPrototypeOf(b)) return false;
  #|    const x = Object.keys(a), y = Object.keys(b);
  #|    return x.length === y.length && x.every((key,i) => key === y[i] && same(a[key],b[key]));
  #|  }
  #|  return same(value,JSON.parse(wire));
  #|}

///|
extern "js" fn edit_copy(value : BrowserValue) -> Unit =
  #|copy => { copy.items[0].title = "changed"; copy.items.push(0); }

///|
test "detached browser page preserves wire types, values and keys" {
  let page : Json = {
    "__proto__": { "id": "custom" },
    "constructor": "ok",
    "items": [
      { "title": "一 🌙\n\"\\", "enabled": true },
      null,
      false,
      -2147483648,
    ],
    "nested": [[0.5, -0.0, 2.0, Json::number(1.2, repr="1.200")]],
    "empty": [],
    "object": {},
  }
  let zero = Json::number(-0.0)
  assert_true(
    matches_wire(browser_copy(zero, 0), zero.stringify()),
    msg=zero.stringify(),
  )
  let wire = page.stringify()
  let first = browser_copy(page, 0)
  assert_true(matches_wire(first, wire))
  edit_copy(first)
  assert_false(matches_wire(first, wire))
  assert_eq(page.stringify(), wire)
  assert_true(matches_wire(browser_copy(page, 0), wire))
  let mut nested = page
  for _ in 0..<80 {
    nested = Json::array([nested])
  }
  assert_true(matches_wire(browser_copy(nested, 0), nested.stringify()))
}
