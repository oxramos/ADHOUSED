import SwiftUI
import SwiftData
import ADHOUSEDCore

struct QuickAddBar: View {
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.modelContext) private var modelContext

    @Bindable var session: AppSessionViewModel
    let householdID: UUID
    let members: [HouseholdMember]

    @State private var inputText: String = ""
    @State private var lastCreatedTask: ChoreTask? = nil
    @FocusState private var isFocused: Bool

    private var trimmedInput: String {
        inputText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var draft: QuickAddDraft? {
        guard !trimmedInput.isEmpty else { return nil }
        return QuickAddParser.parse(trimmedInput)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "bolt.badge.plus")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(theme.accentPrimary)

                TextField("What needs doing? (e.g. Vacuum living room every 2w)", text: $inputText)
                    .themeFont(.body, in: theme)
                    .focused($isFocused)
                    .submitLabel(.done)
                    .onSubmit {
                        commitQuickAdd()
                    }

                if !trimmedInput.isEmpty {
                    Button {
                        commitQuickAdd()
                    } label: {
                        Text("Add")
                            .themeFont(.pillLabel, in: theme)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 36)
                    }
                    .buttonStyle(TactileActionButtonStyle(fill: theme.accentPrimary, foreground: theme.onAccentPrimary))
                }

                Button {
                    HapticsEngine.shared.playMechanicalTap()
                    withAnimation(.easeInOut(duration: 0.18)) {
                        session.showingQuickAddBar = false
                    }
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(theme.secondaryInk)
                        .frame(width: 34, height: 36)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close quick add")
            }

            if let draft {
                HStack(spacing: 6) {
                    Label(draft.room.shortTitle, systemImage: draft.room.symbolName)
                        .themeFont(.microTag, in: theme)
                        .foregroundStyle(theme.roomAccent(for: draft.room))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3.5)
                        .background(
                            Capsule().fill(theme.roomAccent(for: draft.room).opacity(theme.isDark ? 0.18 : 0.12))
                        )

                    Text(draft.scheduleSummary)
                        .themeFont(.microTag, in: theme)
                        .foregroundStyle(theme.primaryInk)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3.5)
                        .background(Capsule().fill(theme.canvasSecondary))

                    Text("~\(draft.estimatedMinutes)m")
                        .themeFont(.microTag, in: theme)
                        .foregroundStyle(theme.secondaryInk)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3.5)
                        .background(Capsule().fill(theme.canvasSecondary))

                    Spacer(minLength: 0)
                }
            } else {
                HStack(spacing: 8) {
                    if let created = lastCreatedTask {
                        Text("Added \"\(created.title)\"")
                            .themeFont(.captionStrong, in: theme)
                            .foregroundStyle(theme.freshColor)
                            .lineLimit(1)

                        Button("Tweak details") {
                            session.showingQuickAddBar = false
                            session.editingTask = created
                        }
                        .themeFont(.captionStrong, in: theme)
                        .foregroundStyle(theme.accentPrimary)
                    } else {
                        Text("Tip: add \"daily\", \"every 3 days\", or \"10m\"")
                            .themeFont(.caption, in: theme)
                            .foregroundStyle(theme.secondaryInk)
                    }

                    Spacer(minLength: 4)

                    Button {
                        session.showingQuickAddBar = false
                        session.presentingStarterCatalogSheet = true
                    } label: {
                        Text("Browse Catalog")
                            .themeFont(.microTag, in: theme)
                            .foregroundStyle(theme.accentPrimary)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .adhousedCard(highlightTint: theme.accentPrimary, compact: true)
        .padding(.horizontal, 18)
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                isFocused = true
            }
        }
    }

    private func commitQuickAdd() {
        guard let draft, !draft.title.isEmpty else { return }
        HapticsEngine.shared.playMechanicalTap()
        let actorID = ADHOUSEDPreferences.shared.activeMemberID
        let assignedIDs: [UUID] = members.count > 1 && actorID != nil ? [] : []

        let newTask = ChoreTask(
            householdID: householdID,
            title: draft.title,
            iconSymbol: draft.iconSymbol,
            room: draft.room,
            scheduleMode: draft.scheduleMode,
            intervalUnit: draft.intervalUnit,
            intervalCount: draft.intervalCount,
            lastCompletedAt: nil,
            energyLevel: draft.energyLevel,
            estimatedMinutes: draft.estimatedMinutes,
            remindersEnabled: true,
            nagIntervalMinutes: 60,
            intensityTier: .gentlePings,
            assignmentMode: .anyone,
            assignedMemberIDs: assignedIDs,
            firstStep: draft.firstStep
        )
        modelContext.insert(newTask)
        try? modelContext.save()
        TaskActionService.awaitableReconcileAndReloadWidgets(in: modelContext)
        lastCreatedTask = newTask
        inputText = ""
    }
}
