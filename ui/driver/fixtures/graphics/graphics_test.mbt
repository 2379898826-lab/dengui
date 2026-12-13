///|
test "shared vector drawing and chart samples" (t : @test.Test) {
  let app = @graphics.runtime()
  let value = app.snapshot().slices["main"]
  t.writeln(value.stringify())
  t.snapshot(filename="graphics.json")
}
