import AppKit
import NotepadCore

/// A text view that turns Command-scroll into zoom, like Ctrl+wheel in Notepad.
final class EditorTextView: NSTextView {
    var onZoomStep: ((Int) -> Void)?
    /// Called with the files dropped on the text view, which open instead of being inserted.
    var onDropFiles: (([URL]) -> Void)?
    private var pendingZoomDelta: CGFloat = 0

    override func scrollWheel(with event: NSEvent) {
        guard event.modifierFlags.contains(.command) else {
            super.scrollWheel(with: event)
            return
        }
        pendingZoomDelta += event.scrollingDeltaY
        let threshold: CGFloat = event.hasPreciseScrollingDeltas ? 24 : 1
        if abs(pendingZoomDelta) >= threshold {
            onZoomStep?(pendingZoomDelta > 0 ? 1 : -1)
            pendingZoomDelta = 0
        }
    }

    // MARK: Dropping files

    override var acceptableDragTypes: [NSPasteboard.PasteboardType] {
        super.acceptableDragTypes + [.fileURL]
    }

    /// Files in a drag; empty for text, web links and other drags, which the text view handles.
    private func droppedFiles(_ sender: NSDraggingInfo) -> [URL] {
        let objects = sender.draggingPasteboard.readObjects(
            forClasses: [NSURL.self],
            options: [.urlReadingFileURLsOnly: true]
        )
        return objects as? [URL] ?? []
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        droppedFiles(sender).isEmpty ? super.draggingEntered(sender) : .copy
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        droppedFiles(sender).isEmpty ? super.draggingUpdated(sender) : .copy
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        let files = droppedFiles(sender)
        guard !files.isEmpty else { return super.performDragOperation(sender) }
        onDropFiles?(files)
        return true
    }

    override func concludeDragOperation(_ sender: NSDraggingInfo?) {
        if let sender, !droppedFiles(sender).isEmpty { return }
        super.concludeDragOperation(sender)
    }
}

final class EditorViewController: NSViewController, NSTextViewDelegate, NSMenuItemValidation {
    private unowned let document: TextDocument
    private let textView: EditorTextView
    private let scrollView = NSScrollView()
    private let statusBar = StatusBarView()
    private var scrollBottomToStatusBar: NSLayoutConstraint!
    private var scrollBottomToView: NSLayoutConstraint!
    private(set) var zoom = Zoom.standard
    private var hasAppeared = false

    /// The current text, LF-normalized.
    var text: String { textView.string }

    /// The first line of the text, used to name an unsaved tab.
    var untitledTitle: String? { UntitledTitle.title(for: textView.textStorage?.string as NSString? ?? "") }

    var selectionLocation: Int { textView.selectedRange().location }

    init(document: TextDocument) {
        self.document = document

        // TextKit 1 handles toggling word wrap and very long lines predictably.
        let storage = NSTextStorage()
        let layoutManager = NSLayoutManager()
        layoutManager.allowsNonContiguousLayout = true
        storage.addLayoutManager(layoutManager)
        let container = NSTextContainer(size: NSSize(width: 0, height: CGFloat.greatestFiniteMagnitude))
        layoutManager.addTextContainer(container)
        textView = EditorTextView(frame: NSRect(x: 0, y: 0, width: 800, height: 576), textContainer: container)

        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func loadView() {
        configureTextView()

        scrollView.frame = NSRect(x: 0, y: StatusBarView.height, width: 800, height: 576)
        scrollView.borderType = .noBorder
        scrollView.hasVerticalScroller = true
        scrollView.documentView = textView
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        statusBar.translatesAutoresizingMaskIntoConstraints = false

        let root = NSView(frame: NSRect(x: 0, y: 0, width: 800, height: 600))
        root.addSubview(scrollView)
        root.addSubview(statusBar)
        scrollBottomToStatusBar = scrollView.bottomAnchor.constraint(equalTo: statusBar.topAnchor)
        scrollBottomToView = scrollView.bottomAnchor.constraint(equalTo: root.bottomAnchor)
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: root.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            statusBar.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            statusBar.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            statusBar.bottomAnchor.constraint(equalTo: root.bottomAnchor),
            root.widthAnchor.constraint(greaterThanOrEqualToConstant: 320),
            root.heightAnchor.constraint(greaterThanOrEqualToConstant: 160),
            Self.preferred(root.widthAnchor.constraint(equalToConstant: 800)),
            Self.preferred(root.heightAnchor.constraint(equalToConstant: 600)),
        ])
        view = root

