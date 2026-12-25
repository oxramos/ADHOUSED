import ADHOUSEDCore
import SwiftUI

/// A break opened in the editor.
struct BreakDraft: Identifiable {
    let window: VacationBreakWindow
    /// Kept from the moment the editor opened, so the form doesn't change under someone's finger while it closes.
    let isNew: Bool

    var id: UUID { window.id }
}

/// Dates, a name and the one choice a break has. The same form plans a new break and changes an existing one.
struct BreakEditor: View {
    private let isNew: Bool
    private let hasStarted: Bool
    private let now: Date
    private let onSave: (VacationBreakWindow) -> Void
    private let onRemove: () -> Void

    @State private var window: VacationBreakWindow
    @State private var name: String
    @Environment(\.dismiss) private var dismiss
    @Environment(\.adhousedTheme) private var theme

    private static let unnamed = "Break"
    private static let shortest: TimeInterval = 15 * 60

    init(
        _ draft: BreakDraft,
        now: Date = .now,
        onSave: @escaping (VacationBreakWindow) -> Void,
        onRemove: @escaping () -> Void
    ) {
        isNew = draft.isNew
        hasStarted = !draft.isNew && draft.window.startDate <= now
        self.now = now
        self.onSave = onSave
        self.onRemove = onRemove
        window = draft.window
        name = draft.window.title == Self.unnamed ? "" : draft.window.title
    }

    var body: some View {
        NavigationStack {
            List {
                dates.themedListRow(top: 12)
                ChoresWaitToggle(isOn: $window.freezeChoreDecay)
                    .adCard()
                    .themedListRow()
                nameField.themedListRow()
                // A break that's on is ended from its card, which also makes up for the days chores waited.
                if !isNew && !hasStarted {
                    Button("Remove this break", role: .destructive, action: remove)
                        .buttonStyle(.ad(.destructive, expands: true))
                        .themedListRow(top: 12)
                }
            }
            .themedList()
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(isNew ? "Plan a break" : "Change this break")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", role: .confirm, action: save)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(theme.canvasBackground)
        .tint(theme.accentPrimary)
    }

    private var dates: some View {
        VStack(alignment: .leading, spacing: 14) {
            // The start of a break that's on is in the past, so only its end can move.
            if !hasStarted {
                MomentPicker(title: "From", moment: start, earliest: min(window.startDate, now))
                Divider().overlay(theme.hairline)
            }
            MomentPicker(title: "Until", moment: $window.endDate, earliest: earliestEnd)
        }
        .adCard()
    }

    private var nameField: some View {
        TextField("Name", text: $name, prompt: Text("Name it, if you like"))
            .themeFont(.body, in: theme)
            .submitLabel(.done)
            .adhousedInputField()
    }

    private var earliestEnd: Date {
        hasStarted ? now : window.startDate.addingTimeInterval(Self.shortest)
    }

    /// Moving the start keeps the break as long as it was.
    private var start: Binding<Date> {
        Binding {
            window.startDate
        } set: { newStart in
            window.endDate.addTimeInterval(newStart.timeIntervalSince(window.startDate))
            window.startDate = newStart
        }
    }

    private func save() {
        onSave(
            VacationBreakWindow(
                id: window.id,
                title: name.trimmingCharacters(in: .whitespacesAndNewlines),
                iconSymbol: window.iconSymbol,
                startDate: window.startDate,
                endDate: window.endDate,
                freezeChoreDecay: window.freezeChoreDecay,
                appliedDecayShiftSeconds: window.appliedDecayShiftSeconds,
                createdAt: window.createdAt
            )
        )
        dismiss()
    }

    private func remove() {
        onRemove()
        dismiss()
    }
}

/// A day and a time with a label. At accessibility text sizes the day and the time get a line each.
private struct MomentPicker: View {
    let title: String
    @Binding var moment: Date
    let earliest: Date
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 8) {
                label.accessibilityHidden(true)
                DatePicker("\(title), day", selection: $moment, in: earliest..., displayedComponents: .date)
                    .labelsHidden()
                DatePicker("\(title), time", selection: $moment, in: earliest..., displayedComponents: .hourAndMinute)
                    .labelsHidden()
            }
        } else {
            DatePicker(selection: $moment, in: earliest..., displayedComponents: [.date, .hourAndMinute]) { label }
        }
    }

    private var label: some View {
        Text(title)
            .themeFont(.bodyStrong, in: theme)
            .foregroundStyle(theme.primaryInk)
    }
}
