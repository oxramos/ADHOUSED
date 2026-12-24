import ADHOUSEDCore
import SwiftUI

/// Shown when the household database can't be opened, instead of an empty home that looks like lost data.
struct StoreRecoveryScreen: View {
    let reason: String
    @Environment(SharedStore.self) private var store
    @Environment(\.adhousedTheme) private var theme
    @State private var isConfirmingFreshStart = false
    @State private var failure: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                EmptyStateView(
                    systemImage: "externaldrive.badge.exclamationmark",
                    title: "Your chores couldn't be opened",
                    message: "They're still on this iPhone. This can happen right after a restart or when storage is full. Trying again usually fixes it."
                ) {
                    Button("Try again", action: store.retry)
                        .buttonStyle(.ad(.primary, size: .large, expands: true))
                    Button("Start with an empty home") { isConfirmingFreshStart = true }
                        .buttonStyle(.ad(.quiet))
                }
                DisclosureGroup("Technical details") {
                    Text(failure ?? reason)
                        .themeFont(.caption, in: theme)
                        .foregroundStyle(theme.secondaryInk)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 8)
                }
                .themeFont(.body, in: theme)
                .adCard()
            }
            .padding(20)
            .padding(.top, 40)
        }
        .background { ThemedCanvas() }
        .confirmationDialog(
            "Start with an empty home?",
            isPresented: $isConfirmingFreshStart,
            titleVisibility: .visible
        ) {
            Button("Start empty", role: .destructive) {
                do {
                    try store.startFresh()
                } catch {
                    failure = error.localizedDescription
                }
            }
        } message: {
            Text("The file that can't be opened is set aside on this iPhone, not deleted. A shared household comes back from iCloud.")
        }
    }
}
