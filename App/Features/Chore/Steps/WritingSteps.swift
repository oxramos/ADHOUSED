import ADHOUSEDCore
import SwiftUI

/// Gets small steps, and says so for as long as it takes. Show it to begin, and take it away to stop.
struct WritingSteps: View {
    let request: SmallStepsRequest
    let onSteps: ([String]) -> Void
    let onStop: () -> Void
    @State private var didFail = false
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if didFail {
                message("Nothing useful came out this time. You can try again, or write a first step yourself.")
                HStack(spacing: 4) {
                    Button("Try again") { didFail = false }
                    Button("Never mind", action: onStop)
                }
                .buttonStyle(.ad(.quiet, size: .small))
            } else {
                HStack(spacing: 12) {
                    ProgressView().tint(theme.accentPrimary)
                    message("Apple Intelligence is finding small steps. Nothing leaves this iPhone.")
                    Button("Stop", action: onStop)
                        .buttonStyle(.ad(.quiet, size: .small))
                }
            }
        }
        .task(id: didFail) {
            guard !didFail else { return }
            do {
                onSteps(try await StepWriter.steps(for: request))
            } catch {
                // Stopping it isn't a failure.
                if !Task.isCancelled { didFail = true }
            }
        }
        .onChange(of: didFail, initial: true) { _, didFail in
            guard !didFail else { return }
            AccessibilityNotification.Announcement("Finding small steps", interrupts: false).post()
        }
    }

    private func message(_ text: String) -> some View {
        Text(text)
            .themeFont(.caption, in: theme)
            .foregroundStyle(theme.secondaryInk)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
