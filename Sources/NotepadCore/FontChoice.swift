import Foundation

/// The text-plus-list fields of Notepad's Font dialog.
public enum FontChoice {
    /// Font sizes offered in the Size list, as in Windows Notepad.
    public static let standardSizes: [Double] = [8, 9, 10, 11, 12, 14, 16, 18, 20, 22, 24, 26, 28, 36, 48, 72]
    public static let sizeRange: ClosedRange<Double> = 1...1638

    /// Parses a typed font size; nil when it is not a number in `sizeRange`.
    public static func size(from text: String) -> Double? {
        guard let size = Double(text.trimmingCharacters(in: .whitespaces)),
              sizeRange.contains(size)
        else { return nil }
        return size
    }

    /// Formats a size the way it is typed: "12", or "10.5".
    public static func format(size: Double) -> String {
        size.rounded() == size ? String(Int(size)) : String(size)
    }

    /// The list row that typed text picks: an exact match ignoring case, or with `prefix`,
    /// the first item that starts with the text.
    public static func index(of text: String, in items: [String], prefix: Bool) -> Int? {
        let typed = text.trimmingCharacters(in: .whitespaces)
        guard !typed.isEmpty else { return nil }
        if let exact = items.firstIndex(where: { $0.caseInsensitiveCompare(typed) == .orderedSame }) {
            return exact
        }
        guard prefix else { return nil }
        return items.firstIndex { $0.range(of: typed, options: [.caseInsensitive, .anchored]) != nil }
    }
}
