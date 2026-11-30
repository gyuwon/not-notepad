import AppKit
import NotepadCore

/// Notepad's Font dialog: pick a font, style and size, check the sample, then OK or Cancel.
/// Nothing changes until OK, unlike the macOS font panel.
@MainActor
final class FontDialog: NSObject {
    /// Keeps the open dialog alive while it is shown.
    private static var current: FontDialog?

    private let panel: NSPanel
    private let familyColumn = FontListColumn(title: "Font:", width: 200, matchesPrefix: true)
    private let styleColumn = FontListColumn(title: "Font style:", width: 140, matchesPrefix: true)
    private let sizeColumn = FontListColumn(title: "Size:", width: 64, matchesPrefix: false)
    private let sample = NSTextField(labelWithString: "AaBbYyZz")
    private let okButton = NSButton(title: "OK", target: nil, action: nil)
    /// PostScript names and style names of the selected family's fonts.
    private var members: [(name: String, style: String)] = []

    /// Shows the dialog as a sheet on `window` (or as a modal window without one) and calls
    /// `completion` with the chosen font when OK is pressed.
    static func show(font: NSFont, for window: NSWindow?, completion: @escaping (NSFont) -> Void) {
        guard current == nil else {
            current?.panel.makeKeyAndOrderFront(nil)
            return
        }
        let dialog = FontDialog(font: font)
        current = dialog
        let finish = { (response: NSApplication.ModalResponse) in
            if response == .OK, let font = dialog.selectedFont { completion(font) }
            current = nil
        }
        if let window {
            window.beginSheet(dialog.panel, completionHandler: finish)
        } else {
            dialog.panel.center()
            let response = NSApp.runModal(for: dialog.panel)
            dialog.panel.orderOut(nil)
            finish(response)
        }
    }

    private init(font: NSFont) {
        panel = NSPanel(contentRect: .zero, styleMask: [.titled], backing: .buffered, defer: true)
        super.init()
        panel.title = "Font"
        buildLayout()

        familyColumn.onChange = { [weak self] in self?.familyChanged() }
        styleColumn.onChange = { [weak self] in self?.updateSample() }
        sizeColumn.onChange = { [weak self] in self?.updateSample() }

        let families = NSFontManager.shared.availableFontFamilies
            .filter { !$0.hasPrefix(".") }
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
        familyColumn.setItems(families, select: families.firstIndex(of: font.familyName ?? ""))
        loadStyles(preferring: font.fontName)

        let sizes = FontChoice.standardSizes.map(FontChoice.format(size:))
        let size = FontChoice.format(size: Double(font.pointSize))
        sizeColumn.setItems(sizes, select: sizes.firstIndex(of: size))
        sizeColumn.field.stringValue = size

        updateSample()
        panel.initialFirstResponder = familyColumn.field
    }

    // MARK: Layout

