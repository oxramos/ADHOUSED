import Foundation
import Testing
@testable import ADHOUSEDCore

@Suite("Colors written as hex")
struct HexColorTests {
    @Test("Every usual way of writing a color is understood", arguments: [
        ("#FF8000", "#FF8000"),
        ("ff8000", "#FF8000"),
        ("#F80", "#FF8800"),
        (" #FF8000 ", "#FF8000"),
        ("80FF8000", "#FF8000")
    ])
    func reading(text: String, color: String) {
        #expect(HexColor(text)?.hexString == color)
    }

    @Test("Eight digits start with the opacity")
    func opacity() {
        #expect(HexColor("33FFFFFF")?.alpha == 0.2)
        #expect(HexColor("FFFFFF")?.alpha == 1)
    }

    @Test("Anything else isn't a color", arguments: ["", "#", "#12", "#12345", "#GGGGGG", "FF 80 00", "#123456789"])
    func notAColor(text: String) {
        #expect(HexColor(text) == nil)
    }

    @Test("Channels outside the range are brought back into it")
    func clamping() {
        #expect(HexColor(red: 2, green: -1, blue: 0.5, alpha: 7) == HexColor(red: 1, green: 0, blue: 0.5))
    }

    @Test("Contrast goes from 1 to 21, whichever color comes first")
    func contrast() throws {
        #expect(abs(HexColor.black.contrast(with: .white) - 21) < 0.001)
        #expect(HexColor.white.contrast(with: .white) == 1)
        // The lightest gray that still passes on white.
        let gray = try #require(HexColor("#767676"))
        #expect(abs(gray.contrast(with: .white) - 4.54) < 0.01)
        #expect(gray.contrast(with: .white) == HexColor.white.contrast(with: gray))
    }

    @Test("Mixing goes from one color to the other")
    func mixing() {
        #expect(HexColor.black.mixed(with: .white, amount: 0) == .black)
        #expect(HexColor.black.mixed(with: .white, amount: 1) == .white)
        #expect(HexColor.black.mixed(with: .white, amount: 0.5).hexString == "#808080")
        #expect(HexColor.black.mixed(with: .white, amount: 3) == .white)
    }

    @Test("Text colors change only as much as they need to be readable")
    func readable() throws {
        let yellow = try #require(HexColor("#FFD60A"))
        let onWhite = yellow.readable(on: [.white])
        #expect(yellow.contrast(with: .white) < 2)
        #expect(onWhite.contrast(with: .white) >= 4.5)
        #expect(onWhite.contrast(with: .white) < 7)
        #expect(yellow.readable(on: [.black]) == yellow)
        #expect(yellow.readable(on: []) == yellow)
    }

    @Test("Readable means readable on every surface", arguments: ["#FF0000", "#00AA00", "#3366FF", "#808080", "#FFD60A"])
    func readableEverywhere(text: String) throws {
        let color = try #require(HexColor(text))
        let light = ["#FFFFFF", "#F2F2F4", "#E4E4E7"].compactMap { HexColor($0) }
        let dark = ["#09090B", "#141418", "#25282D"].compactMap { HexColor($0) }
        for surfaces in [light, dark] {
            let ink = color.readable(on: surfaces)
            #expect(surfaces.allSatisfy { ink.contrast(with: $0) >= 4.5 })
        }
    }
}
