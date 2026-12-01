import AppKit

/// One slot in the Slots list: drag handle, icon, name and what it opens,
/// its key as a keycap, and edit / delete buttons.
@MainActor
final class SlotCardView: RoundedBox {
    private let onEdit: () -> Void
    private let onDelete: () -> Void

    init(
        slot: Slot,
        keyLabel: String,
        onEdit: @escaping () -> Void,
        onDelete: @escaping () -> Void
    ) {
        self.onEdit = onEdit
        self.onDelete = onDelete
        super.init()
        // Table cell views are sized by the table through their frame.
        translatesAutoresizingMaskIntoConstraints = true

        let handle = NSImageView(image: Self.symbol("line.3.horizontal", size: 13))
        handle.contentTintColor = .tertiaryLabelColor
        handle.toolTip = "Drag to reorder"

        let icon = NSImageView(image: SlotIcon.image(for: slot, size: 28))
        icon.widthAnchor.constraint(equalToConstant: 28).isActive = true
        icon.heightAnchor.constraint(equalToConstant: 28).isActive = true

        let name = NSTextField(labelWithString: slot.displayName)
        name.font = .systemFont(ofSize: 13, weight: .medium)
        let detail = NSTextField(labelWithString: Self.detail(for: slot))
        detail.font = .systemFont(ofSize: 11)
        detail.textColor = .secondaryLabelColor
        detail.lineBreakMode = .byTruncatingMiddle
        let text = NSStackView(views: [name, detail])
        text.orientation = .vertical
        text.alignment = .leading
        text.spacing = 1
        // The text takes all spare width, so the keycap and buttons line up on
        // the right edge of every card.
        text.setContentHuggingPriority(.init(1), for: .horizontal)
        text.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        detail.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let row = NSStackView(views: [
            handle, icon, text, Keycap(keyLabel),
            iconButton("pencil", label: "Edit", action: #selector(edit)),
            iconButton("trash", label: "Delete", action: #selector(delete)),
        ])
        row.spacing = 10
        row.distribution = .fill
        row.setCustomSpacing(16, after: row.arrangedSubviews[3])
        row.setCustomSpacing(4, after: row.arrangedSubviews[4])
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            row.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            row.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    @objc private func edit() {
        onEdit()
    }

    @objc private func delete() {
        onDelete()
    }

    private func iconButton(_ symbol: String, label: String, action: Selector) -> NSButton {
        let button = NSButton(image: Self.symbol(symbol, size: 13), target: self, action: action)
        button.isBordered = false
        button.contentTintColor = .secondaryLabelColor
        button.toolTip = label
        button.setAccessibilityLabel(label)
        button.widthAnchor.constraint(equalToConstant: 24).isActive = true
        return button
    }

    private static func symbol(_ name: String, size: CGFloat) -> NSImage {
        let config = NSImage.SymbolConfiguration(pointSize: size, weight: .regular)
        return NSImage(systemSymbolName: name, accessibilityDescription: nil)?
            .withSymbolConfiguration(config) ?? NSImage()
    }

    private static func detail(for slot: Slot) -> String {
        let target = slot.action.target ?? slot.action.body ?? ""
        return "\(slot.action.type.capitalized) · \(target)"
    }
}

/// The hotkey drawn as a small keycap, e.g. ⌥1.
@MainActor
final class Keycap: RoundedBox {
    init(_ text: String) {
        super.init()
        let label = NSTextField(labelWithString: text)
        label.font = .monospacedSystemFont(ofSize: 12, weight: .semibold)
        label.textColor = .secondaryLabelColor
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            label.topAnchor.constraint(equalTo: topAnchor, constant: 3),
            label.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -3),
        ])
        setContentHuggingPriority(.required, for: .horizontal)
    }

    override func updateLayer() {
        super.updateLayer()
        layer?.cornerRadius = 6
    }
}
