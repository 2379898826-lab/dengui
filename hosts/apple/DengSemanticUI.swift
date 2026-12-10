import Foundation
import SwiftUI

enum DengUiText: Codable, Equatable, Sendable {
  case literal(String)
  case key(String, [String: String])

  private enum CodingKeys: String, CodingKey {
    case kind, text, key, args
  }

  init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    let kind = try c.decode(String.self, forKey: .kind)
    switch kind {
    case "literal":
      self = .literal(try c.decode(String.self, forKey: .text))
    case "key":
      let key = try c.decode(String.self, forKey: .key)
      let args = try c.decodeIfPresent([String: String].self, forKey: .args) ?? [:]
      self = .key(key, args)
    default:
      throw DecodingError.dataCorruptedError(forKey: .kind, in: c, debugDescription: "Unknown UiText.kind \(kind)")
    }
  }

  func encode(to encoder: Encoder) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    switch self {
    case .literal(let text):
      try c.encode("literal", forKey: .kind)
      try c.encode(text, forKey: .text)
    case .key(let key, let args):
      try c.encode("key", forKey: .kind)
      try c.encode(key, forKey: .key)
      try c.encode(args, forKey: .args)
    }
  }

  func resolve(_ resolver: (String, [String: String]) -> String) -> String {
    switch self {
    case .literal(let s): return s
    case .key(let k, let args): return resolver(k, args)
    }
  }
}

enum DengUiTone: String, Codable, Equatable, Sendable {
  case `default`
  case secondary
  case accent
  case destructive
  case positive
  case warning

  var color: Color {
    switch self {
    case .default: return .primary
    case .secondary: return .secondary
    case .accent: return .accentColor
    case .destructive: return .red
    case .positive: return .green
    case .warning: return .orange
    }
  }
}

enum DengUiIcon: String, Codable, Equatable, Sendable {
  case sparkles
  case person
  case globe
  case buildings
  case chat
  case wrench
  case signOut = "sign_out"
  case search
  case check
  case refresh
  case info
  case warning
  case shield
  case clock

  var sfSymbolName: String {
    switch self {
    case .sparkles: return "sparkles"
    case .person: return "person.crop.circle.fill"
    case .globe: return "globe.americas.fill"
    case .buildings: return "building.2.fill"
    case .chat: return "bubble.left.and.bubble.right.fill"
    case .wrench: return "wrench.and.screwdriver"
    case .signOut: return "rectangle.portrait.and.arrow.right"
    case .search: return "magnifyingglass"
    case .check: return "checkmark.circle.fill"
    case .refresh: return "arrow.triangle.2.circlepath"
    case .info: return "info.circle"
    case .warning: return "exclamationmark.triangle"
    case .shield: return "shield.fill"
    case .clock: return "clock"
    }
  }
}

enum DengUiTitleMode: String, Codable, Equatable, Sendable {
  case large
  case inline
}

enum DengUiAccessory: Codable, Equatable, Sendable {
  case empty
  case chevron
  case checkmark
  case badge(DengUiText)

  private enum CodingKeys: String, CodingKey {
    case kind, text
  }

  init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    let kind = try c.decode(String.self, forKey: .kind)
    switch kind {
    case "none": self = .empty
    case "chevron": self = .chevron
    case "checkmark": self = .checkmark
    case "badge": self = .badge(try c.decode(DengUiText.self, forKey: .text))
    default:
      throw DecodingError.dataCorruptedError(forKey: .kind, in: c, debugDescription: "Unknown UiAccessory.kind \(kind)")
    }
  }

  func encode(to encoder: Encoder) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    switch self {
    case .empty: try c.encode("none", forKey: .kind)
    case .chevron: try c.encode("chevron", forKey: .kind)
    case .checkmark: try c.encode("checkmark", forKey: .kind)
    case .badge(let t):
      try c.encode("badge", forKey: .kind)
      try c.encode(t, forKey: .text)
    }
  }
}

enum DengUiButtonRole: String, Codable, Equatable, Sendable {
  case primary
  case secondary
  case destructive
  case plain
}

enum DengUiPickerStyle: String, Codable, Equatable, Sendable {
  case segmented
  case menu
}

