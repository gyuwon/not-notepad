import Foundation

/// Line ending styles shown in the status bar. The editor always works with `\n`
/// internally; the document's style is applied again when saving.
public enum LineEnding: String, CaseIterable, Codable, Sendable {
    case crlf
    case lf
    case cr

    public var displayName: String {
        switch self {
        case .crlf: "Windows (CRLF)"
        case .lf: "Unix (LF)"
        case .cr: "Macintosh (CR)"
        }
    }

    public var sequence: String {
        switch self {
        case .crlf: "\r\n"
        case .lf: "\n"
        case .cr: "\r"
        }
    }

    /// The style of the first line break in the text, or nil when it has none.
    public static func detect(in text: String) -> LineEnding? {
        var iterator = text.utf8.makeIterator()
        while let byte = iterator.next() {
            switch byte {
            case 0x0A:
                return .lf
            case 0x0D:
                return iterator.next() == 0x0A ? .crlf : .cr
            default:
                continue
            }
        }
        return nil
    }

    /// Converts every CRLF and CR to LF.
    public static func normalize(_ text: String) -> String {
        text.replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
    }

    /// Converts LF-normalized text to this style.
    public func apply(to normalized: String) -> String {
        self == .lf ? normalized : normalized.replacingOccurrences(of: "\n", with: sequence)
    }
}
