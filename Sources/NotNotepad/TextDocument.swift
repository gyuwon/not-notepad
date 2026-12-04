import AppKit
import NotepadCore
import UniformTypeIdentifiers

/// A plain text file. The editor holds LF-normalized text; the file's encoding and
/// line ending style are kept here and applied again on save.
@objc(TextDocument)
final class TextDocument: NSDocument {
    /// Text read from disk, handed to the editor when it loads.
    private(set) var loadedText = ""
    private(set) var encoding: TextEncoding = .utf8
    private(set) var lineEnding: LineEnding = .lf
    weak var editor: EditorViewController?

    /// Notepad saves only when asked, so turn off autosave and versions.
    override class var autosavesInPlace: Bool { false }
    override class var readableTypes: [String] { [UTType.plainText.identifier] }
    override class var writableTypes: [String] { [UTType.plainText.identifier] }
    override class func isNativeType(_ type: String) -> Bool { true }

    override func makeWindowControllers() {
        addWindowController(EditorWindowController(document: self))
    }

    // MARK: Reading and writing

    override func read(from data: Data, ofType typeName: String) throws {
        let decoded = TextDecoder.decode(data)
        encoding = decoded.encoding
        lineEnding = LineEnding.detect(in: decoded.text) ?? .lf
        loadedText = LineEnding.normalize(decoded.text)
        editor?.reloadFromDocument()
    }

    /// Puts back text that had not been saved when the last session ended, marked as edited.
    func restoreUnsaved(text: String, encoding: TextEncoding, lineEnding: LineEnding) {
        loadedText = text
        self.encoding = encoding
        self.lineEnding = lineEnding
        editor?.reloadFromDocument()
        updateChangeCount(.changeDone)
    }

    override func data(ofType typeName: String) throws -> Data {
        let text = editor?.text ?? loadedText
        return try encoding.encode(lineEnding.apply(to: text))
    }

    /// An unsaved tab with no text has nothing to lose, so it closes without asking to save,
    /// even after text was typed and deleted again. A file emptied this way still asks.
    override func canClose(
        withDelegate delegate: Any, shouldClose shouldCloseSelector: Selector?, contextInfo: UnsafeMutableRawPointer?
    ) {
        if fileURL == nil, isDocumentEdited, (editor?.text ?? loadedText).isEmpty {
            updateChangeCount(.changeCleared)
        }
        super.canClose(withDelegate: delegate, shouldClose: shouldCloseSelector, contextInfo: contextInfo)
    }

    override func updateChangeCount(_ change: NSDocument.ChangeType) {
        super.updateChangeCount(change)
        SessionManager.shared.scheduleSave()
    }

    // MARK: Title

    /// The title last shown for this unsaved document, so the window is only retitled on change.
    private var shownUntitledTitle: String?

    /// An unsaved document is named after its first line, like in Windows 11 Notepad.
    override var displayName: String! {
        get {
            if fileURL == nil, let title = editor?.untitledTitle ?? UntitledTitle.title(for: loadedText as NSString) {
                return title
            }
            return super.displayName
        }
        set { super.displayName = newValue }
    }

    /// Retitles the tab after the first line changes.
    func refreshUntitledTitle() {
        guard fileURL == nil else { return }
        let title = editor?.untitledTitle
        guard title != shownUntitledTitle else { return }
        shownUntitledTitle = title
        for windowController in windowControllers {
            windowController.synchronizeWindowTitleWithDocumentName()
        }
    }

    // MARK: Session

    var sessionTab: SessionTab {
        let text = editor?.text ?? loadedText
        return SessionTab(
            path: fileURL?.path,
            unsavedText: fileURL == nil || isDocumentEdited ? text : nil,
            encoding: encoding,
            lineEnding: lineEnding,
            selection: editor?.selectionLocation ?? 0,
            zoom: editor?.zoom ?? Zoom.standard
        )
    }

    // MARK: Encoding and line ending

    func setEncoding(_ newValue: TextEncoding) {
        let oldValue = encoding
        guard newValue != oldValue else { return }
        undoManager?.registerUndo(withTarget: self) { $0.setEncoding(oldValue) }
        undoManager?.setActionName("Change Encoding")
        encoding = newValue
        editor?.refreshStatus()
    }

    func setLineEnding(_ newValue: LineEnding) {
        let oldValue = lineEnding
        guard newValue != oldValue else { return }
        undoManager?.registerUndo(withTarget: self) { $0.setLineEnding(oldValue) }
        undoManager?.setActionName("Change Line Ending")
        lineEnding = newValue
        editor?.refreshStatus()
    }

    // MARK: Save panel

    override var shouldRunSavePanelWithAccessoryView: Bool { false }

    override func prepareSavePanel(_ savePanel: NSSavePanel) -> Bool {
        // Like Notepad, save under whatever name is typed, with .txt suggested for new files.
        savePanel.allowedContentTypes = []
        savePanel.allowsOtherFileTypes = true
        savePanel.isExtensionHidden = false
        if fileURL == nil {
            savePanel.nameFieldStringValue = "\(displayName ?? "Untitled").txt"
        }
        return true
    }

    override func fileNameExtension(forType typeName: String, saveOperation: NSDocument.SaveOperationType) -> String? {
        nil
    }

    // MARK: Printing

    override func printOperation(withSettings printSettings: [NSPrintInfo.AttributeKey: Any]) throws -> NSPrintOperation {
        let info = printInfo.copy() as! NSPrintInfo
        info.dictionary().addEntries(from: printSettings)
        info.dictionary()[NSPrintInfo.AttributeKey.headerAndFooter] = true
        info.horizontalPagination = .fit
        info.verticalPagination = .automatic
        info.isVerticallyCentered = false

        let width = info.paperSize.width - info.leftMargin - info.rightMargin
        let textView = NSTextView(frame: NSRect(x: 0, y: 0, width: width, height: 0))
        textView.string = editor?.text ?? loadedText
        textView.font = Settings.shared.font
        textView.isVerticallyResizable = true
        textView.sizeToFit()

        let operation = NSPrintOperation(view: textView, printInfo: info)
        operation.jobTitle = displayName
        return operation
    }
}
