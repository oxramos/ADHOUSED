import ADHOUSEDCore
import SwiftData
import SwiftUI

/// For when everything looks equally hard: one chore at a time, and a first stretch short enough to say yes to.
struct HelpMeChooseSheet: View {
    let home: HouseholdSnapshot
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(AppSession.self) private var session
    @State private var wish: ChoreWish
    /// Stays until something changes, so it never switches by itself while someone makes up their mind.
    @State private var suggestion: ChoreSuggestion?
    @State private var passed: Set<UUID> = []

    init(home: HouseholdSnapshot) {
        self.home = home
        _wish = State(initialValue: ChoreWish(energy: home.capacity?.energy))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if let suggestion, let suggested {
                        SuggestionPile(item: suggested, suggestion: suggestion)
                        WishFilters(wish: $wish)
                    } else if !needsSuggestion {
                        NothingToSuggest(hasChores: !home.chores.isEmpty)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
            }
            .scrollBounceBehavior(.basedOnSize)
            .undoToast()
            .safeAreaBar(edge: .bottom) { actions }
            .navigationTitle("Help me choose")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
                }
            }
        }
        // The shell's confetti plays behind this sheet.
        .overlay { CompletionCelebration(trigger: session.completionCount) }
        .presentationDetents(dynamicTypeSize.isAccessibilitySize ? [.large] : [.fraction(0.66), .large])
        .onAppear {
            passed = session.passedOver
            choose()
        }
        .onChange(of: wish) { choose() }
        .onChange(of: needsSuggestion) { _, isNeeded in
            if isNeeded { choose() }
        }
        .onChange(of: suggestion) { old, new in
            guard old != nil, let new, let title = suggested?.chore.title else { return }
            let message = [new.note, "\(title).", new.reason].compactMap { $0 }.joined(separator: " ")
            AccessibilityNotification.Announcement(message, interrupts: false).post()
        }
    }

    @ViewBuilder
    private var actions: some View {
        if let suggested {
            let minutes = min(wish.time?.limit ?? 5, suggested.chore.easyStartMinutes)
            SuggestionActions(
                minutes: minutes,
                onStart: { session.startTimer(for: suggested.chore, minutes: minutes) },
                onPass: { passOver(suggested) },
                onDone: { session.complete(suggested.chore, in: modelContext) }
            )
        }
    }

    private var suggested: ChoreItem? {
        suggestion.flatMap { home.item(for: $0.choreID) }
    }

    /// True once the suggested chore is done or gone, and when something to suggest turns up.
    private var needsSuggestion: Bool {
        let candidates = ChoreChooser(home: home, wish: wish).candidates
        guard let suggestion else { return !candidates.isEmpty }
        return !candidates.contains { $0.id == suggestion.choreID }
    }

    private func choose() {
        let chooser = ChoreChooser(home: home, wish: wish)
        // The first one is simply there when the sheet opens.
        withAnimation(suggestion == nil ? nil : .snappy) {
            suggestion = chooser.next(after: suggestion?.choreID, passed: &passed)
        }
    }

    private func passOver(_ item: ChoreItem) {
        passed.insert(item.id)
        session.passOver(item.chore)
        choose()
    }
}

/// Both are optional. Tapping a chosen one again lets go of it.
private struct WishFilters: View {
    @Binding var wish: ChoreWish

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ChipQuestion(
                question: "How much time do you have?",
                answers: SpareTime.allCases,
                selection: wish.time,
                title: \.title,
                spokenTitle: \.spokenTitle
            ) { time in
                wish.time = wish.time == time ? nil : time
            }
            ChipQuestion(
                question: "And energy?",
                answers: DailyCapacity.Energy.allCases,
                selection: wish.energy,
                title: \.title,
                spokenTitle: { "\($0.title) energy" }
            ) { energy in
                wish.energy = wish.energy == energy ? nil : energy
            }
        }
    }
}

private struct NothingToSuggest: View {
    let hasChores: Bool
    @Environment(AppSession.self) private var session

    var body: some View {
        if hasChores {
            EmptyStateView(
                systemImage: "checkmark.circle",
                title: "Nothing is waiting",
                message: "Everything is done or put off for later."
            )
        } else {
            EmptyStateView(
                systemImage: "checklist",
                title: "No chores yet",
                message: "Add one first. Come back here whenever it's hard to choose."
            ) {
                Button("Add a chore") { session.present(.quickAdd(text: nil)) }
                    .buttonStyle(.ad(.primary))
            }
        }
    }
}
