///|
fn hydrated_chat(
  selected~ : Bool,
) -> @core.Core[
  @chat_realtime.ChatRealtimeModel,
  @chat_realtime.ChatRealtimeEvent,
] {
  let core = if selected {
    @chat_realtime.runtime()
  } else {
    @core.Core::new(@chat_realtime.spec())
  }
  let first = core.snapshot()
  ignore(core.resolve(first.effects[0].id, "null"))
  let peer = core.model().peer
  let rows : Array[@chat_realtime.ChatMessage] = Array::makei(5000, fn(i) {
    {
      id: i.to_string(),
      peer: if i % 100 == 0 {
        peer
      } else {
        "peer-" + (i % 100).to_string()
      },
      body: "Message #" + i.to_string() + " 你好 🌙",
      outgoing: i % 3 == 0,
      status: Sent,
    }
  })
  ignore(core.dispatch(DbHydrated(rows)))
  core
}

///|
test "chat host runtime produces the eager ViewModel and deltas" {
  let eager = hydrated_chat(selected=false)
  let fast = hydrated_chat(selected=true)
  assert_eq(eager.view_model(), fast.view_model())
  let events : Array[@chat_realtime.ChatRealtimeEvent] = [
    EditDraft("hello"),
    EditDraft("hello"),
    SelectPeer("peer-3"),
    EditDraft("再见"),
    SelectPeer("empty"),
    DbHydrated([]),
  ]
  for event in events {
    assert_eq(
      eager.dispatch(event).to_json_value(),
      fast.dispatch(event).to_json_value(),
    )
  }
}

///|
test "bench chat demo draft edit with full v2 ViewModel on wire" (b : @bench.T) {
  for selected in [false, true] {
    let core = hydrated_chat(selected~)
    let name = if selected { "chat_wire_selected" } else { "chat_wire_eager" }
    let mut n = 0
    b.bench(name~, fn() {
      n += 1
      b.keep(
        core.dispatch(EditDraft("typing-" + n.to_string())).to_json_string(),
      )
    })
  }
}
