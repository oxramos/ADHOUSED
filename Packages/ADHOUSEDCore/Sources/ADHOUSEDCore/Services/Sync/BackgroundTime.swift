import Foundation

/// Keeps iOS from suspending the app while something important is on its way, for example after a tap in a widget.
/// iOS decides how long that can be, usually about half a minute.
struct BackgroundTime {
    private let isOver = DispatchSemaphore(value: 0)

    init(for reason: String) {
        #if os(iOS)
        ProcessInfo.processInfo.performExpiringActivity(withReason: reason) { [isOver] hasExpired in
            // The app stays awake for as long as this block runs. When time is up, it's called again to end the wait.
            if hasExpired { isOver.signal() } else { isOver.wait() }
        }
        #endif
    }

    func end() {
        isOver.signal()
    }
}
