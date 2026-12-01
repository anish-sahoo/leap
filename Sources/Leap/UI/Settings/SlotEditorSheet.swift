import AppKit
import UniformTypeIdentifiers

/// Modal sheet for adding or editing a single slot. Calls `completion` with the
/// resulting slot on save, or nil on cancel.
@MainActor
final class SlotEditorSheet: NSWindowController {
    private let titleLabel = NSTextField(labelWithString: "")
    private let nameField = NSTextField()
    /// The slot's key; the shared modifier comes from General ▸ Hotkey.
    private let keyPopup = NSPopUpButton()
    private let typeControl = NSSegmentedControl(
        labels: ["App", "Command", "Script"],
        trackingMode: .selectOne,
        target: nil,
        action: nil
    )
    /// Holds the target for every type; for apps it's hidden behind `appButton`.
    private let targetField = NSTextField()
    private lazy var browseButton = SettingsStyle.button(
        "",
        symbol: "folder",
        target: self,
        action: #selector(browse)
    )
    /// Shows the chosen app's icon and name; clicking it picks another app.
    private lazy var appButton = SettingsStyle.button(
        "Choose App…",
        target: self,
        action: #selector(browse)
    )
    private var targetWidth: NSLayoutConstraint?
    private static let browseWidth: CGFloat = 36

    private let errorLabel = NSTextField(labelWithString: "")
    private var form: FormGroup?

    private static let types = ["app", "command", "script"]
    private static let targetRow = 3

    private let editingID: String?
    private let original: Slot?
    private let modifier: String
    /// Keys other slots already use, mapped to their names.
    private let takenKeys: [String: String]
    /// What was typed or picked for each type during this edit, so switching
    /// type and back doesn't lose it (and an app path never shows as a command).
    private var targets: [String: String] = [:]
    private var shownType = "app"
    private var completion: ((Slot?) -> Void)?

    convenience init(slot: Slot?, modifier: String, takenKeys: [String: String]) {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 460, height: 300),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        self.init(window: window, original: slot, modifier: modifier, takenKeys: takenKeys)
        build()
        populate(from: slot)
        typeChanged()
    }

    private init(window: NSWindow, original: Slot?, modifier: String, takenKeys: [String: String]) {
        editingID = original?.id
        self.original = original
        self.modifier = modifier
        self.takenKeys = takenKeys
        super.init(window: window)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("not supported")
    }

    func present(over parent: NSWindow, completion: @escaping (Slot?) -> Void) {
        self.completion = completion
        titleLabel.stringValue = editingID == nil ? "Add Slot" : "Edit Slot"
        parent.beginSheet(window!)
    }

    private var selectedType: String {
        Self.types.indices.contains(typeControl.selectedSegment)
            ? Self.types[typeControl.selectedSegment] : "app"
    }

    // MARK: - Build

    private func configureControls() {
        titleLabel.font = .systemFont(ofSize: 15, weight: .semibold)
        typeControl.selectedSegment = 0
        typeControl.target = self
        typeControl.action = #selector(typeChanged)
        configureKeyPopup()
        nameField.placeholderString = "Optional"
        for control: NSView in [nameField, keyPopup, typeControl, appButton] {
            SettingsStyle.sized(control)
        }
        for field in [nameField, targetField] {
            SettingsStyle.singleLine(field)
        }
        appButton.imagePosition = .imageLeading
        appButton.lineBreakMode = .byTruncatingTail
        typeControl.segmentDistribution = .fillEqually
        browseButton.translatesAutoresizingMaskIntoConstraints = false
        browseButton.widthAnchor.constraint(equalToConstant: Self.browseWidth).isActive = true
        targetWidth = targetField.widthAnchor
            .constraint(equalToConstant: SettingsStyle.controlWidth)
        targetWidth?.isActive = true
        errorLabel.font = .systemFont(ofSize: 11)
        errorLabel.textColor = .systemRed
        errorLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)
    }

    private func build() {
        guard let content = window?.contentView else { return }
        configureControls()
        let targetRow = NSStackView(views: [targetField, browseButton, appButton])
        targetRow.spacing = 8
        let form = FormGroup(rows: [
            ("Name", nameField),
            ("Key", keyPopup),
            ("Type", typeControl),
            ("Application", targetRow),
        ])
        self.form = form

        let cancel = SettingsStyle.button("Cancel", target: self, action: #selector(cancel))
        cancel.keyEquivalent = "\u{1b}"
        let save = SettingsStyle.button(
            "Save",
            prominent: true,
            target: self,
            action: #selector(save)
        )
        let buttons = NSStackView(views: [errorLabel, cancel, save])
        buttons.spacing = 8

        let stack = NSStackView(views: [titleLabel, form, buttons])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(stack)
        NSLayoutConstraint.activate([
            form.widthAnchor.constraint(equalTo: stack.widthAnchor),
            buttons.widthAnchor.constraint(equalTo: stack.widthAnchor),
            stack.topAnchor.constraint(equalTo: content.topAnchor, constant: 20),
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20),
            stack.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -20),
        ])
    }

    /// Numbers, letters and F-keys. Keys another slot uses are shown (with
    /// that slot's name) but can't be picked.
    private func configureKeyPopup() {
        keyPopup.autoenablesItems = false
        for (index, group) in SlotKeys.groups.enumerated() {
            if index > 0 {
                keyPopup.menu?.addItem(.separator())
            }
            for key in group {
                let title = key.uppercased()
                let owner = takenKeys[key]
                keyPopup.menu?.addItem(
                    withTitle: owner.map { "\(title)  (\($0))" } ?? title,
                    action: nil,
                    keyEquivalent: ""
                )
                keyPopup.lastItem?.representedObject = key
                keyPopup.lastItem?.isEnabled = owner == nil
            }
        }
        if let free = keyPopup.itemArray.first(where: \.isEnabled) {
            keyPopup.select(free)
        }
    }

    private func populate(from slot: Slot?) {
        guard let slot else { return }
        nameField.stringValue = slot.label ?? ""
        let key = SlotKeys.key(of: slot.hotkey)
        keyPopup.selectItem(at: keyPopup.indexOfItem(withRepresentedObject: key))
        typeControl.selectedSegment = Self.types.firstIndex(of: slot.action.type) ?? 0
        targets[slot.action.type] = slot.action.target ?? slot.action.body ?? ""
    }

    // MARK: - Actions

    @objc private func typeChanged() {
        targets[shownType] = targetField.stringValue
        shownType = selectedType
        targetField.stringValue = targets[shownType] ?? ""
        defer {
            // Field + Browse together keep the shared control width.
            let browseSpace = browseButton.isHidden ? 0 : Self.browseWidth + 8
            targetWidth?.constant = SettingsStyle.controlWidth - browseSpace
        }
        let isApp = selectedType == "app"
        targetField.isHidden = isApp
        appButton.isHidden = !isApp
        switch selectedType {
        case "command":
            form?.setTitle("Command", forRow: Self.targetRow)
            targetField.placeholderString = "btop (runs in a terminal)"
            browseButton.isHidden = true
        case "script":
            form?.setTitle("Script path", forRow: Self.targetRow)
            targetField.placeholderString = "~/.config/leap/scripts/foo.sh"
            browseButton.isHidden = false
        default:
            form?.setTitle("Application", forRow: Self.targetRow)
            browseButton.isHidden = true
            updateAppButton()
        }
    }

    @objc private func browse() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        if selectedType == "app" {
            panel.directoryURL = URL(fileURLWithPath: "/Applications")
            panel.allowedContentTypes = [.application]
        }
        if panel.runModal() == .OK, let url = panel.url {
            targetField.stringValue = url.path
            updateAppButton()
        }
    }

    private func updateAppButton() {
        let path = targetField.stringValue
        guard !path.isEmpty, FileManager.default.fileExists(atPath: path) else {
            appButton.title = "Choose App…"
            appButton.image = nil
            return
        }
        let icon = NSWorkspace.shared.icon(forFile: path)
        icon.size = NSSize(width: 16, height: 16)
        appButton.image = icon
        appButton.title = FileManager.default.displayName(atPath: path)
            .replacingOccurrences(of: ".app", with: "")
    }

    @objc private func cancel() {
        finish(with: nil)
    }

    @objc private func save() {
        guard let slot = buildSlot() else { return }
        finish(with: slot)
    }

    private func finish(with slot: Slot?) {
        if let window, let parent = window.sheetParent {
            parent.endSheet(window)
        }
        completion?(slot)
        completion = nil
    }
}

