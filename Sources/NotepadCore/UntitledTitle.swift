import Foundation

/// The temporary tab title of an unsaved document: its first line, as in Windows 11 Notepad.
public enum UntitledTitle {
    /// Returns the trimmed first line of `text`, shortened to `maxLength` characters with an
    /// ellipsis, or nil when that line is blank.
    public static func title(for text: NSString, maxLength: Int = 50) -> String? {
        // Only the start matters, so a huge one-line file is not scanned to its end.
        let head = text.substring(to: min(text.length, maxLength * 4))
        let firstLine = head.prefix { !$0.isNewline }
        let trimmed = firstLine.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        guard trimmed.count > maxLength else { return trimmed }
        return trimmed.prefix(maxLength).trimmingCharacters(in: .whitespaces) + "…"
    }
}
