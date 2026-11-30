import Foundation

/// One tab as it was when the session was saved.
public struct SessionTab: Codable, Equatable, Sendable {
    /// The file the tab shows, or nil for an untitled tab.
    public var path: String?
    /// The text when it differs from the file on disk (always set for untitled tabs).
    public var unsavedText: String?
    public var encoding: TextEncoding
    public var lineEnding: LineEnding
    /// Caret position as a UTF-16 offset.
    public var selection: Int
    public var zoom: Int

    public init(
        path: String?,
        unsavedText: String?,
        encoding: TextEncoding,
        lineEnding: LineEnding,
        selection: Int = 0,
        zoom: Int = Zoom.standard
    ) {
        self.path = path
        self.unsavedText = unsavedText
        self.encoding = encoding
        self.lineEnding = lineEnding
        self.selection = selection
        self.zoom = zoom
    }

    /// An untitled tab nobody typed in is not worth restoring.
    public var isEmptyUntitled: Bool {
        path == nil && (unsavedText ?? "").isEmpty
    }
}

/// One window and its tabs, in tab bar order.
public struct SessionWindow: Codable, Equatable, Sendable {
    public var tabs: [SessionTab]
    public var selectedTab: Int
    /// The window frame as written by NSStringFromRect.
    public var frame: String?

    public init(tabs: [SessionTab], selectedTab: Int = 0, frame: String? = nil) {
        self.tabs = tabs
        self.selectedTab = selectedTab
        self.frame = frame
    }
}

/// The open windows and tabs, restored on the next launch like Windows 11 Notepad.
public struct Session: Codable, Equatable, Sendable {
    public static let currentVersion = 1

    public var version: Int
    /// Front-most window first.
    public var windows: [SessionWindow]

    public init(windows: [SessionWindow]) {
        self.version = Self.currentVersion
        self.windows = windows
    }

    public var isEmpty: Bool { windows.isEmpty }

    /// Drops empty untitled tabs and windows left without tabs, keeping each
    /// window's selection on the same tab when it survives.
    public func pruned() -> Session {
        Session(windows: windows.compactMap { window in
            let kept = window.tabs.indices.filter { !window.tabs[$0].isEmptyUntitled }
            guard !kept.isEmpty else { return nil }
            let selected = kept.firstIndex(of: window.selectedTab)
                ?? kept.lastIndex(where: { $0 < window.selectedTab })
                ?? 0
            return SessionWindow(tabs: kept.map { window.tabs[$0] }, selectedTab: selected, frame: window.frame)
        })
    }
}

/// Reads and writes the session file.
public struct SessionStore: Sendable {
    public let fileURL: URL

    public init(directory: URL) {
        fileURL = directory.appendingPathComponent("session.json")
    }

    /// The saved session, or nil when there is none or it can't be read.
    public func load() -> Session? {
        guard let data = try? Data(contentsOf: fileURL),
              let session = try? JSONDecoder().decode(Session.self, from: data),
              session.version == Session.currentVersion
        else { return nil }
        return session
    }

    /// Writes the session atomically; an empty session removes the file.
    public func save(_ session: Session) throws {
        guard !session.isEmpty else {
            try? FileManager.default.removeItem(at: fileURL)
            return
        }
        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        try encoder.encode(session).write(to: fileURL, options: .atomic)
    }
}