struct DengUiConfirm: Codable, Equatable, Sendable {
  let title: DengUiText
  let body: DengUiText?
  let confirmLabel: DengUiText
  let cancelLabel: DengUiText?
  let destructive: Bool

  private enum CodingKeys: String, CodingKey {
    case title, body, destructive
    case confirmLabel = "confirm_label"
    case cancelLabel = "cancel_label"
  }
}

struct DengUiAction: Codable, Equatable, Sendable {
  let eventJson: JSONValue?
  let openSheet: String?
  let dismissSheet: Bool
  let confirm: DengUiConfirm?

  private enum CodingKeys: String, CodingKey {
    case confirm
    case eventJson = "event_json"
    case openSheet = "open_sheet"
    case dismissSheet = "dismiss_sheet"
  }

  func encodedEventString() -> String? {
    guard let ev = eventJson, ev != .null else { return nil }
    guard let data = try? JSONEncoder().encode(ev) else { return nil }
    return String(data: data, encoding: .utf8)
  }
}

struct DengUiButton: Codable, Equatable, Sendable {
  let id: String
  let label: DengUiText
  let icon: DengUiIcon?
  let role: DengUiButtonRole
  let disabled: Bool
  let action: DengUiAction
}

struct DengUiBanner: Codable, Equatable, Sendable {
  let id: String
  let text: DengUiText
  let tone: DengUiTone
  let icon: DengUiIcon?
  let retryAction: DengUiAction?
  let retryLabel: DengUiText?

  private enum CodingKeys: String, CodingKey {
    case id, text, tone, icon
    case retryAction = "retry_action"
    case retryLabel = "retry_label"
  }
}

struct DengUiMetric: Codable, Equatable, Sendable {
  let label: DengUiText
  let value: DengUiText
}

struct DengUiOption: Codable, Equatable, Sendable, Hashable {
  let value: String
  let label: DengUiText
  let action: DengUiAction

  static func == (lhs: DengUiOption, rhs: DengUiOption) -> Bool {
    lhs.value == rhs.value && lhs.label == rhs.label && lhs.action == rhs.action
  }

  func hash(into hasher: inout Hasher) {
    hasher.combine(value)
  }
}

struct DengUiHeroItem: Codable, Equatable, Sendable {
  let id: String
  let title: DengUiText
  let subtitle: DengUiText?
  let monoDetail: String?
  let avatarSeed: String?
  let icon: DengUiIcon?
  let primaryAction: DengUiButton?
  let secondaryAction: DengUiButton?

  private enum CodingKeys: String, CodingKey {
    case id, title, subtitle, icon
    case monoDetail = "mono_detail"
    case avatarSeed = "avatar_seed"
    case primaryAction = "primary_action"
    case secondaryAction = "secondary_action"
  }
}

enum DengUiItem: Codable, Equatable, Sendable {
  case hero(DengUiHeroItem)
  case row(
    id: String,
    title: DengUiText,
    subtitle: DengUiText?,
    value: DengUiText?,
    icon: DengUiIcon?,
    avatarSeed: String?,
    tone: DengUiTone
  )
  case actionRow(
    id: String,
    title: DengUiText,
    subtitle: DengUiText?,
    value: DengUiText?,
    icon: DengUiIcon?,
    avatarSeed: String?,
    tone: DengUiTone,
    accessory: DengUiAccessory,
    disabled: Bool,
    action: DengUiAction
  )
  case toggle(id: String, title: DengUiText, subtitle: DengUiText?, checked: Bool, action: DengUiAction)
  case picker(id: String, title: DengUiText, style: DengUiPickerStyle, selected: String, options: [DengUiOption])
  case banner(DengUiBanner)
  case metricStrip(id: String, items: [DengUiMetric])
  case button(DengUiButton)
  case emptyState(id: String, title: DengUiText, body: DengUiText, icon: DengUiIcon?, action: DengUiButton?)
  case divider

  private enum CodingKeys: String, CodingKey {
    case kind, hero, id, title, subtitle, value, icon, tone, accessory, disabled, action, checked, style, selected, options, banner, items, button, body
    case avatarSeed = "avatar_seed"
  }

