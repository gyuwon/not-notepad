import Foundation
import Testing
@testable import NotepadCore

@Suite struct UntitledTitleTests {
    @Test func usesFirstLine() {
        #expect(UntitledTitle.title(for: "Shopping list\nmilk\neggs") == "Shopping list")
    }

    @Test func trimsSurroundingSpaces() {
        #expect(UntitledTitle.title(for: "  \tHello  \r\nworld") == "Hello")
    }

    @Test func blankFirstLineHasNoTitle() {
        #expect(UntitledTitle.title(for: "") == nil)
        #expect(UntitledTitle.title(for: "   \nsecond line") == nil)
    }

    @Test func shortensLongLines() {
        let text = String(repeating: "a", count: 60) as NSString
        #expect(UntitledTitle.title(for: text, maxLength: 10) == String(repeating: "a", count: 10) + "…")
    }

    @Test func keepsComposedCharactersWhole() {
        #expect(UntitledTitle.title(for: "한글 제목👍🏽 끝", maxLength: 6) == "한글 제목👍🏽…")
    }
}
