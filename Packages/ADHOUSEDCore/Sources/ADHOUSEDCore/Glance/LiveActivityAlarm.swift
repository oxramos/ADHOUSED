#if canImport(AlarmKit) && os(iOS)
import AlarmKit
import SwiftUI

/// A chore's alarm on the Lock Screen. While it rings, the system puts its own buttons next to it or covers it.
@available(iOS 26.0, *)
public struct LiveActivityAlarmView: View {
    private let words: ActivityWords
    private let look: LiveActivityLook

    public init(_ alarm: ChoreAlarmMetadata?, mode: AlarmPresentationState.Mode) {
        words = ActivityWords(alarm, mode: mode)
        look = alarm?.look ?? .current
    }

    public var body: some View {
        LiveActivityHeightLimit {
            LiveActivityMessage(words: words) {
                LiveActivityMark(kind: .alarm, size: 44)
            } action: {
                EmptyView()
            }
            .padding(14)
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .liveActivityCard(look)
    }
}

/// A chore's alarm in the Dynamic Island.
@available(iOS 26.0, *)
public struct LiveActivityAlarmIsland: View {
    private let words: ActivityWords
    private let look: LiveActivityLook
    private let part: LiveActivityIslandPart

    public init(_ alarm: ChoreAlarmMetadata?, mode: AlarmPresentationState.Mode, part: LiveActivityIslandPart) {
        words = ActivityWords(alarm, mode: mode)
        look = alarm?.look ?? .current
        self.part = part
    }

    public var body: some View {
        Group {
            switch part {
            case .compactLeading, .minimal: LiveActivityMark(kind: .alarm, size: 24)
            case .leading: LiveActivityMark(kind: .alarm, size: 44)
            case .center: LiveActivityHeadline(words: words, alignment: .center)
            case .compactTrailing, .trailing, .bottom: EmptyView()
            }
        }
        .liveActivityIsland(look)
    }
}

@available(iOS 26.0, *)
private extension ActivityWords {
    init(_ alarm: ChoreAlarmMetadata?, mode: AlarmPresentationState.Mode) {
        let fact = switch mode {
        case .countdown(let countdown):
            "Rings at \(countdown.fireDate.formatted(date: .omitted, time: .shortened))"
        case .paused:
            "Paused"
        default:
            "It's time"
        }
        self.init(alarm?.taskTitle ?? "Chore alarm", facts: [fact, alarm?.roomTitle].compactMap { $0 })
    }
}
#endif
