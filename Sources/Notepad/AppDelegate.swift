import AppKit
import NotepadCore

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuItemValidation, NSFontChanging {
    /// The previous session, read at launch and restored once launching finishes.
    private var pendingSession: Session?

    func applicationWillFinishLaunching(_ notification: Notification) {
        // The first NSDocumentController created becomes the shared one.
        _ = DocumentController()
        NSApp.mainMenu = MainMenu.build()
        pendingSession = SessionManager.shared.loadSession()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        if let session = pendingSession {
            pendingSession = nil
            let restored = SessionManager.shared.restore(session)
            if restored == 0, NSDocumentController.shared.documents.isEmpty {
                NSDocumentController.shared.newDocument(nil)
            }
        }
        NSApp.activate()
    }

    /// Skip the blank document when a session is being restored or tabs are already open.
    func applicationShouldOpenUntitledFile(_ sender: NSApplication) -> Bool {
        pendingSession == nil && NSDocumentController.shared.documents.isEmpty
    }

    // MARK: File

    /// Opens a new untitled document in its own window instead of a tab.
    @objc func newWindow(_ sender: Any?) {
        let controller = NSDocumentController.shared
        guard let type = controller.defaultType,
              let document = try? controller.makeUntitledDocument(ofType: type)
        else { return }
        controller.addDocument(document)
        document.makeWindowControllers()
        for windowController in document.windowControllers {
            windowController.window?.tabbingMode = .disallowed
            windowController.showWindow(nil)
            windowController.window?.tabbingMode = .preferred
        }
    }

    // MARK: Format and View

    @objc func toggleWordWrap(_ sender: Any?) {
        Settings.shared.wordWrap.toggle()
    }

    @objc func toggleStatusBar(_ sender: Any?) {
        Settings.shared.showStatusBar.toggle()
    }

    @objc func chooseFont(_ sender: Any?) {
        let fontManager = NSFontManager.shared
        fontManager.target = self
        fontManager.setSelectedFont(Settings.shared.font, isMultiple: false)
        fontManager.orderFrontFontPanel(sender)
    }

    func changeFont(_ sender: NSFontManager?) {
        let fontManager = sender ?? .shared
        Settings.shared.font = fontManager.convert(Settings.shared.font)
    }

    func validModesForFontPanel(_ fontPanel: NSFontPanel) -> NSFontPanel.ModeMask {
        [.collection, .face, .size]
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        switch menuItem.action {
        case #selector(toggleWordWrap(_:)):
            menuItem.state = Settings.shared.wordWrap ? .on : .off
        case #selector(toggleStatusBar(_:)):
            menuItem.state = Settings.shared.showStatusBar ? .on : .off
        default:
            break
        }
        return true
    }
}