// MARK: - Building the slot

extension SlotEditorSheet {
    private func buildSlot() -> Slot? {
        guard let key = keyPopup.selectedItem?.representedObject as? String,
              keyPopup.selectedItem?.isEnabled == true
        else {
            errorLabel.stringValue = "Pick a free key"
            return nil
        }
        let combo = combo(for: key)
        guard let hotkey = Hotkey.parse(combo), HotkeyManager.shared.isAvailable(hotkey) else {
            errorLabel.stringValue = "\(Hotkey.symbols(for: combo)) is already used by another app"
            return nil
        }
        let type = selectedType
        let target = targetField.stringValue.trimmingCharacters(in: .whitespaces)
        guard !target.isEmpty else {
            errorLabel.stringValue = type == "app" ? "Choose an app" : "This field is required"
            return nil
        }
        let name = nameField.stringValue.trimmingCharacters(in: .whitespaces)
        return Slot(
            id: editingID ?? Self.makeID(name: name, key: key),
            hotkey: combo,
            label: name.isEmpty ? nil : name,
            action: action(type: type, target: target)
        )
    }

    /// Shared modifier + key. A slot hand-written in TOML with other modifiers
    /// (e.g. ctrl+shift+1) keeps them.
    private func combo(for key: String) -> String {
        guard let original, !SlotKeys.usesShared(original.hotkey, modifier: modifier) else {
            return SlotKeys.combo(modifier: modifier, key: key)
        }
        let mods = SlotKeys.modifiers(of: original.hotkey).sorted().joined(separator: "+")
        return SlotKeys.combo(modifier: mods, key: key)
    }

    /// Keeps the original action's extras (name, interpreter, an inline script
    /// body) unless the type or target changed.
    private func action(type: String, target: String) -> SlotAction {
        guard var action = original?.action, action.type == type else {
            return SlotAction(type: type, target: target)
        }
        if action.body != nil, action.body == target {
            return action // inline script, unchanged
        }
        action.target = target
        action.body = nil
        return action
    }

    private static func makeID(name: String, key: String) -> String {
        let slug = name.lowercased().filter { $0.isLetter || $0.isNumber }
        return slug.isEmpty ? "slot-\(key)" : slug
    }
}
