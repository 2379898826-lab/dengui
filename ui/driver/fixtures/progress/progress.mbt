///|
#derive(FromJson, ToJson)
pub(all) enum Event {
  Advance
  Reset
}

///|
pub fn runtime() -> @core.Core[Int32?, Event] {
  @ui.app(
    init=() => @core.pure(Some(1)),
    update=(event, n) => {
      @core.pure(
        match event {
          Advance => Some((n.unwrap_or(0) + 1).min(4))
          Reset => None
        },
      )
    },
    view=(n, _) => {
      @ui.ui_page("jobs", Literal("Files"), [
        @ui.stack(
          [
            @ui.ui_section("transfers", [
              @ui.progress(
                "transfer",
                Literal("Photo upload"),
                completed?=n,
                total=4,
              ),
              @ui.progress(
                "queue",
                Literal("Library scan"),
                label=Literal("Preparing"),
              ),
              Button(
                @ui.ui_button(
                  "advance",
                  Literal("Upload next"),
                  @ui.ui_event(Advance),
                  role=Primary,
                  disabled=n == Some(4),
                ),
              ),
              Button(
                @ui.ui_button("reset", Literal("Reset"), @ui.ui_event(Reset)),
              ),
            ]),
          ],
          motion=@ui.motion(320, [Fade], curve=EaseInOut),
        ),
      ])
    },
  )
}
