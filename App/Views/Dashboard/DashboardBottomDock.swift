import SwiftUI
import SwiftData
import ADHOUSEDCore

struct DashboardBottomDock: View {
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.modelContext) private var modelContext

    @Bindable var session: AppSessionViewModel
    let householdID: UUID
    let members: [HouseholdMember]
    let activeUnarchivedTasks: [ChoreTask]

    var body: some View {
        VStack(spacing: 8) {
            // 1. Live 8-Second Undo Toast (supports Task completion & Fresh Start)
            if let toast = session.undoToast {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.seal.fill")
                        .foregroundStyle(theme.freshColor)
                        .font(.title3)
                    Text(.init(toast.headlineMarkdown))
                        .themeFont(.body, in: theme)
                        .foregroundStyle(theme.primaryInk)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 6)
                    Button {
                        session.performUndoToast(in: modelContext)
                    } label: {
                        Text("Undo")
                            .themeFont(.pillLabel, in: theme)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(TactileActionButtonStyle(fill: theme.accentSecondary, foreground: theme.onAccentSecondary))
                    .fixedSize()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .adhousedCard(highlightTint: theme.freshColor, leadingStripe: theme.freshColor, compact: true)
                .padding(.horizontal, 18)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            // 2. Inline Quick Add Bar
            if session.showingQuickAddBar {
                QuickAddBar(
                    session: session,
                    householdID: householdID,
                    members: members
                )
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            // 3. Live Active Focus Sprint Banner
            if let sprint = session.activeSprint,
               let sprintTask = activeUnarchivedTasks.first(where: { $0.id == sprint.taskID }) {
                TimelineView(.periodic(from: .now, by: 1.0)) { timeline in
                    let remaining = max(0, Int(sprint.targetEndDate.timeIntervalSince(timeline.date)))
                    let mins = remaining / 60
                    let secs = remaining % 60
                    HStack(spacing: 10) {
                        Image(systemName: "timer")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(theme.warmingColor)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Focus Timer: \(sprintTask.title)")
                                .themeFont(.captionStrong, in: theme)
                                .foregroundStyle(theme.primaryInk)
                                .lineLimit(1)
                            Text(remaining > 0 ? String(format: "%d:%02d remaining", mins, secs) : "Timer finished — tap Open to complete!")
                                .themeFont(.caption, in: theme)
                                .foregroundStyle(theme.secondaryInk)
                        }
                        Spacer(minLength: 6)
                        Button {
                            session.presentingSprintSheetForTask = sprintTask
                        } label: {
                            Text("Open")
                                .themeFont(.pillLabel, in: theme)
                                .fixedSize(horizontal: true, vertical: false)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 6)
                        }
                        .buttonStyle(TactileActionButtonStyle(fill: theme.warmingColor, foreground: theme.onWarming))

                        Button {
                            HapticsEngine.shared.playMechanicalTap()
                            session.cancelActiveSprint()
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(theme.secondaryInk)
                                .frame(width: 34, height: 34)
                                .background(Circle().fill(theme.canvasSecondary))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Cancel Focus Timer")
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .adhousedCard(highlightTint: theme.warmingColor, leadingStripe: theme.warmingColor, compact: true)
                    .padding(.horizontal, 18)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }

            // 4. Focused Action Dock (Pick One For Me + Quick Add + Catalog/Editor Menu)
            HStack(spacing: 8) {
                Button {
                    HapticsEngine.shared.playMechanicalTap()
                    session.pickOneExcludedIDs = []
                    session.presentingPickOneSheet = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "die.face.5.fill")
                            .font(.system(size: 13.5, weight: .bold))
                        Text("Pick One")
                            .themeFont(.subheadlineStrong, in: theme)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                }
                .buttonStyle(TactileActionButtonStyle(fill: theme.cardSurface, foreground: theme.primaryInk))

                Button {
                    HapticsEngine.shared.playMechanicalTap()
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.84)) {
                        session.showingQuickAddBar.toggle()
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: session.showingQuickAddBar ? "chevron.down.circle.fill" : "plus.circle.fill")
                            .font(.system(size: 14.5, weight: .bold))
                        Text("Add")
                            .themeFont(.subheadlineStrong, in: theme)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .padding(.horizontal, 18)
                    .frame(height: 44)
                }
                .buttonStyle(
                    TactileActionButtonStyle(
                        fill: theme.accentPrimary,
                        foreground: theme.onAccentPrimary
                    )
                )

                Menu {
                    Button {
                        session.showingQuickAddBar = false
                        session.presentingNewTaskSheet = true
                    } label: {
                        Label("Full Chore Editor…", systemImage: "square.and.pencil")
                    }
                    Button {
                        session.showingQuickAddBar = false
                        session.presentingStarterCatalogSheet = true
                    } label: {
                        Label("Browse Chore Catalog…", systemImage: "books.vertical.fill")
                    }
                } label: {
                    Image(systemName: "books.vertical.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(theme.primaryInk)
                        .frame(width: 44, height: 44)
                        .adhousedCard(compact: true)
                }
                .accessibilityLabel("Full chore editor and catalog")
            }
            .padding(.horizontal, 18)
            .padding(.top, 9)
            .padding(.bottom, 6)
            .background {
                ZStack(alignment: .top) {
                    theme.canvasBackground.opacity(0.95)
                    Rectangle()
                        .fill(theme.borderInk.opacity(0.65))
                        .frame(height: 0.8)
                }
                .ignoresSafeArea(edges: .bottom)
            }
        }
    }
}
