import AppKit

/// Raw-TOML editor (on the Advanced page): a monospaced NSTextView with live syntax highlighting
/// and a validation status line. `onChange` fires whenever the text changes.
@MainActor
final class TOMLTabView: NSView, NSTextViewDelegate {
    var onChange: (() -> Void)?

    private let textView = NSTextView()
    private let statusLabel = NSTextField(labelWithString: "")
    private let font = NSFont.monospacedSystemFont(ofSize: 13, weight: .regular)

    override init(frame: NSRect) {
        super.init(frame: frame)
        build()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("not supported")
    }

    var text: String {
        textView.string
    }

    func setText(_ value: String) {
        textView.string = value
        rehighlight()
        validate()
    }

    private func build() {
        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.borderType = .noBorder
        scroll.drawsBackground = false

        textView.delegate = self
        textView.isRichText = false
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.font = font
        textView.drawsBackground = false
        textView.textContainerInset = NSSize(width: 8, height: 10)
        textView.autoresizingMask = [.width]
        scroll.documentView = textView

        statusLabel.font = .systemFont(ofSize: 11)
        statusLabel.lineBreakMode = .byTruncatingTail
        statusLabel.maximumNumberOfLines = 3

        let box = RoundedBox(wrapping: scroll)
        let stack = NSStackView(views: [box, statusLabel])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 6
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        box.setContentHuggingPriority(.defaultLow, for: .vertical)
        NSLayoutConstraint.activate([
            box.widthAnchor.constraint(equalTo: stack.widthAnchor),
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }

    func textDidChange(_: Notification) {
        rehighlight()
        validate()
        onChange?()
    }

    private func rehighlight() {
        guard let storage = textView.textStorage else { return }
        let selected = textView.selectedRange()
        TOMLHighlighter.apply(to: storage, font: font)
        textView.setSelectedRange(selected)
    }

    private func validate() {
        let problems = ConfigValidator.validate(textView.string)
        if problems.isEmpty {
            statusLabel.textColor = .systemGreen
            statusLabel.stringValue = "Valid ✓"
        } else {
            statusLabel.textColor = .systemRed
            statusLabel.stringValue = "✗ " + problems.prefix(3).joined(separator: "  •  ")
        }
    }
}
