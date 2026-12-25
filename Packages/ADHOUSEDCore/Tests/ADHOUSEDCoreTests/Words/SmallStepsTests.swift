import Testing
@testable import ADHOUSEDCore

@Suite("Asking for small steps")
struct SmallStepsTests {
    private let shower = SmallStepsRequest(chore: "Clean the shower", room: .bathroom)

    @Test("A chore is named together with its room")
    func asksForTheWholeChore() {
        #expect(shower.prompt == """
            Break this chore into three to five small steps: Clean the shower
            The room: \(RoomCategory.bathroom.title)
            """)
    }

    @Test("A room that says nothing about the chore is left out")
    func leavesOutARoomThatSaysNothing() {
        let request = SmallStepsRequest(chore: "Sort the mail", room: .general)
        #expect(request.prompt == "Break this chore into three to five small steps: Sort the mail")
    }

    @Test("Steps carry on from a first step that is already there")
    func carriesOnFromAFirstStep() {
        var request = shower
        request.firstStep = "Get the sponge"
        #expect(request.prompt.contains("already decided: Get the sponge"))
    }

    @Test("One step can be broken down by itself, into three at most")
    func asksForOneStepThatIsTooBig() {
        var request = shower
        request.stepTooBig = "Scrub the tiles"
        #expect(request.prompt.contains("The step: Scrub the tiles"))
        #expect(request.tidied(["Wet them", "Scrub one row", "Do the rest", "Rinse"]).count == 3)
    }

    @Test("Numbers, bullets, full stops and repeats are taken out of the answer")
    func tidiesTheAnswer() {
        let answer = ["1. get the sponge.", "  - Wet the walls ", "", "wet the walls", "Rinse"]
        #expect(shower.tidied(answer) == ["Get the sponge", "Wet the walls", "Rinse"])
    }

    @Test("The first step that was there already is not repeated")
    func leavesOutTheFirstStepThatWasThereAlready() {
        var request = shower
        request.firstStep = "Get the sponge"
        #expect(request.tidied(["Get the sponge.", "Wet the walls"]) == ["Wet the walls"])
    }

    @Test("The list stays short, whatever the answer")
    func keepsTheListShort() {
        #expect(shower.tidied((1...9).map { "Step \($0) of it" }).count == 5)
    }
}
