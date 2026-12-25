import Foundation
#if os(iOS)
import UIKit
#endif

/// The taps and pulses that answer a touch. What makes them is kept and ready, because a tap that comes late feels broken.
/// Devices that can't make them, and people who turned them off, get nothing.
@MainActor
public final class HapticsEngine {
    public static let shared = HapticsEngine()

    private enum Feedback {
        case done, tap, timerStart, undo
    }

    #if os(iOS)
    private let click = UIImpactFeedbackGenerator(style: .rigid)
    private let thump = UIImpactFeedbackGenerator(style: .heavy)
    private let notice = UINotificationFeedbackGenerator()
    private let celebration = CelebrationHaptics()
    #endif

    private init() {
        #if os(iOS)
        // The system stops everything here while the app is in the background.
        _ = NotificationCenter.default.addObserver(
            forName: UIApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.prepare() }
        }
        prepare()
        #endif
    }

    /// Wakes the hardware, so that the next touch is answered without a delay.
    public func prepare() {
        #if os(iOS)
        guard ADHOUSEDPreferences.shared.hapticsEnabled else { return }
        click.prepare()
        thump.prepare()
        notice.prepare()
        celebration.prepare()
        #endif
    }

    /// A click, a short swell and a pop for a finished chore.
    public func playCompletionCelebration() { play(.done) }

    /// A light click for a choice.
    public func playMechanicalTap() { play(.tap) }

    /// A firm thump for a timer that starts.
    public func playSprintStart() { play(.timerStart) }

    /// A double pulse for something that's put back.
    public func playUndoRewind() { play(.undo) }

    private func play(_ feedback: Feedback) {
        #if os(iOS)
        guard ADHOUSEDPreferences.shared.hapticsEnabled else { return }
        switch feedback {
        case .done:
            if !celebration.play() { notice.notificationOccurred(.success) }
        case .tap:
            click.impactOccurred(intensity: 0.8)
        case .timerStart:
            thump.impactOccurred()
        case .undo:
            notice.notificationOccurred(.warning)
        }
        // The hardware rests after every use, and the next touch often follows within a second.
        prepare()
        #endif
    }
}
