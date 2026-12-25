import SwiftUI
import UIKit

/// Something to hand over through the system share sheet.
enum ShareItem: Identifiable {
    case invitation(URL)
    case copy(URL)

    var id: URL {
        switch self {
        case .invitation(let url), .copy(let url): url
        }
    }

    fileprivate var activityItems: [Any] {
        switch self {
        case .invitation(let link):
            ["Look after our home with me in ADHOUSED. Get the app first, then open this link on your iPhone.", link]
        case .copy(let file):
            [file]
        }
    }
}

/// The system share sheet. `ShareLink` needs its item before the tap, but an invitation is only made once someone
/// asks for one.
struct ShareSheet: UIViewControllerRepresentable {
    let item: ShareItem

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: item.activityItems, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
