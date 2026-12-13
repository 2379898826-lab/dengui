///|
fn integer(raw : Json, low : Int32, high : Int32) -> Int32? {
  guard raw is Number(n, ..) &&
    n >= low.to_double() &&
    n <= high.to_double() &&
    n.to_int().to_double() == n else {
    return None
  }
  Some(n.to_int())
}

///|
// Merge the two ID-sorted streams. Never expose payloads, subscription
// keys or result handlers to the UI inspector.
fn[Model, Event] Driver::requests(
  self : Driver[Model, Event],
  input : Json,
) -> Json {
  guard input is Object(fields) &&
    integer(fields.get("offset").unwrap_or(0), 0, 2147483647) is Some(offset) &&
    integer(fields.get("limit").unwrap_or(20), 1, 100) is Some(limit) else {
    return self.error("expected nonnegative offset and limit in 1..100")
  }
  let effects = self.core.pending_effects()
  let subs = self.core.active_subscriptions()
  let total = effects.length() + subs.length()
  let items : Array[Json] = []
  let mut e = 0
  let mut s = 0
  while e + s < total && items.length() < limit {
    let visible = e + s >= offset
    if s == subs.length() ||
      (e < effects.length() && effects[e].id < subs[s].id) {
      if visible {
        let x = effects[e]
        items.push({ "id": Json(x.id), "kind": Json(x.kind), "type": "effect" })
      }
      e += 1
    } else {
      if visible {
        let x = subs[s]
        items.push({
          "id": Json(x.id),
          "kind": Json(x.kind),
          "type": "subscription",
        })
      }
      s += 1
    }
  }
  let state = self.session.command({ "cmd": "state" })
  if state is Object(out) {
    out["items"] = Json::array(items)
    out["offset"] = Json(offset)
    out["total"] = Json(total)
  }
  state
}

///|
// Settled describes outstanding work, not historical safety. A conflict
// stays visible even after the requests finish.
fn[Model, Event] Driver::audit_fields(
  self : Driver[Model, Event],
  out : Map[String, Json],
) -> Unit {
  out["passed"] = Json(self.conflict_count == 0L)
  out["settled"] = Json(self.pending == 0)
  out["pending_effects"] = Json(self.pending)
  out["active_subscriptions"] = Json(self.subscriptions)
  out["conflict_count"] = Json(self.conflict_count.to_double())
  out["conflicts"] = Json(self.conflicts)
}
