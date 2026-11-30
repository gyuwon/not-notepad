import AppKit
import NotepadCore

/// The bottom bar: caret position, zoom, line ending and encoding.
/// Line ending and encoding are pop-ups that change how the file is saved.
final class StatusBarView: NSView {
    static let height: CGFloat = 24

    var onLineEndingChange: ((LineEnding) -> Void)?
    var onEncodingChange: ((TextEncoding) -> Void)?

    private let positionLabel = StatusBarView.label()
    private let zoomLabel = StatusBarView.label()
    private let lineEndingPopUp = StatusBarView.popUp(LineEnding.allCases.map(\.displayName))
    private let encodingPopUp = StatusBarView.popUp(TextEncoding.allCases.map(\.displayName))

    override init(frame: NSRect) {
        super.init(frame: frame)

        lineEndingPopUp.target = self
        lineEndingPopUp.action = #selector(lineEndingChanged(_:))
        encodingPopUp.target = self
        encodingPopUp.action = #selector(encodingChanged(_:))

        positionLabel.widthAnchor.constraint(greaterThanOrEqualToConstant: 130).isActive = true
        zoomLabel.widthAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true

        // A flexible spacer pushes the items to the trailing edge.
        let spacer = NSView()
        spacer.setContentHuggingPriority(.init(1), for: .horizontal)

        let stack = NSStackView(views: [
            spacer, positionLabel, Self.divider(), zoomLabel, Self.divider(),
            lineEndingPopUp, Self.divider(), encodingPopUp,
        ])
        stack.orientation = .horizontal
        stack.spacing = 10
        stack.edgeInsets = NSEdgeInsets(top: 0, left: 10, bottom: 0, right: 10)
        stack.distribution = .fill
        stack.setHuggingPriority(.init(1), for: .horizontal)
        stack.translatesAutoresizingMaskIntoConstraints = false

        let separator = NSBox()
        separator.boxType = .separator
        separator.translatesAutoresizingMaskIntoConstraints = false

        addSubview(separator)
        addSubview(stack)
        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: Self.height),
            separator.topAnchor.constraint(equalTo: topAnchor),
            separator.leadingAnchor.constraint(equalTo: leadingAnchor),
            separator.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.topAnchor.constraint(equalTo: separator.bottomAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func update(position: TextPosition, zoom: Int, lineEnding: LineEnding, encoding: TextEncoding) {
        positionLabel.stringValue = "Ln \(position.line), Col \(position.column)"
        zoomLabel.stringValue = "\(zoom)%"
        lineEndingPopUp.selectItem(at: LineEnding.allCases.firstIndex(of: lineEnding)!)
        encodingPopUp.selectItem(at: TextEncoding.allCases.firstIndex(of: encoding)!)
    }

    @objc private func lineEndingChanged(_ sender: NSPopUpButton) {
        onLineEndingChange?(LineEnding.allCases[sender.indexOfSelectedItem])
    }

    @objc private func encodingChanged(_ sender: NSPopUpButton) {
        onEncodingChange?(TextEncoding.allCases[sender.indexOfSelectedItem])
    }

    private static func label() -> NSTextField {
        let label = NSTextField(labelWithString: "")
        label.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        label.textColor = .secondaryLabelColor
        return label
    }

    private static func popUp(_ titles: [String]) -> NSPopUpButton {
        let popUp = NSPopUpButton(frame: .zero, pullsDown: false)
        popUp.addItems(withTitles: titles)
        popUp.isBordered = false
        popUp.controlSize = .small
        popUp.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        popUp.contentTintColor = .secondaryLabelColor
        return popUp
    }

    private static func divider() -> NSView {
        let box = NSBox()
        box.boxType = .separator
        box.heightAnchor.constraint(equalToConstant: 14).isActive = true
        return box
    }
}
