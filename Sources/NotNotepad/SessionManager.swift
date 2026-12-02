import AppKit
import NotepadCore
import UniformTypeIdentifiers

/// Keeps every open tab, including unsaved text, in a session file and brings
/// it back on the next launch, the way Windows 11 Notepad does.
final class SessionManager {
    static let shared = SessionManager()

    private let store: SessionStore
    private var pendingSave: DispatchWorkItem?
    /// Set once the final session is written, so windows closing during quit don't overwrite it.
    private var isTerminating = false

    private init() {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        store = SessionStore(directory: support.appendingPathComponent("io.github.gyuwon.notnotepad/Session"))

        let center = NotificationCenter.default
        for name in [NSWindow.willCloseNotification, NSWindow.didBecomeKeyNotification, NSWindow.didEndLiveResizeNotification, NSWindow.didMoveNotification] {
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                self?.scheduleSave()
            }
        }
    }

    // MARK: Saving

    /// Saves shortly after the last change, so a crash loses at most a moment of typing.
    func scheduleSave() {
        guard !isTerminating else { return }
        pendingSave?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.saveNow() }
        pendingSave = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1, execute: work)
    }

    @discardableResult
    func saveNow() -> Bool {
        pendingSave?.cancel()
        pendingSave = nil
        do {
            try store.save(capture().pruned())
            return true
        } catch {
            NSLog("Notepad: could not save session: \(error)")
            return false
        }
    }

    /// Writes the final session before quitting. Returns false when it could not be saved,
    /// in which case the caller should fall back to asking about unsaved documents.
    func saveForTermination() -> Bool {
        guard saveNow() else { return false }
        isTerminating = true
        return true
    }

    private func capture() -> Session {
        var seen = Set<ObjectIdentifier>()
        var windows: [SessionWindow] = []
        // Front-most first; NSApp.windows adds any that aren't ordered in, such as minimized ones.
        for window in NSApp.orderedWindows + NSApp.windows where window.windowController is EditorWindowController {
            guard !seen.contains(ObjectIdentifier(window)) else { continue }
            let group = window.tabbedWindows ?? [window]
            group.forEach { seen.insert(ObjectIdentifier($0)) }

            let tabs = group.compactMap { ($0.windowController?.document as? TextDocument)?.sessionTab }
            guard !tabs.isEmpty else { continue }
            let selected = window.tabGroup?.selectedWindow.flatMap { group.firstIndex(of: $0) } ?? 0
            windows.append(SessionWindow(tabs: tabs, selectedTab: selected, frame: NSStringFromRect(window.frame)))
        }
        return Session(windows: windows)
    }

    // MARK: Restoring

    func loadSession() -> Session? {
        guard let session = store.load()?.pruned(), !session.isEmpty else { return nil }
        return session
    }

    /// Reopens the session's windows and tabs. Returns the number of tabs restored.
    @discardableResult
    func restore(_ session: Session) -> Int {
        var restored = 0
        // Back-most first, so the front-most window ends up in front.
        for state in session.windows.reversed() {
            var windows: [NSWindow] = []
            for tab in state.tabs {
                guard let document = makeDocument(for: tab) else { continue }
                NSDocumentController.shared.addDocument(document)
                document.makeWindowControllers()
                guard let controller = document.windowControllers.first, let window = controller.window else { continue }
                document.editor?.restoreViewState(selection: tab.selection, zoom: tab.zoom)

                if let previous = windows.last {
                    previous.addTabbedWindow(window, ordered: .above)
                } else {
                    if let frame = state.frame {
                        window.setFrame(WindowFrame.fit(NSRectFromString(frame), in: NSScreen.screens.map(\.visibleFrame)), display: false)
                    }
                    // Open as its own window rather than as a tab of an earlier restored window.
                    window.tabbingMode = .disallowed
                    controller.showWindow(nil)
                    window.tabbingMode = .preferred
                }
                windows.append(window)
                restored += 1
            }
            if !windows.isEmpty {
                windows[min(state.selectedTab, windows.count - 1)].makeKeyAndOrderFront(nil)
            }
        }
        return restored
    }

    private func makeDocument(for tab: SessionTab) -> TextDocument? {
        let type = UTType.plainText.identifier
        if let path = tab.path, FileManager.default.fileExists(atPath: path),
           let document = try? TextDocument(contentsOf: URL(fileURLWithPath: path), ofType: type) {
            if let text = tab.unsavedText {
                document.restoreUnsaved(text: text, encoding: tab.encoding, lineEnding: tab.lineEnding)
            }
            return document
        }
        // An untitled tab, or a file that has since disappeared: keep its text as a new document.
        guard let text = tab.unsavedText, let document = try? TextDocument(type: type) else { return nil }
        document.restoreUnsaved(text: text, encoding: tab.encoding, lineEnding: tab.lineEnding)
        return document
    }
}
