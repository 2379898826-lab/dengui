# Semantic UI Layer (`dengui/ui`)

## Why SwiftUI ∩ Compose Semantic AST (Not a Layout Engine)

Cross-platform UI engines fail when they build a custom canvas, box-model solver, or widget clone: every OS release diverges, Dynamic Type / TalkBack / VoiceOver break subtly, and Liquid Glass or Material 3 motion has to be re-implemented by hand.

`dengui/ui` sits one level higher: MoonBit core emits a declarative semantic tree (`UiScreen` -> `UiSection` -> `UiItem` / `UiSheet`) containing **only concepts native to both SwiftUI Lists/Controls and Jetpack Compose Material 3**. Zero pixel coordinates, margins, or font sizes exist in the AST.

Hosts render `UiScreen` with real platform primitives (`NavigationStack` + `.insetGrouped` `List` + `.confirmationDialog` on Apple; `Scaffold` + `TopAppBar` + `LazyColumn` + `ModalBottomSheet` + `AlertDialog` on Android) through `DengSemanticScreenView` / `DengSemanticScreen`.

## Primitive Mapping

| `dengui/ui` | Apple (`DengSemanticUI.swift`) | Android (`DengSemanticUI.kt`) |
| --- | --- | --- |
| `UiScreen` + `UiTitleMode` | `NavigationStack` + `List(.insetGrouped)` + `.navigationBarTitleDisplayMode` | `Column` + `TopAppBar` + `LazyColumn` |
| `UiSection` | `Section(header:footer:)` | Grouped `Surface` with section header/footer |
| `UiItem::Hero` | Avatar slot + title/subtitle + action pair | Avatar slot + title/subtitle + `Button`/`OutlinedButton` |
| `UiItem::Row` / `ActionRow` | `LabeledContent` / `Button` row + `UiAccessory` | M3 list row + ripple click + chevron/badge/check |
| `UiItem::Picker` | `Picker` (`.segmented` / `.menu`) | `SingleChoiceSegmentedButtonRow` (collapses vertically >= 1.3x font scale) |
| `UiItem::Toggle` | `Toggle` | M3 `Switch` row |
| `UiItem::Banner` | Inline status/error row + Retry | `Surface` banner + `Icons.Rounded.WifiOff`/`Sync` |
| `UiItem::Button` + `UiConfirm` | `Button(role:)` + `.confirmationDialog` | M3 `Button`/`OutlinedButton` + `AlertDialog` |
| `UiSheet` | `.sheet` + `NavigationStack` | `ModalBottomSheet` |

## Escape-Hatch Rule

Do **not** cram custom visual canvases, complex timelines, or bespoke gestures into `dengui/ui`. Use native views alongside `view_slices` for bespoke surfaces (e.g., animated parallax onboarding, bubble chat streams, custom `FaceView` rendering via `avatarContent` slots), and use `dengui/ui` for form, account, settings, hub, and directory screens.
