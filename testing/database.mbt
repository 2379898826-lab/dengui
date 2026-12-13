///|
/// A database operation issued while a schema migration was active, or
/// already active when the migration started. Only request IDs, operation
/// kinds and the core revision are recorded.
#derive(Eq, ToJson)
pub struct DbConflict {
  core_rev : Int32
  migration_id : Int32
  operation_id : Int32
  kind : String
}

///|
fn database_work(kind : String) -> Bool {
  kind == "db.query" || kind == "db.exec" || kind == "db.batch"
}

///|
/// Inspect a step immediately after applying it to the same core. Attribute
/// each conflicting operation once per step, including a request with no
/// result handler issued in this step. Cross-step checks require tracked
/// effects, since a host never reports completion of untracked writes.
pub fn[Model, Event] db_conflicts(
  core : @core.Core[Model, Event],
  step : @core.StepResult,
) -> Array[DbConflict] {
  let mut migration = None
  let mut work = false
  for request in step.effects {
    if request.kind == "db.migrate" && migration is None {
      migration = Some(request.id)
    } else if database_work(request.kind) {
      work = true
    }
  }
  // Most UI steps do no database work. Avoid scanning the pending table
  // unless this step can introduce a new conflict.
  guard migration is Some(_) || work else { return [] }
  let pending = core.pending_effects()
  let started = migration is Some(_)
  if !started {
    for request in pending {
      if request.kind == "db.migrate" {
        migration = Some(request.id)
        break
      }
    }
  }
  guard migration is Some(migration_id) else { return [] }
  let conflicts : Array[DbConflict] = []
  if started {
    // Pending is the post-step set. It already includes new tracked
    // requests and excludes resolved, cancelled and timed-out requests.
    for request in pending {
      if database_work(request.kind) {
        conflicts.push({
          core_rev: step.rev,
          migration_id,
          operation_id: request.id,
          kind: request.kind,
        })
      }
    }
  }
  for request in step.effects {
    if (!started || !request.expects_result) && database_work(request.kind) {
      conflicts.push({
        core_rev: step.rev,
        migration_id,
        operation_id: request.id,
        kind: request.kind,
      })
    }
  }
  conflicts
}
