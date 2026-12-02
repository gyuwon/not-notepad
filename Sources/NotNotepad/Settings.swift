import AppKit

/// App-wide preferences that Windows Notepad remembers between sessions.
final class Settings {
    static let shared = Settings()
    static let didChange = Notification.Name("NotepadSettingsDidChange")

    private enum Key {
        static let fontName = "FontName"
        static let fontSize = "FontSize"
        static let wordWrap = "WordWrap"
        static let showStatusBar = "ShowStatusBar"
        static let windowFrame = "WindowFrame"
        static let askedToOpenAtLogin = "AskedToOpenAtLogin"
    }

    private let defaults = UserDefaults.standard

    static var defaultFont: NSFont {
        NSFont(name: "Menlo", size: 13) ?? .monospacedSystemFont(ofSize: 13, weight: .regular)
    }

    var font: NSFont {
        get {
            guard let name = defaults.string(forKey: Key.fontName),
                  let font = NSFont(name: name, size: CGFloat(defaults.double(forKey: Key.fontSize)))
            else { return Self.defaultFont }
            return font
        }
        set {
            defaults.set(newValue.fontName, forKey: Key.fontName)
            defaults.set(Double(newValue.pointSize), forKey: Key.fontSize)
            notify()
        }
    }

    var wordWrap: Bool {
        get { defaults.object(forKey: Key.wordWrap) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Key.wordWrap); notify() }
    }

    var showStatusBar: Bool {
        get { defaults.object(forKey: Key.showStatusBar) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Key.showStatusBar); notify() }
    }

    /// Where the last window was moved or resized to; new windows open there, as in Windows Notepad.
    /// Nothing observes it, so it does not post didChange.
    var windowFrame: NSRect? {
        get { defaults.string(forKey: Key.windowFrame).map(NSRectFromString) }
        set { defaults.set(newValue.map(NSStringFromRect), forKey: Key.windowFrame) }
    }

    /// Whether the first-launch question about opening at login has been asked, so it is asked once.
    var askedToOpenAtLogin: Bool {
        get { defaults.bool(forKey: Key.askedToOpenAtLogin) }
        set { defaults.set(newValue, forKey: Key.askedToOpenAtLogin) }
    }

    private func notify() {
        NotificationCenter.default.post(name: Self.didChange, object: self)
    }
}
