import ADHOUSEDCore
import SwiftUI

/// What the app does, what makes it different, and who's holding this iPhone.
struct WelcomeStep: View {
    @Binding var me: PersonDraft
    let onContinue: () -> Void
    let onInvited: () -> Void

    var body: some View {
        OnboardingPage(
            step: .welcome,
            title: "Your home, out of your head",
            message: "ADHOUSED remembers your chores and shows you which one to start with.",
            main: OnboardingAction(title: "Continue", perform: onContinue),
            other: OnboardingAction(title: "I was invited to a home", perform: onInvited)
        ) {
            FreshnessDemo()
            SettingsSection("What's your name?") {
                PersonFields(person: $me, isOwner: true)
            }
        }
    }
}
