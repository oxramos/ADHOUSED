import SwiftUI

extension AccessibilityNotification.Announcement {
    /// Something for VoiceOver to say, right away or after whatever it's saying at the moment.
    init(_ message: String, interrupts: Bool) {
        var text = AttributedString(message)
        text.accessibilitySpeechAnnouncementPriority = interrupts ? .high : .low
        self.init(text)
    }
}
