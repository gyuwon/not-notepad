import AppKit
import Carbon.HIToolbox
import NotepadCore
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuItemValidation {
    /// The previous session, read at launch and restored once launching finishes.
    private var pendingSession: Session?
    /// ⇧⌘J from any app brings Not Notepad to the front, or hides it if it is already there.
    private var showHideHotKey: GlobalHotKey?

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
        Updater.shared.start()
        showHideHotKey = GlobalHotKey(keyCode: kVK_ANSI_J, modifiers: shiftKey | cmdKey) { [weak self] in
            self?.toggleFrontmost()
        }
        // Started at login, stay in the background until the shortcut or the Dock brings the app up.
        if launchedAsLoginItem {
            NSApp.hide(nil)
        } else {
            NSApp.activate()
            DispatchQueue.main.async { self.askToOpenAtLoginOnce() }
        }
    }

    /// The shortcut only works while the app runs, so offer, once, to open it at login.
    private func askToOpenAtLoginOnce() {
        guard !Settings.shared.askedToOpenAtLogin else { return }
        Settings.shared.askedToOpenAtLogin = true
        guard SMAppService.mainApp.status != .enabled else { return }

        let alert = NSAlert()
        alert.messageText = "Open Not Notepad when you log in?"
        alert.informativeText = "Then ⇧⌘J brings it up from any app at any time. You can change this later with Open at Login in the \(MainMenu.appName) menu."
        alert.addButton(withTitle: "Open at Login")
        alert.addButton(withTitle: "Not Now")
        let handle: (NSApplication.ModalResponse) -> Void = { [weak self] response in
            if response == .alertFirstButtonReturn { self?.toggleOpenAtLogin(nil) }
        }
        if let window = NSApp.keyWindow {
            alert.beginSheetModal(for: window, completionHandler: handle)
        } else {
            handle(alert.runModal())
        }
    }

    private var launchedAsLoginItem: Bool {
        guard let event = NSAppleEventManager.shared().currentAppleEvent else { return false }
        return event.eventID == kAEOpenApplication
            && event.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
    }

    // MARK: Show and hide

    /// Hides the app when it is in front; otherwise brings its window forward,
    /// opening a new tab if every window has been closed.
    private func toggleFrontmost() {
        if NSApp.isActive, !NSApp.isHidden, NSApp.keyWindow != nil {
            NSApp.hide(nil)
            return
        }
        NSApp.unhide(nil)
        let windows = NSApp.orderedWindows.filter { $0.windowController?.document != nil }
        if let window = windows.first(where: \.isVisible) ?? windows.first {
            if window.isMiniaturized { window.deminiaturize(nil) }
            window.makeKeyAndOrderFront(nil)
        } else {
            NSDocumentController.shared.newDocument(nil)
        }
        // NSApp.activate() is cooperative since macOS 14: it fails unless the app in
        // front gives way, and some (Microsoft Edge, for one) do not. Opening the app
        // through Launch Services, as the Dock and Finder do, always brings it forward.
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration)
    }

    // MARK: App menu

    @MainActor @objc func checkForUpdates(_ sender: Any?) {
        Updater.shared.check(userInitiated: true)
    }

    @objc func toggleOpenAtLogin(_ sender: Any?) {
        let service = SMAppService.mainApp
        do {
            if service.status == .enabled {
                try service.unregister()
            } else {
                try service.register()
            }
        } catch {
            NSApp.presentError(error)
        }
        // macOS may ask the user to allow the login item first.
        if service.status == .requiresApproval {
            SMAppService.openSystemSettingsLoginItems()
        }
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

    @MainActor @objc func chooseFont(_ sender: Any?) {
        FontDialog.show(font: Settings.shared.font, for: NSApp.keyWindow) { font in
            Settings.shared.font = font
        }
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        switch menuItem.action {
        case #selector(toggleWordWrap(_:)):
            menuItem.state = Settings.shared.wordWrap ? .on : .off
        case #selector(toggleStatusBar(_:)):
            menuItem.state = Settings.shared.showStatusBar ? .on : .off
        case #selector(toggleOpenAtLogin(_:)):
            menuItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
        default:
            break
        }
        return true
    }
}
