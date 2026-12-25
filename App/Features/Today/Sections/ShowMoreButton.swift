import ADHOUSEDCore
import SwiftUI

/// Below a list that starts short: shows the rest of it, or goes back to the first few.
struct ShowMoreButton: View {
    let count: Int
    @Binding var isExpanded: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(isExpanded ? "Show fewer" : "Show all \(count)") {
            HapticsEngine.shared.playMechanicalTap()
            withAnimation(reduceMotion ? nil : .snappy) { isExpanded.toggle() }
        }
        .buttonStyle(.ad(.quiet, size: .small))
        .frame(maxWidth: .infinity)
    }
}
