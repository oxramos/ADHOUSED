#if os(iOS)
import ActivityKit

// Version 1 had one activity for each chore and another kind for timers. They can outlive an update of the app, and
// only a type with the same name can end them.

struct ChoreNagActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {}
}

struct SprintTimerActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {}
}

enum RetiredActivities {
    static func end() async {
        await endAll(ChoreNagActivityAttributes.self)
        await endAll(SprintTimerActivityAttributes.self)
    }

    private static func endAll<Attributes: ActivityAttributes>(_: Attributes.Type) async {
        for activity in Activity<Attributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }
}
#endif