  var listIdentity: String {
    switch self {
    case .hero(let h): return "hero_\(h.id)"
    case .row(let id, _, _, _, _, _, _): return "row_\(id)"
    case .actionRow(let id, _, _, _, _, _, _, _, _, _): return "arow_\(id)"
    case .toggle(let id, _, _, _, _): return "toggle_\(id)"
    case .picker(let id, _, _, _, _): return "picker_\(id)"
    case .banner(let b): return "banner_\(b.id)"
    case .metricStrip(let id, _): return "metrics_\(id)"
    case .button(let b): return "btn_\(b.id)"
    case .emptyState(let id, _, _, _, _): return "empty_\(id)"
    case .divider: return "divider"
    }
  }

  init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    let kind = try c.decode(String.self, forKey: .kind)
    switch kind {
    case "hero":
      self = .hero(try c.decode(DengUiHeroItem.self, forKey: .hero))
    case "row":
      self = .row(
        id: try c.decode(String.self, forKey: .id),
        title: try c.decode(DengUiText.self, forKey: .title),
        subtitle: try c.decodeIfPresent(DengUiText.self, forKey: .subtitle),
        value: try c.decodeIfPresent(DengUiText.self, forKey: .value),
        icon: try c.decodeIfPresent(DengUiIcon.self, forKey: .icon),
        avatarSeed: try c.decodeIfPresent(String.self, forKey: .avatarSeed),
        tone: try c.decodeIfPresent(DengUiTone.self, forKey: .tone) ?? .default
      )
    case "action_row":
      self = .actionRow(
        id: try c.decode(String.self, forKey: .id),
        title: try c.decode(DengUiText.self, forKey: .title),
        subtitle: try c.decodeIfPresent(DengUiText.self, forKey: .subtitle),
        value: try c.decodeIfPresent(DengUiText.self, forKey: .value),
        icon: try c.decodeIfPresent(DengUiIcon.self, forKey: .icon),
        avatarSeed: try c.decodeIfPresent(String.self, forKey: .avatarSeed),
        tone: try c.decodeIfPresent(DengUiTone.self, forKey: .tone) ?? .default,
        accessory: try c.decodeIfPresent(DengUiAccessory.self, forKey: .accessory) ?? .empty,
        disabled: try c.decodeIfPresent(Bool.self, forKey: .disabled) ?? false,
        action: try c.decode(DengUiAction.self, forKey: .action)
      )
    case "toggle":
      self = .toggle(
        id: try c.decode(String.self, forKey: .id),
        title: try c.decode(DengUiText.self, forKey: .title),
        subtitle: try c.decodeIfPresent(DengUiText.self, forKey: .subtitle),
        checked: try c.decode(Bool.self, forKey: .checked),
        action: try c.decode(DengUiAction.self, forKey: .action)
      )
    case "picker":
      self = .picker(
        id: try c.decode(String.self, forKey: .id),
        title: try c.decode(DengUiText.self, forKey: .title),
        style: try c.decode(DengUiPickerStyle.self, forKey: .style),
        selected: try c.decode(String.self, forKey: .selected),
        options: try c.decode([DengUiOption].self, forKey: .options)
      )
    case "banner":
      self = .banner(try c.decode(DengUiBanner.self, forKey: .banner))
    case "metric_strip":
      self = .metricStrip(
        id: try c.decode(String.self, forKey: .id),
        items: try c.decode([DengUiMetric].self, forKey: .items)
      )
    case "button":
      self = .button(try c.decode(DengUiButton.self, forKey: .button))
    case "empty_state":
      self = .emptyState(
        id: try c.decode(String.self, forKey: .id),
        title: try c.decode(DengUiText.self, forKey: .title),
        body: try c.decode(DengUiText.self, forKey: .body),
        icon: try c.decodeIfPresent(DengUiIcon.self, forKey: .icon),
        action: try c.decodeIfPresent(DengUiButton.self, forKey: .action)
      )
    case "divider":
      self = .divider
    default:
      throw DecodingError.dataCorruptedError(forKey: .kind, in: c, debugDescription: "Unknown UiItem.kind \(kind)")
    }
  }

  func encode(to encoder: Encoder) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    switch self {
    case .hero(let h):
      try c.encode("hero", forKey: .kind)
      try c.encode(h, forKey: .hero)
    case .row(let id, let title, let subtitle, let value, let icon, let avatarSeed, let tone):
      try c.encode("row", forKey: .kind)
      try c.encode(id, forKey: .id)
      try c.encode(title, forKey: .title)
      try c.encodeIfPresent(subtitle, forKey: .subtitle)
      try c.encodeIfPresent(value, forKey: .value)
      try c.encodeIfPresent(icon, forKey: .icon)
      try c.encodeIfPresent(avatarSeed, forKey: .avatarSeed)
      try c.encode(tone, forKey: .tone)
    case .actionRow(let id, let title, let subtitle, let value, let icon, let avatarSeed, let tone, let accessory, let disabled, let action):
      try c.encode("action_row", forKey: .kind)
      try c.encode(id, forKey: .id)
      try c.encode(title, forKey: .title)
      try c.encodeIfPresent(subtitle, forKey: .subtitle)
      try c.encodeIfPresent(value, forKey: .value)
      try c.encodeIfPresent(icon, forKey: .icon)
      try c.encodeIfPresent(avatarSeed, forKey: .avatarSeed)
      try c.encode(tone, forKey: .tone)
      try c.encode(accessory, forKey: .accessory)
      try c.encode(disabled, forKey: .disabled)
      try c.encode(action, forKey: .action)
    case .toggle(let id, let title, let subtitle, let checked, let action):
      try c.encode("toggle", forKey: .kind)
      try c.encode(id, forKey: .id)
      try c.encode(title, forKey: .title)
      try c.encodeIfPresent(subtitle, forKey: .subtitle)
      try c.encode(checked, forKey: .checked)
      try c.encode(action, forKey: .action)
    case .picker(let id, let title, let style, let selected, let options):
      try c.encode("picker", forKey: .kind)
      try c.encode(id, forKey: .id)
      try c.encode(title, forKey: .title)
      try c.encode(style, forKey: .style)
      try c.encode(selected, forKey: .selected)
      try c.encode(options, forKey: .options)
    case .banner(let b):
      try c.encode("banner", forKey: .kind)
      try c.encode(b, forKey: .banner)
    case .metricStrip(let id, let items):
      try c.encode("metric_strip", forKey: .kind)
      try c.encode(id, forKey: .id)
      try c.encode(items, forKey: .items)
    case .button(let b):
      try c.encode("button", forKey: .kind)
      try c.encode(b, forKey: .button)
    case .emptyState(let id, let title, let body, let icon, let action):
      try c.encode("empty_state", forKey: .kind)
      try c.encode(id, forKey: .id)
      try c.encode(title, forKey: .title)
      try c.encode(body, forKey: .body)
      try c.encodeIfPresent(icon, forKey: .icon)
      try c.encodeIfPresent(action, forKey: .action)
    case .divider:
      try c.encode("divider", forKey: .kind)
    }
  }
}

