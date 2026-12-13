///|
test "shared progress fixture" (t : @test.Test) {
  let app = @progress.runtime()
  let value = app.snapshot().slices["main"]
  t.writeln(value.stringify(indent=2))
  t.snapshot(filename="progress.json")
}
