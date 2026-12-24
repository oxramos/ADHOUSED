import ADHOUSEDCore
import SwiftUI

/// Why iCloud can't be used, and what to do about it.
struct ObstacleNotice: View {
    let obstacle: SharingObstacle
    let isShared: Bool
    let onRetry: () -> Void

    var body: some View {
        let symbol = "exclamationmark.icloud.fill"
        let title = isShared ? "Your home can't sync" : "Sharing needs iCloud"
        // The other obstacles are looked at again when the person comes back from Settings.
        if obstacle == .temporarilyUnavailable {
            NoticeCard(systemImage: symbol, title: title, message: obstacle.message) {
                Button("Try again", action: onRetry).buttonStyle(.ad(.secondary, size: .small))
            }
        } else {
            NoticeCard(systemImage: symbol, title: title, message: obstacle.message)
        }
    }
}
