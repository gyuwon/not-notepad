import Foundation

/// Encodings Notepad can read and write, matching the choices Windows Notepad offers.
public enum TextEncoding: String, CaseIterable, Codable, Sendable {
    case utf8
    case utf8BOM
    case utf16LE
    case utf16BE
    case ansi

    public var displayName: String {
        switch self {
        case .utf8: "UTF-8"
        case .utf8BOM: "UTF-8 with BOM"
        case .utf16LE: "UTF-16 LE"
        case .utf16BE: "UTF-16 BE"
        case .ansi: "ANSI"
        }
    }

    var byteOrderMark: [UInt8] {
        switch self {
        case .utf8BOM: [0xEF, 0xBB, 0xBF]
        case .utf16LE: [0xFF, 0xFE]
        case .utf16BE: [0xFE, 0xFF]
        case .utf8, .ansi: []
        }
    }

    var stringEncoding: String.Encoding {
        switch self {
        case .utf8, .utf8BOM: .utf8
        case .utf16LE: .utf16LittleEndian
        case .utf16BE: .utf16BigEndian
        case .ansi: .windowsCP1252
        }
    }

    /// Encodes text, prefixing the byte order mark when the encoding has one.
    public func encode(_ text: String) throws -> Data {
        guard let body = text.data(using: stringEncoding, allowLossyConversion: false) else {
            throw TextEncodingError.unencodable(self)
        }
        return Data(byteOrderMark) + body
    }
}

public enum TextEncodingError: LocalizedError, Equatable {
    case unencodable(TextEncoding)

    public var errorDescription: String? {
        switch self {
        case .unencodable(let encoding):
            "This file contains characters that can't be saved in \(encoding.displayName) encoding."
        }
    }

    public var recoverySuggestion: String? {
        "Choose a Unicode encoding such as UTF-8 in the status bar, then save again."
    }
}

public struct DecodedText: Equatable, Sendable {
    public let text: String
    public let encoding: TextEncoding
}

public enum TextDecoder {
    /// Decodes file contents, detecting the encoding from the byte order mark first,
    /// then trying UTF-8, and falling back to ANSI (Windows-1252) like Windows Notepad.
    public static func decode(_ data: Data) -> DecodedText {
        let bytes = [UInt8](data.prefix(3))
        for encoding in [TextEncoding.utf8BOM, .utf16LE, .utf16BE] {
            let bom = encoding.byteOrderMark
            guard bytes.starts(with: bom) else { continue }
            let body = Data(data.dropFirst(bom.count))
            if let text = String(data: body, encoding: encoding.stringEncoding) {
                return DecodedText(text: text, encoding: encoding)
            }
        }
        if let text = String(data: data, encoding: .utf8) {
            return DecodedText(text: text, encoding: .utf8)
        }
        let text = String(data: data, encoding: .windowsCP1252)
            ?? String(data: data, encoding: .isoLatin1)
            ?? String(decoding: data, as: UTF8.self)
        return DecodedText(text: text, encoding: .ansi)
    }
}