        statusBar.onLineEndingChange = { [unowned self] in document.setLineEnding($0) }
        statusBar.onEncodingChange = { [unowned self] in document.setEncoding($0) }

        NotificationCenter.default.addObserver(
            self, selector: #selector(settingsDidChange(_:)), name: Settings.didChange, object: nil
        )
        applySettings()
        reloadFromDocument()
    }

    /// The initial size: weaker than the window keeping its size (500), so the user can resize freely.
    private static func preferred(_ constraint: NSLayoutConstraint) -> NSLayoutConstraint {
        constraint.priority = .init(490)
        return constraint
    }

    override func viewDidAppear() {
        super.viewDidAppear()
        guard !hasAppeared else { return }
        hasAppeared = true
        view.window?.makeFirstResponder(textView)
        // A tab restored with unsaved text already got its time stamp when it was first opened.
        if document.fileURL != nil, !document.isDocumentEdited, LogFile.isLogFile(text) {
            appendLogTimeStamp()
        }
    }

    private func configureTextView() {
        textView.delegate = self
        textView.onZoomStep = { [unowned self] in setZoom($0 > 0 ? Zoom.zoomedIn(zoom) : Zoom.zoomedOut(zoom)) }
        textView.onDropFiles = { [unowned self] in openDroppedFiles($0) }
        textView.isRichText = false
        textView.importsGraphics = false
        textView.allowsUndo = true
        textView.usesFindBar = true
        textView.isIncrementalSearchingEnabled = true
        textView.usesFontPanel = false
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isAutomaticLinkDetectionEnabled = false
        textView.isAutomaticDataDetectionEnabled = false
        textView.isContinuousSpellCheckingEnabled = false
        textView.isGrammarCheckingEnabled = false
        textView.smartInsertDeleteEnabled = false
        textView.textContainerInset = NSSize(width: 4, height: 4)
        textView.isVerticallyResizable = true
        textView.minSize = .zero
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textView.autoresizingMask = [.width]
    }

    // MARK: Document

    func reloadFromDocument() {
        textView.string = document.loadedText
        applyFont()
        textView.setSelectedRange(NSRange(location: 0, length: 0))
        textView.scrollRangeToVisible(NSRange(location: 0, length: 0))
        refreshStatus()
        document.refreshUntitledTitle()
    }

    func refreshStatus() {
        guard let storage = textView.textStorage else { return }
        let position = TextMetrics.position(in: storage.mutableString, at: textView.selectedRange().location)
        statusBar.update(position: position, zoom: zoom, lineEnding: document.lineEnding, encoding: document.encoding)
    }

    func textViewDidChangeSelection(_ notification: Notification) {
        refreshStatus()
    }

    /// Opens dropped files in tabs, like dropping files on Windows Notepad. A blank untitled
    /// tab is replaced by the first file instead of being left behind.
    private func openDroppedFiles(_ urls: [URL]) {
        let files = urls.filter { !$0.hasDirectoryPath }
        guard !files.isEmpty else {
            NSSound.beep()
            return
        }
        var blankTab: TextDocument? = isBlankUntitled ? document : nil
        for url in files {
            NSDocumentController.shared.openDocument(withContentsOf: url, display: true) { opened, _, error in
                if opened != nil, let blank = blankTab {
                    blankTab = nil
                    blank.close()
                }
                if let error, (error as NSError).code != NSUserCancelledError {
                    NSApp.presentError(error)
                }
            }
        }
    }


    private var isBlankUntitled: Bool {
        document.fileURL == nil && !document.isDocumentEdited && textView.string.isEmpty
    }

    func textDidChange(_ notification: Notification) {
        document.refreshUntitledTitle()
        SessionManager.shared.scheduleSave()
    }

    /// Puts back the caret and zoom of a tab restored from the last session.
    func restoreViewState(selection: Int, zoom: Int) {
        setZoom(min(max(zoom, Zoom.minimum), Zoom.maximum))
        let location = min(max(selection, 0), (textView.string as NSString).length)
        textView.setSelectedRange(NSRange(location: location, length: 0))
        textView.scrollRangeToVisible(textView.selectedRange())
    }

    // MARK: Settings

    @objc private func settingsDidChange(_ notification: Notification) {
        applySettings()
    }

    private func applySettings() {
        let settings = Settings.shared
        applyFont()
        applyWordWrap(settings.wordWrap)
        applyStatusBarVisibility(settings.showStatusBar)
    }

    private func applyFont() {
        let base = Settings.shared.font
        let size = max(1, base.pointSize * CGFloat(zoom) / 100)
        let font = NSFont(descriptor: base.fontDescriptor, size: size) ?? base

        // Tab stops every 8 spaces, as in Notepad.
        let spaceWidth = (" " as NSString).size(withAttributes: [.font: font]).width
        let paragraph = NSMutableParagraphStyle()
        paragraph.tabStops = []
        paragraph.defaultTabInterval = spaceWidth * 8

        textView.font = font
        textView.defaultParagraphStyle = paragraph
        textView.typingAttributes = [.font: font, .paragraphStyle: paragraph, .foregroundColor: NSColor.textColor]
        if let storage = textView.textStorage, storage.length > 0 {
            storage.beginEditing()
            storage.addAttributes([.font: font, .paragraphStyle: paragraph], range: NSRange(location: 0, length: storage.length))
            storage.endEditing()
        }
    }

    private func applyWordWrap(_ wrap: Bool) {
        guard let container = textView.textContainer else { return }
        let contentWidth = scrollView.contentSize.width
        scrollView.hasHorizontalScroller = !wrap
        textView.isHorizontallyResizable = !wrap
        container.widthTracksTextView = wrap
        if wrap {
            textView.frame.size.width = contentWidth
            container.containerSize = NSSize(width: contentWidth, height: CGFloat.greatestFiniteMagnitude)
        } else {
            container.containerSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        }
        textView.sizeToFit()
        textView.scrollRangeToVisible(textView.selectedRange())
    }

    private func applyStatusBarVisibility(_ show: Bool) {
        statusBar.isHidden = !show
        // Deactivate first so the two bottom constraints never conflict.
        if show {
            scrollBottomToView.isActive = false
            scrollBottomToStatusBar.isActive = true
        } else {
            scrollBottomToStatusBar.isActive = false
            scrollBottomToView.isActive = true
        }
    }

    // MARK: Zoom

    private func setZoom(_ newValue: Int) {
        guard newValue != zoom else { return }
        zoom = newValue
        applyFont()
        refreshStatus()
    }

    @objc func zoomIn(_ sender: Any?) { setZoom(Zoom.zoomedIn(zoom)) }
    @objc func zoomOut(_ sender: Any?) { setZoom(Zoom.zoomedOut(zoom)) }
    @objc func restoreDefaultZoom(_ sender: Any?) { setZoom(Zoom.standard) }

    // MARK: Edit commands

    @objc func insertTimeDate(_ sender: Any?) {
        textView.insertText(TimeDateStamp.string(), replacementRange: textView.selectedRange())
    }

    private func appendLogTimeStamp() {
        let end = NSRange(location: (textView.string as NSString).length, length: 0)
        textView.setSelectedRange(end)
        textView.insertText("\n\(TimeDateStamp.string())\n", replacementRange: end)
        textView.scrollRangeToVisible(textView.selectedRange())
    }

    @objc func goToLine(_ sender: Any?) {
        guard let window = view.window, let storage = textView.textStorage else { return }
        let current = TextMetrics.position(in: storage.mutableString, at: textView.selectedRange().location)

        let field = NSTextField(string: "\(current.line)")
        field.frame = NSRect(x: 0, y: 0, width: 220, height: 24)
        field.formatter = {
            let formatter = NumberFormatter()
            formatter.allowsFloats = false
            formatter.minimum = 1
            return formatter
        }()

        let alert = NSAlert()
        alert.messageText = "Go To Line"
        alert.informativeText = "Line number:"
        alert.accessoryView = field
        alert.addButton(withTitle: "Go To")
        alert.addButton(withTitle: "Cancel")
        alert.window.initialFirstResponder = field

        alert.beginSheetModal(for: window) { [weak self] response in
            guard let self, response == .alertFirstButtonReturn else { return }
            let target = field.integerValue
            guard let offset = TextMetrics.offset(ofLine: target, in: storage.mutableString) else {
                self.showLineOutOfRange()
                return
            }
            let range = NSRange(location: offset, length: 0)
            self.textView.setSelectedRange(range)
            self.textView.scrollRangeToVisible(range)
        }
    }

    private func showLineOutOfRange() {
        guard let window = view.window else { return }
        let alert = NSAlert()
        alert.messageText = "Notepad - Goto Line"
        alert.informativeText = "The line number is beyond the total number of lines."
        alert.beginSheetModal(for: window)
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        switch menuItem.action {
        case #selector(zoomIn(_:)): zoom < Zoom.maximum
        case #selector(zoomOut(_:)): zoom > Zoom.minimum
        case #selector(restoreDefaultZoom(_:)): zoom != Zoom.standard
        case #selector(insertTimeDate(_:)): textView.isEditable
        default: true
        }
    }
}