struct DengUiSection: Codable, Equatable, Sendable, Identifiable {
  let id: String
  let header: DengUiText?
  let footer: DengUiText?
  let items: [DengUiItem]
}

struct DengUiSheet: Codable, Equatable, Sendable, Identifiable {
  let id: String
  let title: DengUiText
  let sections: [DengUiSection]
}

struct DengUiScreen: Codable, Equatable, Sendable, Identifiable {
  let id: String
  let title: DengUiText
  let titleMode: DengUiTitleMode
  let sections: [DengUiSection]
  let sheets: [DengUiSheet]

  private enum CodingKeys: String, CodingKey {
    case id, title, sections, sheets
    case titleMode = "title_mode"
  }

  static let empty = DengUiScreen(
    id: "",
    title: .literal(""),
    titleMode: .large,
    sections: [],
    sheets: []
  )
}

// MARK: - SwiftUI Renderers

struct DengSemanticScreenView: View {
  let screen: DengUiScreen
  let resolveText: (String, [String: String]) -> String
  let dispatchJSON: (String) -> Void
  var bottomContentInset: CGFloat = 0
  var avatarView: ((String, DengUiIcon?) -> AnyView)? = nil

  var body: some View {
    NavigationStack {
      DengSemanticListView(
        screen: screen,
        resolveText: resolveText,
        dispatchJSON: dispatchJSON,
        bottomContentInset: bottomContentInset,
        avatarView: avatarView
      )
    }
  }
}

