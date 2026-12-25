import ADHOUSEDCore
import SwiftUI
import UIKit

/// The icon on the Home Screen.
struct AppIconPage: View {
    @State private var current = AppIconChoice.original
    @State private var hasFailed = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        SettingsForm {
            VStack(alignment: .leading, spacing: 8) {
                LazyVGrid(columns: [column], spacing: 22) {
                    ForEach(AppIconChoice.allCases) { choice in
                        AppIconTile(choice: choice, isChosen: choice == current) { change(to: choice) }
                    }
                }
                .padding(.vertical, 6)
                .adCard()
                SettingsNote("iOS shows a message of its own when the icon has changed.")
            }
        }
        .navigationTitle("App icon")
        .onAppear { current = .current }
        .alert("The icon didn't change", isPresented: $hasFailed) {
            Button("OK") {}
        } message: {
            Text("Wait a moment, then choose it again.")
        }
    }

    /// Three icons side by side, or one per row at accessibility text sizes, where their names need the room.
    private var column: GridItem {
        GridItem(.adaptive(minimum: dynamicTypeSize.isAccessibilitySize ? 240 : 88), spacing: 12, alignment: .top)
    }

    private func change(to choice: AppIconChoice) {
        guard choice != current else { return }
        HapticsEngine.shared.playMechanicalTap()
        withAnimation(.snappy) { current = choice }
        Task {
            do {
                try await UIApplication.shared.setAlternateIconName(choice.iconName)
            } catch {
                withAnimation(.snappy) { current = .current }
                hasFailed = true
            }
        }
    }
}

private struct AppIconTile: View {
    let choice: AppIconChoice
    let isChosen: Bool
    let choose: () -> Void
    @Environment(\.adhousedTheme) private var theme

    /// How round iOS makes the corners of an icon this size.
    private static let cornerRadius: CGFloat = 17

    var body: some View {
        Button(action: choose) {
            VStack(spacing: 10) {
                Image(choice.pictureName)
                    .resizable()
                    .frame(width: 76, height: 76)
                    .clipShape(.rect(cornerRadius: Self.cornerRadius, style: .continuous))
                    .chosenMark(isChosen, cornerRadius: Self.cornerRadius)
                Text(choice.title)
                    .themeFont(isChosen ? .captionStrong : .caption, in: theme)
                    .foregroundStyle(isChosen ? theme.primaryInk : theme.secondaryInk)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, 5)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.pressableRow)
        .accessibilityLabel(choice.title)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}
