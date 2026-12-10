import Foundation
import XCTest
@testable import DenguiApple

final class DengSemanticUITests: XCTestCase {
  func testDecodesFullSemanticScreenWithConfirmAndSheet() throws {
    let raw = """
    {
      "id": "me_ui",
      "title": { "kind": "key", "key": "me.title", "args": {} },
      "title_mode": "large",
      "sections": [
        {
          "id": "account",
          "header": { "kind": "key", "key": "me.section_account", "args": {} },
          "footer": null,
          "items": [
            {
              "kind": "hero",
              "hero": {
                "id": "me_hero",
                "title": { "kind": "literal", "text": "Haolin" },
                "subtitle": { "kind": "literal", "text": "haolin@gmail.com" },
                "mono_detail": "#USER_HAOLIN",
                "avatar_seed": "1a2b3c4d5",
                "icon": "person",
                "primary_action": null,
                "secondary_action": null
              }
            },
            {
              "kind": "action_row",
              "id": "diag",
              "title": { "kind": "key", "key": "me.diagnostics_cta", "args": {} },
              "subtitle": null,
              "value": { "kind": "key", "key": "me.local_store_ready", "args": { "version": "3" } },
              "icon": "wrench",
              "avatar_seed": null,
              "tone": "default",
              "accessory": { "kind": "chevron" },
              "disabled": false,
              "action": {
                "event_json": null,
                "open_sheet": "diagnostics",
                "dismiss_sheet": false,
                "confirm": null
              }
            },
            {
              "kind": "button",
              "button": {
                "id": "sign_out",
                "label": { "kind": "key", "key": "me.sign_out", "args": {} },
                "icon": "sign_out",
                "role": "destructive",
                "disabled": false,
                "action": {
                  "event_json": { "type": "sign_out" },
                  "open_sheet": null,
                  "dismiss_sheet": false,
                  "confirm": {
                    "title": { "kind": "key", "key": "me.sign_out_confirm_title", "args": {} },
                    "body": { "kind": "key", "key": "me.sign_out_confirm_body", "args": {} },
                    "confirm_label": { "kind": "key", "key": "me.sign_out", "args": {} },
                    "cancel_label": { "kind": "key", "key": "app.cancel", "args": {} },
                    "destructive": true
                  }
                }
              }
            }
          ]
        }
      ],
      "sheets": [
        {
          "id": "diagnostics",
          "title": { "kind": "key", "key": "me.diagnostics_cta", "args": {} },
          "sections": [
            {
              "id": "diag_sec",
              "header": null,
              "footer": null,
              "items": [
                {
                  "kind": "row",
                  "id": "rt",
                  "title": { "kind": "key", "key": "me.label_realtime", "args": {} },
                  "subtitle": null,
                  "value": { "kind": "key", "key": "realtime.status_connected", "args": {} },
                  "icon": "shield",
                  "avatar_seed": null,
                  "tone": "positive"
                }
              ]
            }
          ]
        }
      ]
    }
    """
    let screen = try JSONDecoder().decode(DengUiScreen.self, from: Data(raw.utf8))
    XCTAssertEqual(screen.id, "me_ui")
    XCTAssertEqual(screen.titleMode, .large)
    XCTAssertEqual(screen.sheets.count, 1)

    let resolvedTitle = screen.title.resolve { key, args in
      if key == "me.local_store_ready" { return "v\(args["version"] ?? "")" }
      return "[\(key)]"
    }
    XCTAssertEqual(resolvedTitle, "[me.title]")
    XCTAssertEqual(DengUiIcon.signOut.sfSymbolName, "rectangle.portrait.and.arrow.right")

    if case .button(let signOutBtn) = screen.sections[0].items[2] {
      XCTAssertEqual(signOutBtn.role, .destructive)
      XCTAssertEqual(signOutBtn.action.confirm?.destructive, true)
      XCTAssertEqual(signOutBtn.action.encodedEventString(), "{\"type\":\"sign_out\"}")
    } else {
      XCTFail("Expected destructive sign_out button")
    }
  }
}
