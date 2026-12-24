/// The parts of the editor. Opening it at one of them unfolds that part and scrolls to it.
enum ChoreEditorSection: Hashable, Identifiable {
    /// The top, with everything as it usually opens.
    case essentials
    case room, schedule, length, effort, reminders, owner, steps, lastDone

    var id: Self { self }
}
