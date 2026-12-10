package ai.dengui.android

import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class DengSemanticUITest {
  @Test
  fun parsesScreenWithConfirmAndEmbeddedSheet() {
    val raw = """
      {
        "id": "explore_ui",
        "title": { "kind": "key", "key": "explore.title", "args": {} },
        "title_mode": "large",
        "sections": [
          {
            "id": "roam",
            "header": { "kind": "key", "key": "explore.section_roam", "args": {} },
            "footer": null,
            "items": [
              {
                "kind": "hero",
                "hero": {
                  "id": "roam_hero",
                  "title": { "kind": "literal", "text": "#MORI9F2A11C" },
                  "subtitle": { "kind": "literal", "text": "(2, -1)" },
                  "mono_detail": null,
                  "avatar_seed": "14c9e20a7",
                  "icon": "buildings",
                  "primary_action": {
                    "id": "next",
                    "label": { "kind": "key", "key": "explore.cta_next", "args": {} },
                    "icon": null,
                    "role": "primary",
                    "disabled": false,
                    "action": { "event_json": { "type": "explore_roam_next" }, "open_sheet": null, "dismiss_sheet": false, "confirm": null }
                  },
                  "secondary_action": {
                    "id": "windows",
                    "label": { "kind": "key", "key": "explore.blocks_title", "args": {} },
                    "icon": null,
                    "role": "secondary",
                    "disabled": false,
                    "action": { "event_json": null, "open_sheet": "lit_windows", "dismiss_sheet": false, "confirm": null }
                  }
                }
              }
            ]
          },
          {
            "id": "danger",
            "header": null,
            "footer": null,
            "items": [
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
                      "body": null,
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
            "id": "lit_windows",
            "title": { "kind": "key", "key": "explore.blocks_sheet_title", "args": {} },
            "sections": [
              {
                "id": "homes",
                "header": null,
                "footer": null,
                "items": [
                  {
                    "kind": "action_row",
                    "id": "h0",
                    "title": { "kind": "literal", "text": "#MORI9F2A11C" },
                    "subtitle": { "kind": "literal", "text": "(2, -1)" },
                    "value": null,
                    "icon": "buildings",
                    "avatar_seed": "14c9e20a7",
                    "tone": "default",
                    "accessory": { "kind": "checkmark" },
                    "disabled": false,
                    "action": { "event_json": { "type": "select_roaming_home", "handle": "#MORI9F2A11C" }, "open_sheet": null, "dismiss_sheet": true, "confirm": null }
                  }
                ]
              }
            ]
          }
        ]
      }
    """
    val screen = DengUiScreen.fromJson(JSONObject(raw))
    assertEquals("explore_ui", screen.id)
    assertEquals(DengUiTitleMode.Large, screen.titleMode)
    assertEquals(1, screen.sheets.size)
    assertEquals("[explore.title]", screen.title.resolve { k, _ -> "[$k]" })

    val btn = (screen.sections[1].items[0] as DengUiItem.Button).button
    assertEquals(DengUiButtonRole.Destructive, btn.role)
    assertTrue(btn.action.confirm?.destructive == true)

    val row = screen.sheets[0].sections[0].items[0] as DengUiItem.ActionRow
    assertTrue(row.action.dismissSheet)
    assertEquals("select_roaming_home", row.action.eventJson?.optString("type"))
  }
}
