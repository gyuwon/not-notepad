import Foundation
import Testing
@testable import NotepadCore

@Suite struct TextDecoderTests {
    @Test func decodesUTF8WithoutBOM() {
        let decoded = TextDecoder.decode(Data("한글 text".utf8))
        #expect(decoded == DecodedText(text: "한글 text", encoding: .utf8))
    }

    @Test func decodesUTF8WithBOM() {
        let decoded = TextDecoder.decode(Data([0xEF, 0xBB, 0xBF]) + Data("abc".utf8))
        #expect(decoded == DecodedText(text: "abc", encoding: .utf8BOM))
    }

    @Test func decodesUTF16LittleEndian() {
        let decoded = TextDecoder.decode(Data([0xFF, 0xFE, 0x41, 0x00, 0x5C, 0xD5]))
        #expect(decoded == DecodedText(text: "A한", encoding: .utf16LE))
    }

    @Test func decodesUTF16BigEndian() {
        let decoded = TextDecoder.decode(Data([0xFE, 0xFF, 0x00, 0x41, 0xD5, 0x5C]))
        #expect(decoded == DecodedText(text: "A한", encoding: .utf16BE))
    }

    @Test func fallsBackToANSIForInvalidUTF8() {
        let decoded = TextDecoder.decode(Data([0x63, 0x61, 0x66, 0xE9]))
        #expect(decoded == DecodedText(text: "café", encoding: .ansi))
    }

    @Test func decodesEmptyDataAsUTF8() {
        #expect(TextDecoder.decode(Data()) == DecodedText(text: "", encoding: .utf8))
    }
}

@Suite struct TextEncodingTests {
    @Test(arguments: TextEncoding.allCases)
    func roundTrips(encoding: TextEncoding) throws {
        let text = "Hello, café"
        let decoded = TextDecoder.decode(try encoding.encode(text))
        #expect(decoded == DecodedText(text: text, encoding: encoding))
    }

    @Test func prefixesByteOrderMark() throws {
        #expect([UInt8](try TextEncoding.utf16LE.encode("A")) == [0xFF, 0xFE, 0x41, 0x00])
        #expect([UInt8](try TextEncoding.utf8BOM.encode("A")) == [0xEF, 0xBB, 0xBF, 0x41])
    }

    @Test func rejectsCharactersANSICannotHold() {
        #expect(throws: TextEncodingError.unencodable(.ansi)) {
            try TextEncoding.ansi.encode("한글")
        }
    }
}

@Suite struct LineEndingTests {
    @Test func detectsFirstLineBreak() {
        #expect(LineEnding.detect(in: "a\r\nb\nc") == .crlf)
        #expect(LineEnding.detect(in: "a\nb\r\n") == .lf)
        #expect(LineEnding.detect(in: "a\rb") == .cr)
        #expect(LineEnding.detect(in: "no breaks") == nil)
    }

    @Test func normalizesMixedBreaksToLF() {
        #expect(LineEnding.normalize("a\r\nb\rc\nd") == "a\nb\nc\nd")
    }

    @Test func appliesStyle() {
        #expect(LineEnding.crlf.apply(to: "a\nb\n") == "a\r\nb\r\n")
        #expect(LineEnding.cr.apply(to: "a\nb") == "a\rb")
        #expect(LineEnding.lf.apply(to: "a\nb") == "a\nb")
    }
}

@Suite struct TextMetricsTests {
    let text = "ab\ncd\n\nefg" as NSString

    @Test func positionAtOffsets() {
        #expect(TextMetrics.position(in: text, at: 0) == TextPosition(line: 1, column: 1))
        #expect(TextMetrics.position(in: text, at: 2) == TextPosition(line: 1, column: 3))
        #expect(TextMetrics.position(in: text, at: 3) == TextPosition(line: 2, column: 1))
        #expect(TextMetrics.position(in: text, at: 7) == TextPosition(line: 4, column: 1))
        #expect(TextMetrics.position(in: text, at: 10) == TextPosition(line: 4, column: 4))
    }

    @Test func positionClampsOutOfRangeOffsets() {
        #expect(TextMetrics.position(in: text, at: 99) == TextPosition(line: 4, column: 4))
        #expect(TextMetrics.position(in: "" as NSString, at: 0) == TextPosition(line: 1, column: 1))
    }

    @Test func positionAcrossChunkBoundary() {
        let long = (String(repeating: "x", count: 20_000) + "\n" + String(repeating: "y", count: 20_000)) as NSString
        #expect(TextMetrics.position(in: long, at: long.length) == TextPosition(line: 2, column: 20_001))
    }

    @Test func offsetOfLine() {
        #expect(TextMetrics.offset(ofLine: 1, in: text) == 0)
        #expect(TextMetrics.offset(ofLine: 2, in: text) == 3)
        #expect(TextMetrics.offset(ofLine: 3, in: text) == 6)
        #expect(TextMetrics.offset(ofLine: 4, in: text) == 7)
        #expect(TextMetrics.offset(ofLine: 5, in: text) == nil)
        #expect(TextMetrics.offset(ofLine: 0, in: text) == nil)
    }
}

@Suite struct NotepadTests {
    @Test func timeDateStampUsesShortTimeThenDate() {
        let date = Date(timeIntervalSince1970: 1_795_964_700) // 2026-11-29 15:05 UTC
        let stamp = TimeDateStamp.string(
            for: date,
            locale: Locale(identifier: "en_US"),
            timeZone: TimeZone(identifier: "UTC")!
        )
        #expect(stamp.replacingOccurrences(of: "\u{202F}", with: " ") == "3:05 PM 11/29/2026")
    }

    @Test func recognizesLogFiles() {
        #expect(LogFile.isLogFile(".LOG"))
        #expect(LogFile.isLogFile(".LOG\nentry"))
        #expect(!LogFile.isLogFile(".log\nentry"))
        #expect(!LogFile.isLogFile(".LOGS\n"))
        #expect(!LogFile.isLogFile(" .LOG"))
    }

    @Test func zoomStaysWithinBounds() {
        #expect(Zoom.zoomedIn(100) == 110)
        #expect(Zoom.zoomedIn(500) == 500)
        #expect(Zoom.zoomedOut(10) == 10)
    }
}