    private func buildLayout() {
        let columns = NSStackView(views: [familyColumn.view, styleColumn.view, sizeColumn.view])
        columns.orientation = .horizontal
        columns.alignment = .top
        columns.spacing = 12

        sample.alignment = .center
        sample.lineBreakMode = .byClipping
        sample.translatesAutoresizingMaskIntoConstraints = false
        let sampleBox = NSBox()
        sampleBox.title = "Sample"
        sampleBox.contentView?.addSubview(sample)
        if let content = sampleBox.contentView {
            NSLayoutConstraint.activate([
                sample.centerXAnchor.constraint(equalTo: content.centerXAnchor),
                sample.centerYAnchor.constraint(equalTo: content.centerYAnchor),
                sample.widthAnchor.constraint(lessThanOrEqualTo: content.widthAnchor, constant: -16),
                sample.heightAnchor.constraint(lessThanOrEqualTo: content.heightAnchor),
            ])
        }
        sampleBox.heightAnchor.constraint(equalToConstant: 90).isActive = true

        okButton.target = self
        okButton.action = #selector(ok(_:))
        okButton.keyEquivalent = "\r"
        let cancelButton = NSButton(title: "Cancel", target: self, action: #selector(cancel(_:)))
        cancelButton.keyEquivalent = "\u{1b}"
        for button in [okButton, cancelButton] {
            button.widthAnchor.constraint(greaterThanOrEqualToConstant: 80).isActive = true
        }
        let buttons = NSStackView(views: [NSView(), cancelButton, okButton])
        buttons.orientation = .horizontal
        buttons.spacing = 12

        let stack = NSStackView(views: [columns, sampleBox, buttons])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 16
        stack.edgeInsets = NSEdgeInsets(top: 20, left: 20, bottom: 20, right: 20)
        for view in [sampleBox, buttons] {
            view.widthAnchor.constraint(equalTo: columns.widthAnchor).isActive = true
        }

        panel.contentView = stack
        panel.setContentSize(stack.fittingSize)
    }

    // MARK: Choosing

    private var selectedFont: NSFont? {
        guard familyColumn.selectedIndex != nil,
              let style = styleColumn.selectedIndex, members.indices.contains(style),
              let size = FontChoice.size(from: sizeColumn.field.stringValue)
        else { return nil }
        return NSFont(name: members[style].name, size: CGFloat(size))
    }

    private func familyChanged() {
        let previousStyle = styleColumn.selectedIndex.flatMap { members.indices.contains($0) ? members[$0].style : nil }
        loadStyles(preferringStyle: previousStyle)
        updateSample()
    }

    /// Fills the style list for the selected family, selecting the font named `fontName`.
    private func loadStyles(preferring fontName: String) {
        loadMembers()
        let index = members.firstIndex { $0.name == fontName }
        styleColumn.setItems(members.map(\.style), select: index ?? defaultStyleIndex)
    }

    /// Fills the style list for the selected family, keeping the style that was selected.
    private func loadStyles(preferringStyle style: String?) {
        loadMembers()
        let index = style.flatMap { style in members.firstIndex { $0.style == style } }
        styleColumn.setItems(members.map(\.style), select: index ?? defaultStyleIndex)
    }

    private func loadMembers() {
        guard let family = familyColumn.selectedIndex.map({ familyColumn.items[$0] }) else {
            members = []
            return
        }
        let available = NSFontManager.shared.availableMembers(ofFontFamily: family) ?? []
        members = available.compactMap { member in
            guard let name = member[0] as? String, let style = member[1] as? String else { return nil }
            return (name, style)
        }
    }

    private var defaultStyleIndex: Int? {
        members.isEmpty ? nil : members.firstIndex { $0.style == "Regular" } ?? 0
    }

    private func updateSample() {
        let font = selectedFont
        okButton.isEnabled = font != nil
        if let font { sample.font = font }
    }

    @objc private func ok(_ sender: Any?) { end(.OK) }

    @objc private func cancel(_ sender: Any?) { end(.cancel) }

    private func end(_ response: NSApplication.ModalResponse) {
        if let parent = panel.sheetParent {
            parent.endSheet(panel, returnCode: response)
        } else {
            NSApp.stopModal(withCode: response)
        }
    }
}

/// One column of the Font dialog: a label, a text field and a list, kept in step.
/// Typing picks the matching row; choosing a row or pressing ↑/↓ fills in the field.
@MainActor
private final class FontListColumn: NSObject, NSTableViewDataSource, NSTableViewDelegate, NSTextFieldDelegate {
    let view: NSStackView
    let field = NSTextField()
    private(set) var items: [String] = []
    var onChange: (() -> Void)?

    private let table = NSTableView()
    private let matchesPrefix: Bool
    private var isSelecting = false

    var selectedIndex: Int? { table.selectedRow >= 0 ? table.selectedRow : nil }

    init(title: String, width: CGFloat, matchesPrefix: Bool) {
        self.matchesPrefix = matchesPrefix

        let label = NSTextField(labelWithString: title)
        let scroll = NSScrollView()
        scroll.documentView = table
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder
        view = NSStackView(views: [label, field, scroll])
        super.init()

        view.orientation = .vertical
        view.alignment = .leading
        view.spacing = 6
        for subview in [field, scroll] {
            subview.widthAnchor.constraint(equalToConstant: width).isActive = true
        }
        scroll.heightAnchor.constraint(equalToConstant: 160).isActive = true

        field.delegate = self
        table.addTableColumn(NSTableColumn(identifier: NSUserInterfaceItemIdentifier("item")))
        table.headerView = nil
        table.style = .plain
        table.rowHeight = 20
        table.dataSource = self
        table.delegate = self
    }

    func setItems(_ items: [String], select index: Int?) {
        self.items = items
        table.reloadData()
        select(index, fillField: true)
    }

    private func select(_ index: Int?, fillField: Bool) {
        isSelecting = true
        defer { isSelecting = false }
        guard let index, items.indices.contains(index) else {
            table.deselectAll(nil)
            return
        }
        table.selectRowIndexes([index], byExtendingSelection: false)
        table.scrollRowToVisible(index)
        if fillField { field.stringValue = items[index] }
    }

    // MARK: List

    func numberOfRows(in tableView: NSTableView) -> Int { items.count }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let identifier = NSUserInterfaceItemIdentifier("cell")
        let cell = tableView.makeView(withIdentifier: identifier, owner: nil) as? NSTextField
            ?? NSTextField(labelWithString: "")
        cell.identifier = identifier
        cell.lineBreakMode = .byTruncatingTail
        cell.stringValue = items[row]
        return cell
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        guard !isSelecting else { return }
        if let index = selectedIndex { field.stringValue = items[index] }
        onChange?()
    }

    // MARK: Field

    func controlTextDidChange(_ notification: Notification) {
        select(FontChoice.index(of: field.stringValue, in: items, prefix: matchesPrefix), fillField: false)
        onChange?()
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        let step: Int
        switch selector {
        case #selector(NSResponder.moveUp(_:)): step = -1
        case #selector(NSResponder.moveDown(_:)): step = 1
        default: return false
        }
        guard !items.isEmpty else { return true }
        select(min(max((selectedIndex ?? -1) + step, 0), items.count - 1), fillField: true)
        textView.selectAll(nil)
        onChange?()
        return true
    }
}
