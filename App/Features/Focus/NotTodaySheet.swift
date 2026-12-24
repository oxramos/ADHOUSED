import ADHOUSEDCore
import SwiftUI

/// Puts a chore off without a fuss: one tap on when it should come back, and it's off the list until then.
struct NotTodaySheet: View {
    let chore: ChoreTask
    let home: HouseholdSnapshot
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var isPickingDay = false
    @State private var isMakingEasier = false
    @State private var detent = Self.partialHeight

    private static let partialHeight = PresentationDetent.fraction(0.7)

    var body: some View {
        NavigationStack {
            ScrollView {
                if let item {
                    NotTodayChoices(
                        item: item,
                        home: home,
                        isPickingDay: $isPickingDay,
                        isMakingEasier: $isMakingEasier,
                        onFinish: { dismiss() }
                    )
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
                }
            }
            .navigationTitle("Not today")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
                }
            }
        }
        .presentationDetents([Self.partialHeight, .large], selection: $detent)
        .onAppear {
            if dynamicTypeSize.isAccessibilitySize { detent = .large }
        }
        // What opens up needs the room.
        .onChange(of: isPickingDay || isMakingEasier) { _, isOpen in
            if isOpen { detent = .large }
        }
        // Done or gone in the meantime, on another iPhone or from a widget.
        .onChange(of: item?.chore.lastCompletedAt) { dismiss() }
        .onChange(of: item == nil, initial: true) { _, isGone in
            if isGone { dismiss() }
        }
    }

    private var item: ChoreItem? { chore.stillExists ? home.item(for: chore.id) : nil }
}
