import SwiftUI
import UIKit

private struct KeepsScreenAwake: ViewModifier {
    let isActive: Bool

    func body(content: Content) -> some View {
        content
            .onChange(of: isActive, initial: true) { UIApplication.shared.isIdleTimerDisabled = isActive }
            .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }
}

extension View {
    /// Stops the screen from turning itself off while this view is showing and `isActive` is true.
    func keepsScreenAwake(_ isActive: Bool) -> some View {
        modifier(KeepsScreenAwake(isActive: isActive))
    }
}
