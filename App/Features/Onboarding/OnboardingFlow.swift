import ADHOUSEDCore
import SwiftData
import SwiftUI
import UIKit

/// From the first launch to the first chore: five short steps, each with a good answer filled in.
struct OnboardingFlow: View {
    @Environment(AppSession.self) private var session
    @Environment(ADHOUSEDPreferences.self) private var preferences
    @Environment(\.modelContext) private var modelContext
    @State private var draft = OnboardingDraft.restored()
    @State private var hasMadeHome = false

    var body: some View {
        ZStack {
            if isHomeOnItsWay {
                JoiningHome()
            } else {
                steps
            }
        }
        .onChange(of: draft) { draft.keep() }
        .onChange(of: failedInvitation, initial: true) {
            // Otherwise they'd set up a second home without knowing that the link didn't work.
            if failedInvitation != nil { open(.invited) }
        }
        .onDisappear(perform: welcomeNewcomer)
        .saveFailureAlert()
    }

    /// One they joined, or the one they share from another iPhone, which the app finds by itself.
    private var isHomeOnItsWay: Bool {
        preferences.isAcceptedCloudShareParticipant
            || preferences.sharesHome && HouseholdCloudSyncService.shared.isSyncing
    }

    /// Why an invitation that they opened didn't work, which the page about invitations explains.
    private var failedInvitation: String? {
        preferences.sharesHome ? nil : HouseholdCloudSyncService.shared.lastSyncErrorMessage
    }

    private var steps: some View {
        NavigationStack(path: $draft.path) {
            WelcomeStep(me: $draft.me) {
                open(.people)
            } onInvited: {
                open(.invited)
            }
            .navigationDestination(for: OnboardingStep.self, destination: page)
        }
    }

    @ViewBuilder
    private func page(for step: OnboardingStep) -> some View {
        switch step {
        case .welcome:
            // The first page of the stack, so it's never pushed.
            EmptyView()
        case .people:
            PeopleStep(me: draft.me, others: $draft.others, assignment: $draft.assignment) { open(.chores) }
        case .chores:
            FirstChoresStep(rooms: $draft.rooms, selection: $draft.selection) { open(.reminders) }
        case .reminders:
            RemindersStep(dayStart: $draft.dayStart, dayEnd: $draft.dayEnd) { open(.look) }
        case .look:
            LookStep(onFinish: finish)
        case .invited:
            InvitedPage()
        }
    }

    private func open(_ step: OnboardingStep) {
        // A second tap while the next page slides in shouldn't open it twice.
        guard !draft.path.contains(step) else { return }
        draft.path.append(step)
    }

    private func finish() {
        guard !hasMadeHome else { return }
        session.attempt {
            try draft.makeHome(in: modelContext)
            hasMadeHome = true
            // After starting over, the app may still be on the tab it was on before.
            session.open(.today, in: modelContext)
            HapticsEngine.shared.playCompletionCelebration()
        }
    }

    /// Joining a home or opening a copy of one ends onboarding too, and brings people along. What's left to find out
    /// is which of them holds this iPhone.
    private func welcomeNewcomer() {
        let people = (try? modelContext.fetchCount(FetchDescriptor<HouseholdMember>())) ?? 0
        // Without any people the app only lost sight of its data for a moment, and the answers are still needed.
        guard !hasMadeHome, people > 0 else { return }
        OnboardingDraft.forget()
        session.open(.today, in: modelContext)

        let isJoined = preferences.isAcceptedCloudShareParticipant
        guard isJoined || people > 1 else { return }
        // After starting over, this can be a home they already said who they are in.
        UserDefaults.standard.removeObject(forKey: SharingContent.introducedInKey)
        Task { [session] in
            // SwiftUI drops a sheet that's requested while an alert is open, like the one saying that a file was added.
            repeat { try? await Task.sleep(for: .milliseconds(600)) } while session.sheet == nil && isAnythingPresented
            guard session.sheet == nil else { return }
            session.present(isJoined ? .sharing : .settings(.household))
        }
    }

    private var isAnythingPresented: Bool {
        UIApplication.shared.connectedScenes.contains { scene in
            (scene as? UIWindowScene)?.keyWindow?.rootViewController?.presentedViewController != nil
        }
    }
}
