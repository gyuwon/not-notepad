import Foundation

public struct TextPosition: Equatable, Sendable {
    public let line: Int
    public let column: Int

    public init(line: Int, column: Int) {
        self.line = line
        self.column = column
    }
}

/// Line and column arithmetic over LF-normalized text, in UTF-16 units like NSTextView.
public enum TextMetrics {
    private static let newline: unichar = 0x0A
    private static let chunkSize = 16 * 1024

    /// The 1-based line and column of a UTF-16 offset.
    public static func position(in text: NSString, at offset: Int) -> TextPosition {
        let target = min(max(offset, 0), text.length)
        var line = 1
        var lineStart = 0
        scan(text, upTo: target) { index in
            line += 1
            lineStart = index + 1
            return true
        }
        return TextPosition(line: line, column: target - lineStart + 1)
    }

    /// The UTF-16 offset where a 1-based line starts, or nil when the text has fewer lines.
    public static func offset(ofLine line: Int, in text: NSString) -> Int? {
        guard line >= 1 else { return nil }
        if line == 1 { return 0 }
        var current = 1
        var start: Int?
        scan(text, upTo: text.length) { index in
            current += 1
            guard current == line else { return true }
            start = index + 1
            return false
        }
        return start
    }

    /// Calls `body` with the index of each newline before `end` until it returns false.
    private static func scan(_ text: NSString, upTo end: Int, _ body: (Int) -> Bool) {
        var buffer = [unichar](repeating: 0, count: chunkSize)
        var location = 0
        while location < end {
            let length = min(chunkSize, end - location)
            buffer.withUnsafeMutableBufferPointer { pointer in
                text.getCharacters(pointer.baseAddress!, range: NSRange(location: location, length: length))
            }
            for index in 0..<length where buffer[index] == newline {
                if !body(location + index) { return }
            }
            location += length
        }
    }
}
