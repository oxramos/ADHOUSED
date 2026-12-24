#if os(iOS)
import CoreHaptics

/// The pattern people feel when a chore is done: a click, a short swell and a pop.
@MainActor
final class CelebrationHaptics {
    private static let events = [
        CHHapticEvent(eventType: .hapticTransient, parameters: feel(0.92, sharpness: 0.85), relativeTime: 0),
        CHHapticEvent(
            eventType: .hapticContinuous,
            parameters: feel(0.55, sharpness: 0.35),
            relativeTime: 0.06,
            duration: 0.16
        ),
        CHHapticEvent(eventType: .hapticTransient, parameters: feel(1, sharpness: 0.65), relativeTime: 0.22)
    ]

    private let isSupported = CHHapticEngine.capabilitiesForHardware().supportsHaptics
    private var engine: CHHapticEngine?

    /// Starts the engine without making anyone wait for it.
    func prepare() {
        guard isSupported else { return }
        if engine == nil { engine = Self.makeEngine() }
        engine?.start(completionHandler: nil)
    }

    /// - Returns: False when the pattern couldn't be played, so that something simpler can stand in for it.
    func play() -> Bool {
        guard let engine else { return false }
        do {
            // The engine stops when it isn't used for a while. If it's still running, this returns right away.
            try engine.start()
            let pattern = try CHHapticPattern(events: Self.events, parameters: [])
            try engine.makePlayer(with: pattern).start(atTime: CHHapticTimeImmediate)
            return true
        } catch {
            return false
        }
    }

    private static func makeEngine() -> CHHapticEngine? {
        let engine = try? CHHapticEngine()
        // There's no sound in the pattern, and an engine without sound answers faster.
        engine?.playsHapticsOnly = true
        engine?.isAutoShutdownEnabled = true
        return engine
    }

    private static func feel(_ intensity: Float, sharpness: Float) -> [CHHapticEventParameter] {
        [
            CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
            CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness)
        ]
    }
}
#endif
