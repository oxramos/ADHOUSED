import Foundation
import Testing
@testable import ADHOUSEDCore

@Suite("Bold word starts")
struct SalientTextTests {
    private func boldParts(of text: AttributedString) -> [String] {
        text.runs[\.inlinePresentationIntent].compactMap { intent, range in
            intent == .stronglyEmphasized ? String(text[range].characters) : nil
        }
    }

    @Test("Every word starts in bold", arguments: [
        ("Wash bedsheets today!", ["Wa", "beds", "tod"]),
        ("Dust  (quick) & 2 more", ["Du", "(qui", "2", "mo"]),
        ("Käse", ["Kä"]),
        ("!?", [])
    ])
    func wordStarts(text: String, bold: [String]) {
        let formatted = SalientTextFormatter.format(text, bionicEnabled: true)
        #expect(String(formatted.characters) == text)
        #expect(boldParts(of: formatted) == bold)
    }

    @Test("Turned off, or without any text, nothing is bold")
    func off() {
        let plain = SalientTextFormatter.format("Wash bedsheets", bionicEnabled: false)
        #expect(String(plain.characters) == "Wash bedsheets")
        #expect(boldParts(of: plain).isEmpty)
        #expect(SalientTextFormatter.format("", bionicEnabled: true).characters.isEmpty)
    }
}
