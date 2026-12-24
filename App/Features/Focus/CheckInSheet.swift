import ADHOUSEDCore
import SwiftData
import SwiftUI

/// Fits today's chores to the time and energy someone has. Everything else waits quietly until tomorrow.
struct CheckInSheet: View {
    let home: HouseholdSnapshot
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(AppSession.self) private var session
    @State private var energy: DailyCapacity.Energy
    /// `nil` is no limit.
    @State private var minutes: Int?

    private static let timeLimits: [Int?] = [nil, 10, 20, 30, 45, 60, 90]

    init(home: HouseholdSnapshot) {
        self.home = home
        _energy = State(initialValue: home.capacity?.energy ?? .medium)
        _minutes = State(initialValue: home.capacity?.minutesAvailable)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    Text("How much do you have in you today?")
                        .themeFont(.title, in: theme)
                        .foregroundStyle(theme.primaryInk)
                        .accessibilityAddTraits(.isHeader)
                    EnergyPicker(energy: $energy)
                    ChipQuestion(
                        question: "And how much time?",
                        answers: Self.timeLimits,
                        selection: minutes,
                        title: { $0.map(ChorePhrase.duration(minutes:)) ?? "No limit" },
                        spokenTitle: { $0.map(ChorePhrase.spokenDuration(minutes:)) ?? "No limit" },
                        onAnswer: { minutes = $0 }
                    )
                    DayOutlookCard(outlook: DayOutlook(for: capacity, in: home))
                    Text("This is only for today. It resets by itself tomorrow.")
                        .themeFont(.caption, in: theme)
                        .foregroundStyle(theme.secondaryInk)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
            }
            .scrollBounceBehavior(.basedOnSize)
            .safeAreaBar(edge: .bottom) { actions }
            .navigationTitle("Check in")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
                }
            }
        }
    }

    private var capacity: DailyCapacity {
        DailyCapacity(energy: energy, minutesAvailable: minutes)
    }

    private var actions: some View {
        VStack(spacing: 6) {
            Button("Plan my day") { finish(with: capacity) }
                .buttonStyle(.ad(.primary, size: .large, expands: true))
            if home.capacity != nil {
                Button("Clear today's plan") { finish(with: nil) }
                    .buttonStyle(.ad(.quiet, expands: true))
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
    }

    private func finish(with capacity: DailyCapacity?) {
        session.planDay(for: capacity, in: modelContext)
        dismiss()
    }
}

/// The answer to the check-in, updated with every choice.
private struct DayOutlookCard: View {
    let outlook: DayOutlook
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(outlook.summary)
                .themeFont(.cardTitle, in: theme)
                .foregroundStyle(theme.primaryInk)
                .contentTransition(.numericText())
            if let details = outlook.details {
                Text(details)
                    .themeFont(.body, in: theme)
                    .foregroundStyle(theme.secondaryInk)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .adCard(.focused)
        .animation(.snappy, value: outlook)
        .accessibilityElement(children: .combine)
        .onChange(of: outlook) {
            AccessibilityNotification.Announcement(outlook.summary, interrupts: false).post()
        }
    }
}
