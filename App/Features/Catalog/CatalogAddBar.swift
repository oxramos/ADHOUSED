import ADHOUSEDCore
import SwiftUI

/// Appears once something is picked: how to start the new chores, and one button to add them.
struct CatalogAddBar: View {
    let count: Int
    let isShared: Bool
    /// Off while typing, when the keyboard needs the room.
    let showsOptions: Bool
    @Binding var lastDone: InitialFreshnessSeed
    @Binding var assignment: AssignmentMode
    let onAdd: () -> Void
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let isLarge = dynamicTypeSize.isAccessibilitySize

        VStack(alignment: .leading, spacing: 10) {
            if showsOptions, !isLarge { options }
            HStack(spacing: 10) {
                Button(action: onAdd) {
                    Text("Add \(ChorePhrase.chores(count))")
                        .contentTransition(.numericText(value: Double(count)))
                }
                .buttonStyle(.ad(.primary, size: .large, expands: true))
                if showsOptions, isLarge { optionsMenu }
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 12)
        .padding(.bottom, 10)
    }

    private var options: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(question)
                .themeFont(.captionStrong, in: theme)
                .foregroundStyle(theme.secondaryInk)
                .accessibilityHidden(true)
            FlowChipLayout(horizontalSpacing: 8, verticalSpacing: 0) {
                Menu {
                    lastDonePicker.pickerStyle(.inline)
                } label: {
                    Chip(answer(lastDone), systemImage: "clock.arrow.circlepath", showsMenuIndicator: true)
                }
                .accessibilityLabel(question)
                .accessibilityValue(answer(lastDone))
                if isShared {
                    Menu {
                        assignmentPicker.pickerStyle(.inline)
                    } label: {
                        Chip(assignment.title, systemImage: assignment.symbolName, showsMenuIndicator: true)
                    }
                    .accessibilityLabel("Who does them")
                    .accessibilityValue(assignment.title)
                }
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
        }
    }

    /// At the largest text sizes the questions would cover the list, so they share one menu beside the button.
    private var optionsMenu: some View {
        Menu {
            lastDonePicker.pickerStyle(.menu)
            if isShared { assignmentPicker.pickerStyle(.menu) }
        } label: {
            Image(systemName: "slider.horizontal.3")
                .font(.system(size: 26, weight: .medium))
                .foregroundStyle(theme.accentInk)
                .frame(minWidth: 56, minHeight: 56)
                .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .accessibilityLabel(isShared ? "When they were last done, and who does them" : question)
    }

    private var lastDonePicker: some View {
        Picker(question, selection: $lastDone) {
            ForEach([InitialFreshnessSeed.autoStagger, .fresh, .dueNow], id: \.self) { Text(answer($0)).tag($0) }
        }
    }

    private var assignmentPicker: some View {
        Picker("Who does them", selection: $assignment) {
            ForEach([AssignmentMode.anyone, .alternating], id: \.self) { Text($0.title).tag($0) }
        }
    }

    private var question: String {
        count == 1 ? "When was this last done?" : "When were these last done?"
    }

    private func answer(_ seed: InitialFreshnessSeed) -> String {
        switch seed {
        case .autoStagger: count == 1 ? "Not sure" : "Not sure, spread them out"
        case .fresh: "Just now"
        case .dueSoon: "Some time ago, due soon"
        case .dueNow: "A while ago, due today"
        }
    }
}