struct DengSemanticListView: View {
  let screen: DengUiScreen
  let resolveText: (String, [String: String]) -> String
  let dispatchJSON: (String) -> Void
  var bottomContentInset: CGFloat = 0
  var avatarView: ((String, DengUiIcon?) -> AnyView)? = nil
  var onDismissSheet: (() -> Void)? = nil

  @State private var activeSheetId: String?

  private var presentedSheet: DengUiSheet? {
    guard let sid = activeSheetId else { return nil }
    return screen.sheets.first(where: { $0.id == sid })
  }

  var body: some View {
    listBody
      .navigationTitle(screen.title.resolve(resolveText))
      #if os(iOS)
      .navigationBarTitleDisplayMode(screen.titleMode == .large ? .large : .inline)
      .listStyle(.insetGrouped)
      #endif
      .contentMargins(.bottom, bottomContentInset, for: .scrollContent)
      .sheet(item: Binding(
        get: { presentedSheet },
        set: { next in activeSheetId = next?.id }
      )) { sheet in
        NavigationStack {
          DengSemanticListView(
            screen: DengUiScreen(
              id: sheet.id,
              title: sheet.title,
              titleMode: .inline,
              sections: sheet.sections,
              sheets: []
            ),
            resolveText: resolveText,
            dispatchJSON: dispatchJSON,
            avatarView: avatarView,
            onDismissSheet: { activeSheetId = nil }
          )
          .toolbar {
            ToolbarItem(placement: .confirmationAction) {
              Button(resolveText("app.done", [:])) {
                activeSheetId = nil
              }
            }
          }
        }
      }
  }

  private var listBody: some View {
    List {
      ForEach(screen.sections) { section in
        Section {
          ForEach(Array(section.items.enumerated()), id: \.offset) { _, item in
            DengSemanticItemRow(
              item: item,
              resolveText: resolveText,
              avatarView: avatarView,
              onTrigger: handleAction
            )
          }
        } header: {
          if let hdr = section.header {
            Text(hdr.resolve(resolveText))
          }
        } footer: {
          if let ftr = section.footer {
            Text(ftr.resolve(resolveText))
          }
        }
      }
    }
  }

  private func handleAction(_ action: DengUiAction) {
    if let jsonStr = action.encodedEventString() {
      dispatchJSON(jsonStr)
    }
    if action.dismissSheet {
      onDismissSheet?()
    }
    if let sid = action.openSheet {
      activeSheetId = sid
    }
  }
}

private struct DengSemanticActionControl<Label: View>: View {
  let action: DengUiAction
  let role: ButtonRole?
  let disabled: Bool
  let resolveText: (String, [String: String]) -> String
  let onTrigger: (DengUiAction) -> Void
  @ViewBuilder let label: () -> Label

  @State private var confirms = false

  var body: some View {
    Button(role: role) {
      if action.confirm != nil {
        confirms = true
      } else {
        onTrigger(action)
      }
    } label: {
      label()
    }
    .disabled(disabled)
    .confirmationDialog(
      action.confirm?.title.resolve(resolveText) ?? "",
      isPresented: $confirms,
      titleVisibility: .visible
    ) {
      if let cfg = action.confirm {
        Button(
          cfg.confirmLabel.resolve(resolveText),
          role: cfg.destructive ? .destructive : nil
        ) {
          onTrigger(action)
        }
        Button(
          cfg.cancelLabel?.resolve(resolveText) ?? resolveText("app.cancel", [:]),
          role: .cancel
        ) {}
      }
    } message: {
      if let body = action.confirm?.body {
        Text(body.resolve(resolveText))
      }
    }
  }
}

private struct DengSemanticButtonView: View {
  let button: DengUiButton
  let fullWidth: Bool
  let resolveText: (String, [String: String]) -> String
  let onTrigger: (DengUiAction) -> Void

