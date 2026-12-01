import AppKit

/// Rounded, softly filled box in the System Settings style. Colors are set in
/// `updateLayer` so they follow light/dark changes.
@MainActor
class RoundedBox: NSView {
    init() {
        super.init(frame: .zero)
        wantsLayer = true
        translatesAutoresizingMaskIntoConstraints = false
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("not supported")
    }

    /// Wraps `content` (e.g. a scroll view) edge to edge in a rounded box.
    convenience init(wrapping content: NSView) {
        self.init()
        content.translatesAutoresizingMaskIntoConstraints = false
        addSubview(content)
        NSLayoutConstraint.activate([
            content.topAnchor.constraint(equalTo: topAnchor),
            content.leadingAnchor.constraint(equalTo: leadingAnchor),
            content.trailingAnchor.constraint(equalTo: trailingAnchor),
            content.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }

    override var wantsUpdateLayer: Bool {
        true
    }

    override func updateLayer() {
        // System Settings–style: a soft tint of the label color, no hard border.
        layer?.cornerRadius = 12
        layer?.cornerCurve = .continuous
        layer?.masksToBounds = true
        layer?.backgroundColor = NSColor.labelColor.withAlphaComponent(0.05).cgColor
        layer?.borderColor = NSColor.labelColor.withAlphaComponent(0.06).cgColor
        layer?.borderWidth = 0.5
    }
}

/// A group of settings rows: title on the left, control on the right, with
/// hairline separators between rows.
@MainActor
final class FormGroup: RoundedBox {
    private var labels: [NSTextField] = []
    private var rowViews: [NSView] = []
    private var separators: [NSView] = []

    init(rows: [(title: String, control: NSView)]) {
        super.init()
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.spacing = 0
        stack.alignment = .trailing // separators start at the label, not the edge
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
        for (index, row) in rows.enumerated() {
            if index > 0 {
                let separator = NSBox()
                separator.boxType = .separator
                stack.addArrangedSubview(separator)
                separators.append(separator)
                separator.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -28)
                    .isActive = true
            }
            let view = makeRow(row.title, row.control)
            stack.addArrangedSubview(view)
            rowViews.append(view)
            view.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        }
    }

    /// Hides a row (and the divider above it); the group shrinks to fit.
    func setRowHidden(_ index: Int, _ hidden: Bool) {
        guard rowViews.indices.contains(index) else { return }
        rowViews[index].isHidden = hidden
        if index > 0 {
            separators[index - 1].isHidden = hidden
        }
    }

    func setTitle(_ title: String, forRow index: Int) {
        guard labels.indices.contains(index) else { return }
        labels[index].stringValue = title
    }

    private func makeRow(_ title: String, _ control: NSView) -> NSView {
        let label = NSTextField(labelWithString: title)
        label.translatesAutoresizingMaskIntoConstraints = false
        label.setContentCompressionResistancePriority(.required, for: .horizontal)
        labels.append(label)
        control.translatesAutoresizingMaskIntoConstraints = false

        let row = NSView()
        row.translatesAutoresizingMaskIntoConstraints = false
        row.addSubview(label)
        row.addSubview(control)
        NSLayoutConstraint.activate([
            row.heightAnchor.constraint(equalToConstant: 40),
            label.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 14),
            label.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            control.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -14),
            control.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            control.leadingAnchor.constraint(
                greaterThanOrEqualTo: label.trailingAnchor,
                constant: 16
            ),
        ])
        return row
    }
}

/// Shared text styles and page layout for the settings pages.
@MainActor
enum SettingsStyle {
    private static let headerID = NSUserInterfaceItemIdentifier("settings.header")
    /// Width of every control in a settings row.
    static let controlWidth: CGFloat = 220
    /// Pages never grow wider than this, however wide the window is.
    static let maxContentWidth: CGFloat = 600

    static func header(_ text: String) -> NSTextField {
        let field = NSTextField(labelWithString: text)
        field.font = .systemFont(ofSize: 13, weight: .semibold)
        field.identifier = headerID
        return field
    }

    static func footnote(_ text: String) -> NSTextField {
        let field = NSTextField(wrappingLabelWithString: text)
        field.font = .systemFont(ofSize: 11)
        field.textColor = .secondaryLabelColor
        return field
    }

    /// Stacks `views` top to bottom with page margins. Every view spans the
    /// page width; if `fill` is given, that view takes the leftover height.
    static func layoutPage(_ page: NSView, _ views: [NSView], fill: NSView? = nil) {
        let stack = NSStackView(views: views)
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false
        page.addSubview(stack)
        // Buttons keep their natural width; everything else spans the page.
        for view in views where !(view is NSButton) {
            view.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        }
        for (view, next) in zip(views, views.dropFirst()) where next.identifier == headerID {
            stack.setCustomSpacing(24, after: view)
        }
        let preferredWidth = stack.widthAnchor.constraint(equalTo: page.widthAnchor, constant: -48)
        preferredWidth.priority = .defaultHigh
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: page.topAnchor, constant: 20),
            stack.centerXAnchor.constraint(equalTo: page.centerXAnchor),
            stack.widthAnchor.constraint(lessThanOrEqualToConstant: maxContentWidth),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: page.leadingAnchor, constant: 24),
            preferredWidth,
        ])
        if fill == nil {
            // Content stays at its natural height instead of stretching a group.
            stack.bottomAnchor.constraint(lessThanOrEqualTo: page.bottomAnchor, constant: -20)
                .isActive = true
            stack.setHuggingPriority(.required, for: .vertical)
        } else {
            stack.bottomAnchor.constraint(equalTo: page.bottomAnchor, constant: -20).isActive = true
        }
        fill?.setContentHuggingPriority(.defaultLow, for: .vertical)
    }

    /// Standard bordered push button (a glass capsule on macOS 26).
    /// `prominent` tints it with the accent color, for the primary action.
    static func button(
        _ title: String,
        symbol: String? = nil,
        prominent: Bool = false,
        target: AnyObject,
        action: Selector
    ) -> NSButton {
        let button = NSButton(title: title, target: target, action: action)
        button.bezelStyle = .push
        button.controlSize = .large
        if let symbol {
            button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: title)
            button.imagePosition = title.isEmpty ? .imageOnly : .imageLeading
        }
        if prominent {
            button.bezelColor = .controlAccentColor
            button.keyEquivalent = "\r"
        }
        return button
    }

    /// Right-aligned row of dialog buttons with equal widths and the standard
    /// 12pt gap, e.g. Cancel / Save.
    static func buttonRow(_ buttons: [NSButton]) -> NSStackView {
        let row = NSStackView(views: buttons)
        row.spacing = 12
        row.distribution = .fillEqually
        row.translatesAutoresizingMaskIntoConstraints = false
        for button in buttons {
            button.widthAnchor.constraint(greaterThanOrEqualToConstant: 84).isActive = true
        }
        return row
    }

    /// Keeps a text field on one line, scrolling instead of wrapping.
    static func singleLine(_ field: NSTextField) {
        field.usesSingleLineMode = true
        field.cell?.wraps = false
        field.cell?.isScrollable = true
    }

    /// Fixes a control to the shared settings width so every row lines up.
    @discardableResult
    static func sized<T: NSView>(_ view: T, width: CGFloat = controlWidth) -> T {
        view.translatesAutoresizingMaskIntoConstraints = false
        view.widthAnchor.constraint(equalToConstant: width).isActive = true
        return view
    }
}
