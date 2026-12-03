import AppKit

/// Builds the menu bar: Notepad's File, Edit, Format, View and Help menus,
/// with macOS shortcuts (Command instead of Ctrl) and Notepad's function keys.
enum MainMenu {
    static let appName = "Not Notepad"

    static func build() -> NSMenu {
        let main = NSMenu()
        for menu in [appMenu(), fileMenu(), editMenu(), formatMenu(), viewMenu(), windowMenu(), helpMenu()] {
            let item = NSMenuItem(title: menu.title, action: nil, keyEquivalent: "")
            item.submenu = menu
            main.addItem(item)
        }
        return main
    }

    private static func appMenu() -> NSMenu {
        let menu = NSMenu(title: appName)
        menu.addItem(item("About \(appName)", #selector(NSApplication.orderFrontStandardAboutPanel(_:)), ""))
        menu.addItem(item("Check for Updates…", #selector(AppDelegate.checkForUpdates(_:)), ""))
        menu.addItem(.separator())
        menu.addItem(item("Open at Login", #selector(AppDelegate.toggleOpenAtLogin(_:)), ""))
        menu.addItem(.separator())
        let services = NSMenu(title: "Services")
        NSApp.servicesMenu = services
        menu.addItem(submenu(services))
        menu.addItem(.separator())
        menu.addItem(item("Hide \(appName)", #selector(NSApplication.hide(_:)), "h"))
        menu.addItem(item("Hide Others", #selector(NSApplication.hideOtherApplications(_:)), "h", [.command, .option]))
        menu.addItem(item("Show All", #selector(NSApplication.unhideAllApplications(_:)), ""))
        menu.addItem(.separator())
        menu.addItem(item("Quit \(appName)", #selector(NSApplication.terminate(_:)), "q"))
        return menu
    }

    private static func fileMenu() -> NSMenu {
        let menu = NSMenu(title: "File")
        menu.addItem(item("New Tab", #selector(NSDocumentController.newDocument(_:)), "n"))
        menu.addItem(item("New Window", #selector(AppDelegate.newWindow(_:)), "n", [.command, .shift]))
        menu.addItem(item("Open…", #selector(NSDocumentController.openDocument(_:)), "o"))
        // AppKit fills in the submenu that contains clearRecentDocuments:.
        let recent = NSMenu(title: "Open Recent")
        recent.addItem(item("Clear Menu", #selector(NSDocumentController.clearRecentDocuments(_:)), ""))
        menu.addItem(submenu(recent))
        menu.addItem(.separator())
        menu.addItem(item("Save", #selector(NSDocument.save(_:)), "s"))
        menu.addItem(item("Save As…", #selector(NSDocument.saveAs(_:)), "s", [.command, .shift]))
        menu.addItem(.separator())
        menu.addItem(item("Page Setup…", #selector(NSDocument.runPageLayout(_:)), "p", [.command, .shift]))
        menu.addItem(item("Print…", #selector(NSDocument.printDocument(_:)), "p"))
        menu.addItem(.separator())
        menu.addItem(item("Close Tab", #selector(EditorWindowController.closeTab(_:)), "w"))
        return menu
    }

    private static func editMenu() -> NSMenu {
        let menu = NSMenu(title: "Edit")
        menu.addItem(item("Undo", Selector(("undo:")), "z"))
        menu.addItem(item("Redo", Selector(("redo:")), "z", [.command, .shift]))
        menu.addItem(.separator())
        menu.addItem(item("Cut", #selector(NSText.cut(_:)), "x"))
        menu.addItem(item("Copy", #selector(NSText.copy(_:)), "c"))
        menu.addItem(item("Paste", #selector(NSText.paste(_:)), "v"))
        menu.addItem(item("Delete", #selector(NSText.delete(_:)), ""))
        menu.addItem(.separator())
        menu.addItem(finder("Find…", .showFindInterface, "f"))
        menu.addItem(finder("Find Next", .nextMatch, "g"))
        menu.addItem(finder("Find Previous", .previousMatch, "g", [.command, .shift]))
        menu.addItem(hidden(finder("Find Next", .nextMatch, functionKey(NSF3FunctionKey), [])))
        menu.addItem(hidden(finder("Find Previous", .previousMatch, functionKey(NSF3FunctionKey), [.shift])))
        menu.addItem(finder("Replace…", .showReplaceInterface, "f", [.command, .option]))
        menu.addItem(finder("Use Selection for Find", .setSearchString, "e"))
        menu.addItem(item("Go To…", #selector(EditorViewController.goToLine(_:)), "l"))
        menu.addItem(.separator())
        menu.addItem(item("Select All", #selector(NSText.selectAll(_:)), "a"))
        menu.addItem(item("Time/Date", #selector(EditorViewController.insertTimeDate(_:)), functionKey(NSF5FunctionKey), []))
        return menu
    }

    private static func formatMenu() -> NSMenu {
        let menu = NSMenu(title: "Format")
        menu.addItem(item("Word Wrap", #selector(AppDelegate.toggleWordWrap(_:)), ""))
        menu.addItem(item("Font…", #selector(AppDelegate.chooseFont(_:)), "t"))
        return menu
    }

    private static func viewMenu() -> NSMenu {
        let menu = NSMenu(title: "View")
        let zoom = NSMenu(title: "Zoom")
        zoom.addItem(item("Zoom In", #selector(EditorViewController.zoomIn(_:)), "+"))
        zoom.addItem(hidden(item("Zoom In", #selector(EditorViewController.zoomIn(_:)), "=")))
        zoom.addItem(item("Zoom Out", #selector(EditorViewController.zoomOut(_:)), "-"))
        zoom.addItem(item("Restore Default Zoom", #selector(EditorViewController.restoreDefaultZoom(_:)), "0"))
        menu.addItem(submenu(zoom))
        menu.addItem(item("Status Bar", #selector(AppDelegate.toggleStatusBar(_:)), ""))
        menu.addItem(.separator())
        menu.addItem(item("Enter Full Screen", #selector(NSWindow.toggleFullScreen(_:)), "f", [.command, .control]))
        return menu
    }

    private static func windowMenu() -> NSMenu {
        let menu = NSMenu(title: "Window")
        menu.addItem(item("Minimize", #selector(NSWindow.performMiniaturize(_:)), "m"))
        menu.addItem(item("Zoom", #selector(NSWindow.performZoom(_:)), ""))
        menu.addItem(.separator())
        menu.addItem(item("Bring All to Front", #selector(NSApplication.arrangeInFront(_:)), ""))
        NSApp.windowsMenu = menu
        return menu
    }

    private static func helpMenu() -> NSMenu {
        let menu = NSMenu(title: "Help")
        menu.addItem(item("About \(appName)", #selector(NSApplication.orderFrontStandardAboutPanel(_:)), ""))
        NSApp.helpMenu = menu
        return menu
    }

    // MARK: Helpers

    private static func item(
        _ title: String,
        _ action: Selector,
        _ key: String,
        _ modifiers: NSEvent.ModifierFlags = .command
    ) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.keyEquivalentModifierMask = modifiers
        return item
    }

    private static func finder(
        _ title: String,
        _ action: NSTextFinder.Action,
        _ key: String,
        _ modifiers: NSEvent.ModifierFlags = .command
    ) -> NSMenuItem {
        let item = item(title, #selector(NSResponder.performTextFinderAction(_:)), key, modifiers)
        item.tag = action.rawValue
        return item
    }

    /// A menu item that is not shown but still answers its shortcut (e.g. F3 for Find Next).
    private static func hidden(_ item: NSMenuItem) -> NSMenuItem {
        item.isHidden = true
        item.allowsKeyEquivalentWhenHidden = true
        return item
    }

    private static func submenu(_ menu: NSMenu) -> NSMenuItem {
        let item = NSMenuItem(title: menu.title, action: nil, keyEquivalent: "")
        item.submenu = menu
        return item
    }

    private static func functionKey(_ key: Int) -> String {
        String(Character(UnicodeScalar(UInt16(key))!))
    }
}