  var body: some View {
    let role: ButtonRole? = button.role == .destructive ? .destructive : nil
    let control = DengSemanticActionControl(
      action: button.action,
      role: role,
      disabled: button.disabled,
      resolveText: resolveText,
      onTrigger: onTrigger
    ) {
      HStack(spacing: 6) {
        if let icon = button.icon {
          Image(systemName: icon.sfSymbolName)
        }
        Text(button.label.resolve(resolveText))
          .lineLimit(1)
      }
      .frame(maxWidth: fullWidth ? .infinity : nil)
    }

    switch button.role {
    case .primary:
      control
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
    case .secondary:
      control
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
    case .destructive, .plain:
      control
    }
  }
}

private struct DengSemanticItemRow: View {
  let item: DengUiItem
  let resolveText: (String, [String: String]) -> String
  let avatarView: ((String, DengUiIcon?) -> AnyView)?
  let onTrigger: (DengUiAction) -> Void

  @Environment(\.dynamicTypeSize) private var typeSize

  var body: some View {
    switch item {
    case .hero(let hero):
      VStack(alignment: .leading, spacing: 12) {
        HStack(alignment: typeSize.isAccessibilitySize ? .top : .center, spacing: 12) {
          avatarOrIcon(seed: hero.avatarSeed, icon: hero.icon, size: 52)
          VStack(alignment: .leading, spacing: 3) {
            Text(hero.title.resolve(resolveText))
              .font(.headline)
            if let sub = hero.subtitle {
              Text(sub.resolve(resolveText))
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }
            if let mono = hero.monoDetail, !mono.isEmpty {
              Text(mono)
                .font(.caption.monospaced())
                .foregroundStyle(.tertiary)
                .textSelection(.enabled)
            }
          }
        }
        if hero.primaryAction != nil || hero.secondaryAction != nil {
          ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
              heroButtons(hero)
            }
            VStack(spacing: 8) {
              heroButtons(hero)
            }
          }
        }
      }
      .padding(.vertical, 4)

