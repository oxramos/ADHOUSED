import ADHOUSEDCore
import SwiftUI

/// Where the keyboard is.
enum ChoreEditorField: Hashable {
    case name, firstStep
    case step(UUID)
}

/// Everything there is to say about a chore, from what matters most to what's optional.
struct ChoreEditorForm<Footer: View>: View {
    @Binding private var draft: ChoreDraft
    @Binding private var hasOwnRoom: Bool
    private let home: HouseholdSnapshot
    private let outlook: String
    private let isNew: Bool
    private let firstSection: ChoreEditorSection
    private let pickIcon: () -> Void
    private let footer: Footer
    @State private var unfolded: Set<ChoreEditorSection>
    @FocusState private var focus: ChoreEditorField?

    init(
        draft: Binding<ChoreDraft>,
        hasOwnRoom: Binding<Bool>,
        home: HouseholdSnapshot,
        outlook: String,
        isNew: Bool,
        firstSection: ChoreEditorSection,
        pickIcon: @escaping () -> Void,
        @ViewBuilder footer: () -> Footer
    ) {
        _draft = draft
        _hasOwnRoom = hasOwnRoom
        self.home = home
        self.outlook = outlook
        self.isNew = isNew
        self.firstSection = firstSection
        self.pickIcon = pickIcon
        self.footer = footer()
        unfolded = [firstSection]
    }

    var body: some View {
        ScrollViewReader { scroll in
            SettingsForm {
                EditorNameSection(draft: $draft, hasOwnRoom: $hasOwnRoom, focus: $focus, pickIcon: pickIcon)
                    .id(ChoreEditorSection.room)
                EditorScheduleSection(schedule: $draft.schedule, outlook: outlook)
                    .id(ChoreEditorSection.schedule)
                EditorLengthSection(draft: $draft)
                    .id(ChoreEditorSection.length)
                optional
                footer
            }
            .task {
                if firstSection != .essentials { scroll.scrollTo(firstSection, anchor: .top) }
            }
        }
        .onAppear {
            if firstSection == .steps {
                focus = .firstStep
            } else if isNew && !draft.hasTitle {
                focus = .name
            }
        }
    }

    // MARK: What can wait

    private var optional: some View {
        SettingsSection("More") {
            SettingsCard {
                fold("How to start", value: draft.stepSummary, systemImage: "figure.walk", .steps) {
                    EditorSteps(draft: $draft, focus: $focus)
                }
                fold("Reminders", value: draft.reminderSummary, systemImage: "bell.fill", .reminders) {
                    EditorReminders(
                        reminders: $draft.reminders,
                        isFlexible: draft.schedule.mode == .flexibleWhenAble
                    )
                }
                if home.isShared {
                    fold("Who does it", value: draft.ownerSummary(in: home), systemImage: "person.2.fill", .owner) {
                        EditorOwner(owner: $draft.owner, home: home)
                    }
                }
                fold("Effort", value: draft.effort.label, systemImage: draft.effort.symbolName, .effort) {
                    EditorEffort(effort: $draft.effort)
                }
                let lastDone = draft.startSummary(now: home.now)
                fold("Last done", value: lastDone, systemImage: "clock.arrow.circlepath", .lastDone) {
                    EditorLastDone(start: $draft.start, mode: draft.schedule.mode, outlook: outlook, home: home)
                }
            }
        }
    }

    private func fold(
        _ title: String,
        value: String,
        systemImage: String,
        _ section: ChoreEditorSection,
        @ViewBuilder content: () -> some View
    ) -> some View {
        EditorFold(title: title, value: value, systemImage: systemImage, isOpen: isOpen(section), content: content)
            .id(section)
    }

    private func isOpen(_ section: ChoreEditorSection) -> Binding<Bool> {
        Binding {
            unfolded.contains(section)
        } set: { isOpen in
            if isOpen { unfolded.insert(section) } else { unfolded.remove(section) }
        }
    }
}
