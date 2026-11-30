import Testing
@testable import NotepadCore

@Suite struct FontChoiceTests {
    @Test func parsesSizes() {
        #expect(FontChoice.size(from: "12") == 12)
        #expect(FontChoice.size(from: " 10.5 ") == 10.5)
        #expect(FontChoice.size(from: "") == nil)
        #expect(FontChoice.size(from: "abc") == nil)
        #expect(FontChoice.size(from: "0") == nil)
        #expect(FontChoice.size(from: "2000") == nil)
    }

    @Test func formatsSizes() {
        #expect(FontChoice.format(size: 12) == "12")
        #expect(FontChoice.format(size: 10.5) == "10.5")
    }

    @Test func matchesExactlyBeforePrefix() {
        let items = ["Menlo", "Monaco", "Mono", "Mona Lisa"]
        #expect(FontChoice.index(of: "mono", in: items, prefix: true) == 2)
        #expect(FontChoice.index(of: "mon", in: items, prefix: true) == 1)
        #expect(FontChoice.index(of: "x", in: items, prefix: true) == nil)
        #expect(FontChoice.index(of: "  ", in: items, prefix: true) == nil)
    }

    @Test func sizeListNeedsExactMatch() {
        let sizes = FontChoice.standardSizes.map(FontChoice.format(size:))
        #expect(FontChoice.index(of: "1", in: sizes, prefix: false) == nil)
        #expect(FontChoice.index(of: "14", in: sizes, prefix: false) == 5)
    }
}
