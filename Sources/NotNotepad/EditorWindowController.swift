import AppKit
import NotepadCore

final class EditorWindowController: NSWindowController, NSWindowDelegate {
    static let tabbingIdentifier = "NotepadDocument"

    init(document: TextDocument) {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 800, height: 600),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.minSize = NSSize(width: 320, height: 200)
        // Like Windows 11 Notepad, new documents open as tabs.
        window.tabbingMode = .preferred
        window.tabbingIdentifier = Self.tabbingIdentifier
        // SessionManager restores windows and tabs itself.
        window.isRestorable = false

        let editor = EditorViewController(document: document)
        window.contentViewController = editor
        window.setContentSize(NSSize(width: 800, height: 600))
        document.editor = editor

        super.init(window: window)
        shouldCascadeWindows = true
        window.delegate = self
        placeWindow()

        // The close button closes the whole window, as in Windows 11 Notepad.
        // performClose: clicks this button too, so Close Tab (⌘W) uses closeTab: instead.
        if let closeButton = window.standardWindowButton(.closeButton) {
            closeButton.target = self
            closeButton.action = #selector(closeButtonClicked(_:))
        }
    }

    /// Opens where the last window was, a step down and right of any window already there.
    private func placeWindow() {
        guard let window, var frame = Settings.shared.windowFrame else {
            window?.center()
            return
        }
        let screens = NSScreen.screens.map(\.visibleFrame)
        frame = WindowFrame.fit(frame, in: screens)
        let others = NSApp.windows.filter { $0 !== window && $0.isVisible && $0.windowController is EditorWindowController }
        while others.contains(where: { $0.frame.origin == frame.origin }) {
            let next = frame.offsetBy(dx: 22, dy: -22)
            guard WindowFrame.fit(next, in: screens) == next else { break }  // Out of room: overlap.
            frame = next
        }
        window.setFrame(frame, display: false)
    }

    private func rememberFrame() {
        guard let window, window.isVisible, !window.isMiniaturized,
              !window.styleMask.contains(.fullScreen)
        else { return }
        Settings.shared.windowFrame = window.frame
    }

    func windowDidMove(_ notification: Notification) { rememberFrame() }
    func windowDidEndLiveResize(_ notification: Notification) { rememberFrame() }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    /// When this is the last window, put it away without asking: the app hides and keeps
    /// running, with every tab, saved or not, intact, so ⇧⌘Space, the Dock or ⌘Tab brings
    /// it back. Quit (⌘Q) ends the app and keeps the tabs in the session. With other windows
    /// still open, close only the current tab and ask about unsaved changes.
    @objc private func closeButtonClicked(_ sender: Any?) {
        guard let window else { return }
        let group = window.tabbedWindows ?? [window]
        let hasOtherWindows = NSDocumentController.shared.documents.contains { document in
            document.windowControllers.contains { controller in
                controller.window.map { !group.contains($0) } ?? false
            }
        }
        if hasOtherWindows {
            closeTab(sender)
        } else {
            NSApp.hide(sender)
        }
    }

    /// Closes this tab, asking first when it has unsaved changes (File > Close Tab, ⌘W).
    @objc func closeTab(_ sender: Any?) {
        guard let document = document as? NSDocument else {
            window?.close()
            return
        }
        document.canClose(
            withDelegate: self,
            shouldClose: #selector(document(_:shouldClose:contextInfo:)),
            contextInfo: nil
        )
    }

    @objc private func document(_ document: NSDocument, shouldClose: Bool, contextInfo: UnsafeMutableRawPointer?) {
        if shouldClose { document.close() }
    }

    /// Route the text view's undo to the document so edits mark it as changed.
    func windowWillReturnUndoManager(_ window: NSWindow) -> UndoManager? {
        document?.undoManager
    }
}
