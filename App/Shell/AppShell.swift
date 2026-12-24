import ADHOUSEDCore
import SwiftUI

/// The tab bar, the running timer above it, and the one place every sheet is presented from.
struct AppShell: View {
    let home: HouseholdSnapshot
    @Environment(AppSession.self) private var session
    @Environment(FocusTimerController.self) private var timer
    @Namespace private var timerTransition

    var body: some View {
        @Bindable var session = session

        TabView(selection: tabSelection) {
            Tab("Today", systemImage: "checklist", value: AppTab.today) {
                TodayScreen(home: home).undoToast()
            }
            Tab("Home", systemImage: "square.grid.2x2", value: AppTab.home) {
                HomeScreen(home: home).undoToast()
            }
            Tab("Wins", systemImage: "trophy", value: AppTab.wins) {
                WinsScreen(home: home).undoToast()
            }
            Tab("Add", systemImage: "plus", value: AppTab.add, role: .addButton) {
                ThemedCanvas()
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        .tabViewBottomAccessory(isEnabled: timer.session != nil) {
            if let running = timer.session {
                TimerAccessory(timer: running)
                    .matchedTransitionSource(id: "timer", in: timerTransition)
            }
        }
        .sheet(item: $session.sheet, onDismiss: session.presentationDidDismiss) { sheet in
            AppSheetContent(sheet: sheet, home: home)
        }
        .fullScreenCover(isPresented: $session.isTimerPresented, onDismiss: session.presentationDidDismiss) {
            FocusTimerScreen(home: home)
                .saveFailureAlert()
                .navigationTransition(.zoom(sourceID: "timer", in: timerTransition))
        }
        .overlay { CompletionCelebration(trigger: session.completionCount) }
        .saveFailureAlert(isFrontmost: session.sheet == nil && !session.isTimerPresented)
    }

    /// Tapping Add opens quick add and leaves the current tab where it was.
    private var tabSelection: Binding<AppTab> {
        Binding {
            session.selectedTab
        } set: { tab in
            if tab == .add {
                session.present(.quickAdd(text: nil))
            } else {
                session.selectedTab = tab
            }
        }
    }
}

private struct SaveFailureAlert: ViewModifier {
    let isFrontmost: Bool
    @Environment(AppSession.self) private var session

    func body(content: Content) -> some View {
        content.alert(
            "That wasn't saved",
            isPresented: Binding(
                get: { isFrontmost && session.saveFailure != nil },
                set: { if !$0 { session.saveFailure = nil } }
            )
        ) {
            Button("OK") {}
        } message: {
            Text("\(session.saveFailure ?? "") Your chores are unchanged. Please try again.")
        }
    }
}

extension View {
    /// Only the frontmost presentation can show an alert, so sheets and the timer attach their own.
    func saveFailureAlert(isFrontmost: Bool = true) -> some View {
        modifier(SaveFailureAlert(isFrontmost: isFrontmost))
    }
}

private extension TabRole {
    /// A separate button at the trailing end of the tab bar.
    static var addButton: TabRole {
        if #available(iOS 27, *) {
            .prominent
        } else {
            // iOS 26 only sets the search tab apart; with its own icon it reads as a button.
            .search
        }
    }
}
