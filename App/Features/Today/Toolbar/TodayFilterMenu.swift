import ADHOUSEDCore
import SwiftUI

/// Makes Today shorter: one chore at a time, only the quick ones, one room. Or longer, with everyone's chores.
struct TodayFilterMenu: View {
    let home: HouseholdSnapshot
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(ADHOUSEDPreferences.self) private var preferences
    @Environment(AppSession.self) private var session

    static let quickOnesTitle = "Quick ones"
    static let everyoneTitle = "Everyone's chores"

    var body: some View {
        Menu {
            Section {
                Toggle(isOn: isOneAtATime) {
                    Text("One at a time")
                    Text("Only the next chore")
                }
                Toggle(isOn: filter.quickOnly) {
                    Text(Self.quickOnesTitle)
                    Text("Easy, or 5 minutes at most")
                }
                if home.isShared {
                    Toggle(isOn: filter.includesEveryone) {
                        Text(Self.everyoneTitle)
                        Text("Not only your own")
                    }
                }
            }
            Section("Room") {
                MenuChoice("All rooms", value: nil, selection: filter.room)
                ForEach(home.rooms) { summary in
                    MenuChoice(
                        summary.room.title,
                        explanation: summary.dueCount > 0 ? "\(summary.dueCount) due" : nil,
                        systemImage: summary.room.symbolName,
                        value: summary.room,
                        selection: filter.room
                    )
                }
            }
            if session.filter.isActive {
                Button("Take the filter off", systemImage: "xmark") { filter.wrappedValue = ChoreFilter() }
            }
        } label: {
            Label("Filter", systemImage: isOn ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease")
                .contentTransition(.symbolEffect(.replace))
        }
        .accessibilityValue(isOn ? activeNames : "Off")
    }

    private var filter: Binding<ChoreFilter> {
        Binding { session.filter } set: { newValue in
            HapticsEngine.shared.playMechanicalTap()
            withAnimation(reduceMotion ? nil : .snappy) { session.filter = newValue }
        }
    }

    private var isOneAtATime: Binding<Bool> {
        Binding { preferences.quietModeEnabled } set: { isOn in
            HapticsEngine.shared.playMechanicalTap()
            withAnimation(reduceMotion ? nil : .snappy) { preferences.quietModeEnabled = isOn }
        }
    }

    private var isOn: Bool { session.filter.isActive || preferences.quietModeEnabled }

    private var activeNames: String {
        [
            preferences.quietModeEnabled ? "One at a time" : nil,
            session.filter.room?.title,
            session.filter.quickOnly ? Self.quickOnesTitle : nil,
            session.filter.includesEveryone ? Self.everyoneTitle : nil
        ]
        .compactMap { $0 }
        .joined(separator: ", ")
    }
}
