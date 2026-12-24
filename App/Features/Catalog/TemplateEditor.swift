import ADHOUSEDCore
import SwiftUI

/// A template being written or changed.
struct TemplateDraft: Hashable {
    let template: StarterChoreTemplate
    let isNew: Bool
}

/// What a template fills in when its chore is added. Made of the same parts as the chore editor, with fewer questions.
struct TemplateEditor: View {
    private enum Field { case name, firstStep }

    private let isNew: Bool
    /// The usual lengths, and the one it came with if that's another.
    private let minuteChoices: [Int]
    private let onSave: (StarterChoreTemplate) -> Void
    @State private var template: StarterChoreTemplate
    /// A new template takes its room and icon from the name until someone picks their own.
    @State private var hasOwnRoom = false
    @State private var hasOwnIcon = false
    @State private var isPickingIcon = false
    @FocusState private var focus: Field?
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.dismiss) private var dismiss

    init(_ draft: TemplateDraft, onSave: @escaping (StarterChoreTemplate) -> Void) {
        isNew = draft.isNew
        minuteChoices = Set(ChoreDraft.usualMinutes + [draft.template.estimatedMinutes]).sorted()
        self.onSave = onSave
        var start = draft.template
        // Set days start out with today, like in the chore editor. Without a day, the chore would never come round.
        if start.fixedWeekdays.isEmpty { start.fixedWeekdays = [Calendar.current.component(.weekday, from: .now)] }
        template = start
    }

    var body: some View {
        SettingsForm {
            VStack(alignment: .leading, spacing: 14) {
                name
                rooms
            }
            SettingsSection("How often") { rhythm }
            SettingsSection("How long it takes") { lengths }
            SettingsSection("First step") { firstStep }
        }
        .navigationTitle(isNew ? "New catalog chore" : "Edit catalog chore")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save", role: .confirm, action: save).disabled(trimmedTitle.isEmpty)
            }
        }
        .sheet(isPresented: $isPickingIcon) {
            IconPickerSheet(selection: template.iconSymbol, title: template.title, room: template.room) { symbol in
                hasOwnIcon = true
                template.iconSymbol = symbol
            }
            .presentationBackground(theme.canvasBackground)
            .presentationDragIndicator(.visible)
            .tint(theme.accentPrimary)
        }
        .onAppear { if isNew { focus = .name } }
        .onChange(of: template.title) { suggestFromName() }
    }

    // MARK: - Questions

    private var name: some View {
        RowOrColumn(alignment: .top, spacing: 12) {
            Button { isPickingIcon = true } label: {
                ChoreIconBadgeView(iconSymbol: template.iconSymbol, tint: theme.roomInk(for: template.room), size: 52)
                    .overlay(alignment: .bottomTrailing) { EditMark().offset(x: 4, y: 4) }
            }
            .buttonStyle(.pressableRow)
            .accessibilityLabel("Change the icon")
            WrappingField("Name", text: $template.title, prompt: "Pack for the weekend") { focus = nil }
                .themeFont(.sectionTitle, in: theme)
                .submitLabel(.done)
                .focused($focus, equals: .name)
                .adhousedInputField()
        }
    }

    private var rooms: some View {
        ChoiceFlow {
            ForEach(RoomCategory.allCases) { room in
                ChoiceChip(
                    room.title,
                    systemImage: room.symbolName,
                    isChosen: room == template.room,
                    tint: theme.roomInk(for: room)
                ) {
                    hasOwnRoom = true
                    template.room = room
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Room")
    }

    private var rhythm: some View {
        VStack(alignment: .leading, spacing: 10) {
            ChoiceFlow {
                ForEach(ScheduleMode.allCases) { mode in
                    ChoiceChip(mode.title, isChosen: mode == template.scheduleMode) { template.scheduleMode = mode }
                }
            }
            VStack(alignment: .leading, spacing: 0) {
                if template.scheduleMode == .fixedCalendar {
                    SetDaysPicker(days: $template.fixedWeekdays)
                } else {
                    EditorIntervalPicker(interval: interval)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .adCard(padding: 12, compact: true)
        }
    }

    private var interval: Binding<ChoreInterval> {
        Binding {
            ChoreInterval(count: template.intervalCount, unit: template.intervalUnit)
        } set: { interval in
            template.intervalCount = interval.count
            template.intervalUnit = interval.unit
        }
    }

    private var lengths: some View {
        ChoiceFlow {
            ForEach(minuteChoices, id: \.self) { minutes in
                ChoiceChip(
                    ChorePhrase.duration(minutes: minutes),
                    spokenTitle: ChorePhrase.spokenDuration(minutes: minutes),
                    isChosen: minutes == template.estimatedMinutes
                ) {
                    template.estimatedMinutes = minutes
                    template.energyLevel = QuickAddParser.energyLevel(forMinutes: minutes)
                }
            }
        }
    }

    private var firstStep: some View {
        WrappingField("First step", text: $template.firstStep, prompt: "Put the suitcase on the bed") { focus = nil }
            .themeFont(.body, in: theme)
            .submitLabel(.done)
            .focused($focus, equals: .firstStep)
            .adhousedInputField()
    }

    // MARK: - Saving

    private var trimmedTitle: String {
        template.title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func suggestFromName() {
        guard isNew else { return }
        let guess = StarterChoreTemplate(typed: trimmedTitle)
        if !hasOwnRoom { template.room = guess.room }
        if !hasOwnIcon { template.iconSymbol = guess.iconSymbol }
    }

    private func save() {
        var finished = template
        finished.title = trimmedTitle
        finished.firstStep = template.firstStep.trimmingCharacters(in: .whitespacesAndNewlines)
        onSave(finished)
        dismiss()
    }
}
