import ADHOUSEDCore
import SwiftData
import SwiftUI

/// A quiet way around the chore on the card, such as "Not today".
struct UpNextOption: Identifiable {
    let title: String
    let action: () -> Void

    var id: String { title }
}

/// The one chore to do now. One button finishes it, the other gets it started, and the rest stays out of the way.
struct UpNextCard: View {
    let item: ChoreItem
    let home: HouseholdSnapshot
    /// The timer that's running for this chore.
    let timer: FocusTimerSession?
    let options: [UpNextOption]
    /// Bigger and centered, for when the card has the screen to itself.
    let isRoomy: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: isRoomy ? .center : .leading, spacing: isRoomy ? 22 : 16) {
            UpNextTitle(item: item, home: home, showsFirstStep: timer == nil, isRoomy: isRoomy)
            if let timer {
                UpNextTimer(timer: timer)
                    .transition(.opacity)
            }
            UpNextButtons(item: item, isTimed: timer != nil, isRoomy: isRoomy)
            if !options.isEmpty {
                quietOptions
            }
        }
        .adhousedAnimation(.snappy, value: timer == nil, reduceMotion: reduceMotion)
        .frame(maxWidth: .infinity)
        .adCard(.focused, padding: isRoomy ? 24 : 16)
    }

    private var quietOptions: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 4) { optionButtons }
            VStack(spacing: 0) { optionButtons }
        }
        .frame(maxWidth: .infinity)
        // Closer to the big buttons, because the small ones already have room around their words.
        .padding(.top, -8)
        .padding(.bottom, -6)
        .disabled(item.isSettling)
    }

    private var optionButtons: some View {
        ForEach(options) { option in
            Button(option.title, action: option.action)
                .buttonStyle(.ad(.quiet, size: .small))
        }
    }
}

/// The top of the card: icon, title, facts and where to begin. Tapping it shows everything about the chore.
private struct UpNextTitle: View {
    let item: ChoreItem
    let home: HouseholdSnapshot
    let showsFirstStep: Bool
    let isRoomy: Bool
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(AppSession.self) private var session

    var body: some View {
        Button {
            session.present(.choreDetail(item.chore))
        } label: {
            VStack(alignment: alignment, spacing: 14) {
                dialAndWords
                if showsFirstStep && !item.chore.firstStep.isEmpty {
                    SalientText("Start with: \(item.chore.firstStep)", style: .body)
                }
            }
            .multilineTextAlignment(isRoomy ? .center : .leading)
            .frame(maxWidth: .infinity, alignment: isRoomy ? .center : .leading)
        }
        .buttonStyle(.pressableRow)
        .accessibilityHint("Shows details")
        .accessibilityInputLabels([item.chore.title])
        .accessibilityIdentifier("up-next")
    }

    private var dialAndWords: some View {
        let isColumn = isRoomy || dynamicTypeSize.isAccessibilitySize
        let layout = isColumn
            ? AnyLayout(VStackLayout(alignment: alignment, spacing: 14))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 14))
        return layout {
            UpNextDial(item: item, size: dialSize)
            VStack(alignment: alignment, spacing: 4) {
                SalientText(item.chore.title, style: .title)
                    .strikethrough(item.isSettling, color: theme.secondaryInk)
                ChoreFacts(item: item, home: home)
            }
            // A short title sits next to the middle of the dial. A long one grows down from its top.
            .frame(maxWidth: isColumn ? nil : .infinity, minHeight: isColumn ? nil : dialSize, alignment: .leading)
        }
    }

    private var alignment: HorizontalAlignment { isRoomy ? .center : .leading }
    private var dialSize: CGFloat { isRoomy ? 104 : 68 }
}

/// How fresh the chore is, until it's done: then a check mark lands on it.
private struct UpNextDial: View {
    let item: ChoreItem
    let size: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            FreshnessDial(iconSymbol: item.chore.iconSymbol, snapshot: item.freshness, size: size)
                .opacity(item.isSettling ? 0 : 1)
            if item.isSettling {
                CheckCircle(isDone: true, size: size)
                    .transition(landing)
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.6), value: item.isSettling)
    }

    private var landing: AnyTransition {
        reduceMotion ? .opacity : .scale(scale: 0.4).combined(with: .opacity)
    }
}

/// "Done", and next to it the button that makes starting easy.
private struct UpNextButtons: View {
    let item: ChoreItem
    let isTimed: Bool
    let isRoomy: Bool
    @Environment(\.modelContext) private var modelContext
    @Environment(AppSession.self) private var session

    var body: some View {
        Group {
            if isRoomy {
                stacked(spacing: 10)
            } else {
                ViewThatFits(in: .horizontal) {
                    sideBySide(showsSymbol: true)
                    // Smaller iPhones and typewriter typefaces only have room for the words.
                    sideBySide(showsSymbol: false)
                    stacked(spacing: 8)
                }
            }
        }
        // It has just been finished, and the next chore is on its way.
        .disabled(item.isSettling)
    }

    private func sideBySide(showsSymbol: Bool) -> some View {
        HStack(spacing: 10) {
            doneButton
            secondButton(showsSymbol: showsSymbol, expands: false)
                // Keeps its words on one line. "Done" takes what's left.
                .fixedSize(horizontal: true, vertical: false)
        }
    }

    private func stacked(spacing: CGFloat) -> some View {
        VStack(spacing: spacing) {
            doneButton
            secondButton(showsSymbol: true, expands: true)
        }
    }

    private var doneButton: some View {
        Button("Done", systemImage: "checkmark") {
            session.complete(item.chore, in: modelContext)
        }
        .buttonStyle(.ad(.primary, size: .large, expands: true))
    }

    @ViewBuilder
    private func secondButton(showsSymbol: Bool, expands: Bool) -> some View {
        if isTimed {
            Button(action: session.openTimer) { label("Open timer", showsSymbol: showsSymbol) }
                .buttonStyle(.ad(.secondary, size: .large, expands: expands))
        } else {
            let suggested = item.chore.suggestedTimerMinutes
            Menu {
                ForEach(ChoreMenu.timerLengths.filter { $0 != suggested }, id: \.self) { minutes in
                    Button(FocusTimerFormat.minutes(minutes)) {
                        session.startTimer(for: item.chore, minutes: minutes)
                    }
                }
            } label: {
                label("Start \(FocusTimerFormat.minutes(suggested))", showsSymbol: showsSymbol)
            } primaryAction: {
                session.startTimer(for: item.chore, minutes: suggested)
            }
            .menuStyle(.button)
            .buttonStyle(.ad(.secondary, size: .large, expands: expands))
        }
    }

    @ViewBuilder
    private func label(_ title: String, showsSymbol: Bool) -> some View {
        if showsSymbol {
            Label(title, systemImage: "timer")
        } else {
            Text(title)
        }
    }
}
