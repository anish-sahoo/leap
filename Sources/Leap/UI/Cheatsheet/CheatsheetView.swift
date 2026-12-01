import AppKit

enum CheatsheetOrientation: String {
    case vertical, horizontal
    init(_ raw: String?) {
        self = raw.flatMap { CheatsheetOrientation(rawValue: $0.lowercased()) } ?? .vertical
    }
}

/// Cheat sheet panel: a title, one clickable entry per slot
/// (icon · name … shortcut), and a footer (the Settings shortcut). Drawn on
/// Liquid Glass on macOS 26, a HUD blur before that.
/// Entries highlight on hover and invoke `onSelect` / `onSettings` on click.
@MainActor
final class CheatsheetView: NSView {
    struct Entry {
        let icon: NSImage
        let symbols: String
        let label: String
    }

    private let iconSize: CGFloat = 22
    private let verticalWidth: CGFloat = 240

    init(
        slots: [Slot],
        orientation: CheatsheetOrientation,
        footer: Entry?,
        onSelect: @escaping (Int) -> Void,
        onSettings: @escaping () -> Void
    ) {
        super.init(frame: .zero)
        let host = NSView()
        installBackground(around: host)

        let root = NSStackView()
        root.orientation = .vertical
        root.alignment = .leading
        root.spacing = 12
        root.addArrangedSubview(titleLabel())

        let entries = slots.map(entry(for:))
        root.addArrangedSubview(bodyView(entries, orientation: orientation, onSelect: onSelect))

        var fullWidth: [NSView] = []
        if let footer {
            let separator = separatorLine()
            let button = HoverButton(content: rowContent(footer, dimmed: true), onClick: onSettings)
            root.addArrangedSubview(separator)
            root.addArrangedSubview(button)
            fullWidth = [separator, button]
        }

        root.translatesAutoresizingMaskIntoConstraints = false
        host.addSubview(root)
        NSLayoutConstraint.activate([
            root.leadingAnchor.constraint(equalTo: host.leadingAnchor, constant: 18),
            root.trailingAnchor.constraint(equalTo: host.trailingAnchor, constant: -18),
            root.topAnchor.constraint(equalTo: host.topAnchor, constant: 16),
            root.bottomAnchor.constraint(equalTo: host.bottomAnchor, constant: -14),
        ])
        fullWidth.forEach { $0.widthAnchor.constraint(equalTo: root.widthAnchor).isActive = true }
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("not supported")
    }

    /// Puts `host` inside a glass (or blur) background that fills this view.
    private func installBackground(around host: NSView) {
        let background: NSView
        if #available(macOS 26, *) {
            let glass = NSGlassEffectView()
            glass.cornerRadius = 24
            glass.contentView = host
            background = glass
        } else {
            let blur = NSVisualEffectView()
            blur.material = .hudWindow
            blur.blendingMode = .behindWindow
            blur.state = .active
            blur.wantsLayer = true
            blur.layer?.cornerRadius = 16
            blur.layer?.masksToBounds = true
            blur.addSubview(host)
            background = blur
        }
        background.translatesAutoresizingMaskIntoConstraints = false
        host.translatesAutoresizingMaskIntoConstraints = false
        addSubview(background)
        NSLayoutConstraint.activate([
            background.topAnchor.constraint(equalTo: topAnchor),
            background.leadingAnchor.constraint(equalTo: leadingAnchor),
            background.trailingAnchor.constraint(equalTo: trailingAnchor),
            background.bottomAnchor.constraint(equalTo: bottomAnchor),
            host.topAnchor.constraint(equalTo: background.topAnchor),
            host.leadingAnchor.constraint(equalTo: background.leadingAnchor),
            host.trailingAnchor.constraint(equalTo: background.trailingAnchor),
            host.bottomAnchor.constraint(equalTo: background.bottomAnchor),
        ])
    }

    private func bodyView(
        _ entries: [Entry],
        orientation: CheatsheetOrientation,
        onSelect: @escaping (Int) -> Void
    ) -> NSView {
        if orientation == .horizontal {
            let cells = entries.enumerated().map { index, entry in
                HoverButton(content: cellContent(entry)) { onSelect(index) }
            }
            let row = NSStackView(views: cells)
            row.orientation = .horizontal
            row.alignment = .top
            row.spacing = 14
            return row
        }
        let rows = entries.enumerated().map { index, entry in
            HoverButton(content: rowContent(entry, dimmed: false)) { onSelect(index) }
        }
        let body = NSStackView(views: rows)
        body.orientation = .vertical
        body.alignment = .leading
        body.spacing = 3
        body.widthAnchor.constraint(equalToConstant: verticalWidth).isActive = true
        rows.forEach { $0.widthAnchor.constraint(equalTo: body.widthAnchor).isActive = true }
        return body
    }

    // MARK: - Row layouts

    /// Vertical list row: icon · name … shortcut (shortcut pinned right).
    private func rowContent(_ entry: Entry, dimmed: Bool) -> NSView {
        let label = labelField(entry.label)
        label.textColor = dimmed ? .secondaryLabelColor : .labelColor
        label.setContentHuggingPriority(.defaultLow, for: .horizontal)
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let key = keyField(entry.symbols)
        key.textColor = dimmed ? .tertiaryLabelColor : .secondaryLabelColor
        key.setContentHuggingPriority(.required, for: .horizontal)

        let row = NSStackView(views: [imageView(entry.icon, size: iconSize), label, key])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 10
        row.distribution = .fill
        return row
    }

    /// Horizontal grid cell: icon over name over shortcut.
    private func cellContent(_ entry: Entry) -> NSView {
        let cell = NSStackView(views: [
            imageView(entry.icon, size: 30),
            labelField(entry.label),
            keyField(entry.symbols),
        ])
        cell.orientation = .vertical
        cell.alignment = .centerX
        cell.spacing = 4
        return cell
    }

    // MARK: - Entry building

    private func entry(for slot: Slot) -> Entry {
        Entry(
            icon: SlotIcon.image(for: slot, size: iconSize),
            symbols: Hotkey.symbols(for: slot.hotkey),
            label: slot.displayName
        )
    }

    // MARK: - Fields

    private func titleLabel() -> NSTextField {
        let field = NSTextField(labelWithString: "Leap")
        field.font = .systemFont(ofSize: 13, weight: .semibold)
        field.textColor = .secondaryLabelColor
        return field
    }

    private func keyField(_ text: String) -> NSTextField {
        let field = NSTextField(labelWithString: text)
        field.font = .monospacedSystemFont(ofSize: 14, weight: .semibold)
        field.alignment = .right
        return field
    }

    private func labelField(_ text: String) -> NSTextField {
        let field = NSTextField(labelWithString: text)
        field.font = .systemFont(ofSize: 15)
        return field
    }

    private func imageView(_ image: NSImage, size: CGFloat) -> NSImageView {
        let view = NSImageView(image: image)
        view.imageScaling = .scaleProportionallyUpOrDown
        view.setContentHuggingPriority(.required, for: .horizontal)
        view.widthAnchor.constraint(equalToConstant: size).isActive = true
        view.heightAnchor.constraint(equalToConstant: size).isActive = true
        return view
    }

    private func separatorLine() -> NSView {
        let box = NSBox()
        box.boxType = .separator
        return box
    }
}
