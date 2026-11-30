import AppKit
import UniformTypeIdentifiers

/// Treats every file as plain text, the way Notepad opens anything you give it.
/// Also registers the document class so the app works without an Info.plist (`swift run`).
final class DocumentController: NSDocumentController {
    override var documentClassNames: [String] { [NSStringFromClass(TextDocument.self)] }
    override var defaultType: String? { UTType.plainText.identifier }

    override func documentClass(forType typeName: String) -> AnyClass? { TextDocument.self }

    override func typeForContents(of url: URL) throws -> String { UTType.plainText.identifier }

    /// On quit, keep unsaved tabs in the session instead of asking about each one.
    override func reviewUnsavedDocuments(
        withAlertTitle title: String?,
        cancellable: Bool,
        delegate: Any?,
        didReviewAllSelector: Selector?,
        contextInfo: UnsafeMutableRawPointer?
    ) {
        if SessionManager.shared.saveForTermination() {
            for document in documents where document.isDocumentEdited {
                document.updateChangeCount(.changeCleared)
            }
        }
        super.reviewUnsavedDocuments(
            withAlertTitle: title,
            cancellable: cancellable,
            delegate: delegate,
            didReviewAllSelector: didReviewAllSelector,
            contextInfo: contextInfo
        )
    }

    override func beginOpenPanel(
        _ openPanel: NSOpenPanel,
        forTypes inTypes: [String]?,
        completionHandler: @escaping (Int) -> Void
    ) {
        super.beginOpenPanel(openPanel, forTypes: nil, completionHandler: completionHandler)
    }
}
