///|
fn migration_app() -> @testing.TestApp[Int32, String] {
  @testing.TestApp::start(
    @core.AppSpec::new(
      init=() => @core.pure(0),
      view_model=(value, _) => Json(value),
      decode_event=_ => Err("typed only"),
      update=(event, count) => {
        let migrate : @core.Effect[String] = @core.effect_db_migrate(
          [@core.db_migration(1, [@core.db_stmt("private schema")])],
          on_result=Some(_ => None),
        ).with_key("schema")
        let query : @core.Effect[String] = @core.effect_db_query(
          "private query",
          _ => None,
        )
        match event {
          "migrate" => @core.with_effect(count, migrate)
          "deadline" =>
            @core.with_effect(
              count,
              migrate.with_timeout(100, () => Some("query")),
            )
          "cancel" =>
            @core.with_effect(count, @core.effect_cancel_key("schema"))
          "query" => @core.with_effect(count, query)
          "chained" =>
            @core.with_effect(count, migrate.then_effect(_ => Some(query)))
          "read_later" =>
            @core.with_effect(
              count,
              @core.effect_timer_after(50, _ => Some("query")),
            )
          "write" =>
            @core.with_effect(count, @core.effect_db_exec("private write"))
          "batch" =>
            @core.with_effect(
              count,
              @core.effect_db_batch([@core.db_stmt("private batch")]),
            )
          _ => @core.pure(count + 1)
        }
      },
    ),
  )
}

///|
test "an unresolved migration conflicts with a new request in either order" {
  for
    order in [
      ["query", "migrate"],
      ["migrate", "query"],
      ["migrate", "write"],
      ["migrate", "batch"],
    ] {
    let app = migration_app()
    for event in order {
      app.dispatch(event)
    }
    app.dispatch("other")
    assert_eq(app.violations().length(), 1)
    assert_false(app.violations()[0].contains("private"))
    assert_true(app.violations()[0].contains("concurrent db.migrate"))
  }
  let app = migration_app()
  app.dispatch_batch(["query", "migrate", "batch", "write"])
  assert_eq(app.violations().length(), 3)
  app.dispatch("other")
  assert_eq(app.violations().length(), 3)
}

///|
test "timer-driven queries are audited independently of the view revision" {
  let app = migration_app()
  app.dispatch("migrate")
  app.dispatch("read_later")
  app.advance_ms(49)
  app.assert_no_violations()
  app.advance_ms(1)
  assert_eq(app.violations().length(), 1)
  app.resolve_effect("db.migrate", { "ok": true })
  app.resolve_effect("db.query", { "ok": true })
  assert_true(app.core().is_settled())
  assert_true(did_fail(() => app.assert_settled()))
}

///|
test "a completed, cancelled or expired migration does not overlap later work" {
  for mode in ["completed", "cancelled", "deadline", "chained", "no migration"] {
    let app = migration_app()
    match mode {
      "completed" => {
        app.dispatch("migrate")
        app.resolve_effect("db.migrate", { "ok": true })
        app.dispatch("query")
      }
      "cancelled" => {
        app.dispatch("migrate")
        app.dispatch_batch(["cancel", "query"])
      }
      "deadline" => {
        app.dispatch("deadline")
        app.advance_ms(100)
      }
      "chained" => {
        app.dispatch("chained")
        app.resolve_effect("db.migrate", { "ok": true })
      }
      _ => app.dispatch("query")
    }
    app.resolve_effect("db.query", { "ok": true })
    app.assert_settled()
  }
}
