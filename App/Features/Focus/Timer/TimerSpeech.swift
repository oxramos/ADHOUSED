import Foundation

/// What VoiceOver says about the time left, and when.
enum TimerSpeech {
    struct Moment: Equatable {
        let secondsLeft: TimeInterval
        let message: String
    }

    /// Halfway, the last minute and the end. A countdown of every second would drown out everything else.
    static func moments(plannedSeconds: TimeInterval) -> [Moment] {
        var moments: [Moment] = []
        let half = (plannedSeconds / 2).rounded()
        // On short timers halfway comes so close to the last minute that one of them is enough.
        if half > 90 {
            moments.append(Moment(secondsLeft: half, message: "Halfway. \(duration(seconds: half)) left."))
        }
        if plannedSeconds > 60 {
            moments.append(Moment(secondsLeft: 60, message: "1 minute left."))
        }
        moments.append(Moment(secondsLeft: 0, message: "Time's up."))
        return moments
    }

    /// "4 minutes, 5 seconds".
    static func duration(seconds: TimeInterval) -> String {
        Duration.seconds(max(0, Int(seconds.rounded(.up))))
            .formatted(.units(allowed: [.hours, .minutes, .seconds], width: .wide))
    }
}
