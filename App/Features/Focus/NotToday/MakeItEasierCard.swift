import ADHOUSEDCore
import SwiftData
import SwiftUI

/// For a chore that was moved again and again. Then the chore asks for too much, not the person for too little.
struct MakeItEasierCard: View {
    let chore: ChoreTask
    let home: HouseholdSnapshot
    @Binding var isOpen: Bool
    /// Called after a change, which settles the matter for today.
    let onFinish: () -> Void
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.modelContext) private var modelContext
    @Environment(AppSession.self) private var session

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.snappy) { isOpen.toggle() }
            } label: {
                heading
            }
            .buttonStyle(.pressableRow)
            .accessibilityValue(isOpen ? "Expanded" : "Collapsed")
            if isOpen {
                options.transition(.opacity)
            }
        }
        .adCard(.tinted(theme.accentPrimary), padding: 0)
    }

    private var heading: some View {
        HStack(spacing: 14) {
            Image(systemName: "leaf.fill")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(theme.accentInk)
                .frame(width: 26)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("This one keeps moving.")
                    .themeFont(.cardTitle, in: theme)
                    .foregroundStyle(theme.primaryInk)
                Text("Make it easier?")
                    .themeFont(.body, in: theme)
                    .foregroundStyle(theme.secondaryInk)
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Image(systemName: "chevron.down")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(theme.secondaryInk)
                .rotationEffect(.degrees(isOpen ? 180 : 0))
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }

    // MARK: Options

    private var options: some View {
        VStack(spacing: 0) {
            if chore.estimatedMinutes > 2 {
                option("Shrink it to 2 minutes", systemImage: "timer") {
                    change("\(chore.title) is 2 minutes now") { draft in
                        draft.setMinutes(2)
                        draft.effort = .lowSpoons
                    }
                }
            }
            if let interval = longerInterval {
                option("Do it less often", details: interval.title, systemImage: "calendar") {
                    change("\(chore.title) is \(interval.title.midSentence) now") { $0.schedule.interval = interval }
                }
            }
            if !chore.isFlexibleWhenAble {
                option("Change it to whenever I can", systemImage: "wind") {
                    change("\(chore.title) is for whenever you can") { $0.schedule.mode = .flexibleWhenAble }
                }
            }
            handOver
            option("Archive it", details: "Keeps its history", systemImage: "archivebox") {
                session.archive(chore, in: modelContext)
            }
        }
        .padding(.bottom, 4)
    }

    @ViewBuilder
    private var handOver: some View {
        if let person = others.first, others.count == 1 {
            option("Hand it to \(person.displayName)", systemImage: "person.2") { hand(to: person) }
        } else if !others.isEmpty {
            OptionDivider()
            Menu {
                ForEach(others) { person in
                    Button(person.displayName) {
                        hand(to: person)
                        onFinish()
                    }
                }
            } label: {
                OptionRow(title: "Hand it to someone else", systemImage: "person.2")
            }
            .buttonStyle(.pressableRow)
        }
    }

    private func option(
        _ title: String,
        details: String? = nil,
        systemImage: String,
        action: @escaping () -> Void
    ) -> some View {
        VStack(spacing: 0) {
            OptionDivider()
            Button {
                action()
                onFinish()
            } label: {
                OptionRow(title: title, details: details, systemImage: systemImage)
            }
            .buttonStyle(.pressableRow)
        }
    }

    /// What this home usually manages, or else one step up. Set days have no interval to stretch.
    private var longerInterval: ChoreInterval? {
        guard chore.scheduleMode != .fixedCalendar else { return nil }
        let current = ChoreInterval(count: chore.intervalCount, unit: chore.intervalUnit)
        if let days = home.cadenceSuggestions[chore.id]?.suggestedIntervalDays, Double(days) > current.approximateDays {
            return ChoreInterval(count: days, unit: .days).simplified
        }
        return current.nextLonger
    }

    private var others: [HouseholdMember] {
        let responsible = chore.responsibleMemberID(at: home.now)
        return home.members.filter { $0.id != home.activeMember?.id && $0.id != responsible }
    }

    private func hand(to person: HouseholdMember) {
        let personID = person.id
        change("\(chore.title) went to \(person.displayName)") { draft in
            if draft.owner.mode == .alternating, let turn = draft.owner.turnOrder.firstIndex(of: personID) {
                // They take this turn, and the order stays the same.
                draft.owner.turnOrder = draft.owner.turnOrder.rotated(toStartAt: turn)
            } else {
                draft.owner.mode = .assigned
                draft.owner.personID = personID
            }
        }
    }

    private func change(_ message: String, _ edit: (inout ChoreDraft) -> Void) {
        session.makeEasier(chore, of: home, message: message, in: modelContext, change: edit)
    }
}
