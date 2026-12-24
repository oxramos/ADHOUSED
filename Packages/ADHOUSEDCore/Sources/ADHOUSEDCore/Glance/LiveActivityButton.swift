#if os(iOS)
import AppIntents
import SwiftUI

enum LiveActivityButtonFace {
    case words(String)
    case symbol(String)
    case wordsAndSymbol(String, String)
}

/// A button in a Live Activity. It works without opening the app, and tells VoiceOver which chore it is about.
struct LiveActivityButton<Action: AppIntent>: View {
    @Environment(\.liveActivitySetting) private var setting
    private let face: LiveActivityButtonFace
    private let spokenLabel: String
    private let kind: ActionButtonStyle.Kind
    private let expands: Bool
    private let action: Action

    init(
        _ face: LiveActivityButtonFace,
        spokenLabel: String,
        kind: ActionButtonStyle.Kind,
        expands: Bool = false,
        action: Action
    ) {
        self.face = face
        self.spokenLabel = spokenLabel
        self.kind = kind
        self.expands = expands
        self.action = action
    }

    var body: some View {
        Button(intent: action) {
            switch face {
            case .words(let words): Text(words)
            case .symbol(let symbol): Image(systemName: symbol).frame(minWidth: 24)
            case .wordsAndSymbol(let words, let symbol): Label(words, systemImage: symbol)
            }
        }
        .buttonStyle(.ad(setting.isFlat && kind == .primary ? .secondary : kind, size: .small, expands: expands))
        .lineLimit(1)
        .accessibilityLabel(spokenLabel)
    }
}
#endif