    case .row(_, let title, let subtitle, let value, let icon, let avatarSeed, let tone):
      HStack(spacing: 12) {
        if avatarSeed != nil || icon != nil {
          avatarOrIcon(seed: avatarSeed, icon: icon, size: 36, tone: tone)
        }
        VStack(alignment: .leading, spacing: 2) {
          Text(title.resolve(resolveText))
            .foregroundStyle(tone.color)
          if let sub = subtitle {
            Text(sub.resolve(resolveText))
              .font(.subheadline)
              .foregroundStyle(.secondary)
          }
        }
        Spacer(minLength: 8)
        if let val = value {
          Text(val.resolve(resolveText))
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.trailing)
        }
      }

    case .actionRow(_, let title, let subtitle, let value, let icon, let avatarSeed, let tone, let accessory, let disabled, let action):
      DengSemanticActionControl(
        action: action,
        role: tone == .destructive ? .destructive : nil,
        disabled: disabled,
        resolveText: resolveText,
        onTrigger: onTrigger
      ) {
        HStack(spacing: 12) {
          if avatarSeed != nil || icon != nil {
            avatarOrIcon(seed: avatarSeed, icon: icon, size: 36, tone: tone)
          }
          VStack(alignment: .leading, spacing: 2) {
            Text(title.resolve(resolveText))
              .foregroundStyle(tone.color)
            if let sub = subtitle {
              Text(sub.resolve(resolveText))
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }
          }
          Spacer(minLength: 8)
          if let val = value {
            Text(val.resolve(resolveText))
              .font(.subheadline)
              .foregroundStyle(.secondary)
          }
          accessoryView(accessory)
        }
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)

    case .toggle(_, let title, let subtitle, let checked, let action):
      Toggle(isOn: Binding(
        get: { checked },
        set: { _ in onTrigger(action) }
      )) {
        VStack(alignment: .leading, spacing: 2) {
          Text(title.resolve(resolveText))
          if let sub = subtitle {
            Text(sub.resolve(resolveText))
              .font(.caption)
              .foregroundStyle(.secondary)
          }
        }
      }

    case .picker(_, let title, let style, let selected, let options):
      let selectionBinding = Binding<String>(
        get: { selected },
        set: { nextVal in
          if let opt = options.first(where: { $0.value == nextVal }), nextVal != selected {
            onTrigger(opt.action)
          }
        }
      )
      Group {
        let picker = Picker(title.resolve(resolveText), selection: selectionBinding) {
          ForEach(options, id: \.value) { opt in
            Text(opt.label.resolve(resolveText)).tag(opt.value)
          }
        }
        if style == .segmented {
          picker
            .pickerStyle(.segmented)
            .labelsHidden()
        } else {
          picker.pickerStyle(.menu)
        }
      }

    case .banner(let banner):
      HStack(spacing: 8) {
        Label {
          Text(banner.text.resolve(resolveText))
        } icon: {
          if let icon = banner.icon {
            Image(systemName: icon.sfSymbolName)
          }
        }
        .font(.footnote)
        .foregroundStyle(banner.tone.color)
        Spacer(minLength: 8)
        if let retry = banner.retryAction {
          Button(banner.retryLabel?.resolve(resolveText) ?? resolveText("app.retry", [:])) {
            onTrigger(retry)
          }
          .font(.footnote.weight(.semibold))
        }
      }

    case .metricStrip(_, let metrics):
      HStack {
        ForEach(Array(metrics.enumerated()), id: \.offset) { _, m in
          VStack(alignment: .leading, spacing: 2) {
            Text(m.label.resolve(resolveText))
              .font(.caption)
              .foregroundStyle(.secondary)
            Text(m.value.resolve(resolveText))
              .font(.headline.monospacedDigit())
          }
          Spacer()
        }
      }

    case .button(let btn):
      DengSemanticButtonView(
        button: btn,
        fullWidth: false,
        resolveText: resolveText,
        onTrigger: onTrigger
      )

    case .emptyState(_, let title, let bodyText, let icon, let action):
      ContentUnavailableView {
        Label(title.resolve(resolveText), systemImage: icon?.sfSymbolName ?? "sparkles")
      } description: {
        Text(bodyText.resolve(resolveText))
      } actions: {
        if let btn = action {
          DengSemanticButtonView(
            button: btn,
            fullWidth: false,
            resolveText: resolveText,
            onTrigger: onTrigger
          )
        }
      }

    case .divider:
      Divider()
    }
  }

  @ViewBuilder
  private func heroButtons(_ hero: DengUiHeroItem) -> some View {
    if let primary = hero.primaryAction {
      DengSemanticButtonView(
        button: primary,
        fullWidth: true,
        resolveText: resolveText,
        onTrigger: onTrigger
      )
    }
    if let secondary = hero.secondaryAction {
      DengSemanticButtonView(
        button: secondary,
        fullWidth: true,
        resolveText: resolveText,
        onTrigger: onTrigger
      )
    }
  }

  @ViewBuilder
  private func avatarOrIcon(
    seed: String?,
    icon: DengUiIcon?,
    size: CGFloat,
    tone: DengUiTone = .accent
  ) -> some View {
    if let seed, !seed.isEmpty, let custom = avatarView {
      custom(seed, icon)
    } else if let icon {
      Image(systemName: icon.sfSymbolName)
        .font(size >= 48 ? .title2 : .body)
        .foregroundStyle(tone == .default ? Color.accentColor : tone.color)
        .frame(width: size, height: size)
        .background(Color.secondary.opacity(0.12), in: Circle())
    }
  }

  @ViewBuilder
  private func accessoryView(_ accessory: DengUiAccessory) -> some View {
    switch accessory {
    case .empty:
      EmptyView()
    case .chevron:
      Image(systemName: "chevron.forward")
        .font(.footnote.weight(.semibold))
        .foregroundStyle(.secondary)
    case .checkmark:
      Image(systemName: "checkmark.circle.fill")
        .foregroundStyle(Color.accentColor)
    case .badge(let t):
      Text(t.resolve(resolveText))
        .font(.footnote.weight(.semibold))
        .foregroundStyle(.secondary)
    }
  }
}
