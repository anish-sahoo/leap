import AppKit
import UniformTypeIdentifiers

/// Modal sheet for adding or editing a single slot. Calls `completion` with the
/// resulting slot on save, or nil on cancel.
@MainActor
final class SlotEditorSheet: NSWindowController {
    /// What a slot does, in plain words.
    enum Kind: String, CaseIterable {
        case app, command, script

        var menuTitle: String {
            switch self {
            case .app: "Open an app"
            case .command: "Run a terminal command"
            case .script: "Run a script file"
            }
        }

        var targetTitle: String {
            switch self {
            case .app: "App"
            case .command: "Command"
            case .script: "Script"
            }
        }
    }

    private let titleLabel = NSTextField(labelWithString: "")
    private let nameField = NSTextField()
    /// The slot's key; the shared modifier comes from General ▸ Hotkey.
    private let keyPopup = NSPopUpButton()
    private let kindPopup = NSPopUpButton()
    private let commandField = NSTextField()
    private lazy var appButton = SettingsStyle.button(
        "Choose App…",
        target: self,
        action: #selector(chooseApp)
    )
    private lazy var scriptButton = SettingsStyle.button(
        "Choose Script…",
        target: self,
        action: #selector(chooseScript)
    )
    private let errorLabel = NSTextField(labelWithString: "")
    private var form: FormGroup?
    private static let targetRow = 3

    private let original: Slot?
    /// Modifier slots are stored with; `liveModifier` is the one picked in
    /// General right now, used for showing and checking keys.
    private let modifier: String
    private let liveModifier: String
    /// Keys other slots already use, mapped to their names.
    private let takenKeys: [String: String]
    /// Target picked or typed for each kind during this edit, so switching kind
    /// and back doesn't lose it (and an app path never shows as a command).
    private var targets: [Kind: String] = [:]
    private var completion: ((Slot?) -> Void)?

    init(slot: Slot?, modifier: String, liveModifier: String, takenKeys: [String: String]) {
        original = slot
        self.modifier = modifier
        self.liveModifier = liveModifier
        self.takenKeys = takenKeys
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 460, height: 300),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        super.init(window: window)
        build()
        populate(from: slot)
        kindChanged()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("not supported")
    }

    func present(over parent: NSWindow, completion: @escaping (Slot?) -> Void) {
        self.completion = completion
        titleLabel.stringValue = original == nil ? "Add Slot" : "Edit Slot"
        parent.beginSheet(window!)
    }

    private var kind: Kind {
        (kindPopup.selectedItem?.representedObject as? String).flatMap(Kind.init) ?? .app
    }

    // MARK: - Build

    private func build() {
        guard let content = window?.contentView else { return }
        configureControls()
        let targets = NSStackView(views: [appButton, commandField, scriptButton])
        let form = FormGroup(rows: [
            ("Name", nameField),
            ("Key", keyPopup),
            ("When pressed", kindPopup),
            (Kind.app.targetTitle, targets),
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
        let buttons = NSStackView(views: [errorLabel, SettingsStyle.buttonRow([cancel, save])])
        buttons.spacing = 12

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

    private func configureControls() {
        titleLabel.font = .systemFont(ofSize: 15, weight: .semibold)
        nameField.placeholderString = "Optional"
        commandField.placeholderString = "e.g. btop"
        SettingsStyle.singleLine(nameField)
        SettingsStyle.singleLine(commandField)
        for kind in Kind.allCases {
            kindPopup.addItem(withTitle: kind.menuTitle)
            kindPopup.lastItem?.representedObject = kind.rawValue
        }
        kindPopup.target = self
        kindPopup.action = #selector(kindChanged)
        configureKeyPopup()
        for control: NSView in [
            nameField,
            keyPopup,
            kindPopup,
            appButton,
            commandField,
            scriptButton,
        ] {
            SettingsStyle.sized(control)
        }
        for button in [appButton, scriptButton] {
            button.imagePosition = .imageLeading
            button.lineBreakMode = .byTruncatingMiddle
        }
        errorLabel.font = .systemFont(ofSize: 11)
        errorLabel.textColor = .systemRed
        errorLabel.lineBreakMode = .byTruncatingTail
        errorLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)
        errorLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    }

    /// Numbers, letters and F-keys. Keys another slot, another app or macOS
    /// already uses are listed with the reason but can't be picked.
    private func configureKeyPopup() {
        keyPopup.autoenablesItems = false
        for (index, group) in SlotKeys.groups.enumerated() {
            if index > 0 {
                keyPopup.menu?.addItem(.separator())
            }
            for key in group {
                let reason = unavailableReason(for: key)
                let title = Hotkey
                    .symbols(for: combo(for: key)) + (reason.map { "  (\($0))" } ?? "")
                let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
                item.representedObject = key
                item.isEnabled = reason == nil
                keyPopup.menu?.addItem(item)
            }
        }
        if let free = keyPopup.itemArray
            .first(where: { $0.isEnabled && $0.representedObject != nil }) {
            keyPopup.select(free)
        }
    }

    private func unavailableReason(for key: String) -> String? {
        if let owner = takenKeys[key] {
            return owner
        }
        let combo = liveCombo(for: key)
        if SlotKeys.usesShared(combo, modifier: liveModifier),
           let use = StandardShortcuts.use(modifier: liveModifier, key: key) {
            return use
        }
        guard let hotkey = Hotkey.parse(combo) else { return nil }
        switch HotkeyManager.shared.conflict(for: hotkey) {
        case .system: return "used by macOS"
        case .otherApp: return "used by another app"
        case nil: return nil
        }
    }

    private func populate(from slot: Slot?) {
        guard let slot else { return }
        nameField.stringValue = slot.label ?? ""
        let key = SlotKeys.key(of: slot.hotkey)
        keyPopup.selectItem(at: keyPopup.indexOfItem(withRepresentedObject: key))
        let kind = Kind(rawValue: slot.action.type) ?? .app
        kindPopup.selectItem(at: kindPopup.indexOfItem(withRepresentedObject: kind.rawValue))
        targets[kind] = slot.action.target ?? slot.action.body ?? ""
        commandField.stringValue = targets[.command] ?? ""
    }

    // MARK: - Actions

    @objc private func kindChanged() {
        appButton.isHidden = kind != .app
        commandField.isHidden = kind != .command
        scriptButton.isHidden = kind != .script
        form?.setTitle(kind.targetTitle, forRow: Self.targetRow)
        updatePickerTitles()
    }

    @objc private func chooseApp() {
        let panel = NSOpenPanel()
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowedContentTypes = [.application]
        if panel.runModal() == .OK, let url = panel.url {
            targets[.app] = url.path
            updatePickerTitles()
        }
    }

    @objc private func chooseScript() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.shellScript] + ["sh", "zsh", "bash", "command"]
            .compactMap { UTType(filenameExtension: $0) }
        if panel.runModal() == .OK, let url = panel.url {
            targets[.script] = url.path
            updatePickerTitles()
        }
    }

    /// App button shows the app's icon and name; script button the file name.
    private func updatePickerTitles() {
        let app = targets[.app] ?? ""
        if FileManager.default.fileExists(atPath: app) {
            let icon = NSWorkspace.shared.icon(forFile: app)
            icon.size = NSSize(width: 16, height: 16)
            appButton.image = icon
            appButton.title = SlotDescription.appName(atPath: app)
        } else {
            appButton.image = nil
            appButton.title = "Choose App…"
        }
        let script = targets[.script] ?? ""
        if original?.action.body != nil, script == original?.action.body {
            scriptButton.title = "Inline script (edit in Advanced)"
        } else {
            scriptButton.title = script.isEmpty ? "Choose Script…" : (script as NSString)
                .lastPathComponent
        }
    }

    @objc private func cancel() {
        finish(with: nil)
    }

    @objc private func save() {
        targets[.command] = commandField.stringValue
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
        guard let hotkey = Hotkey.parse(combo),
              HotkeyManager.shared.conflict(for: hotkey) == nil else {
            errorLabel.stringValue = "\(Hotkey.symbols(for: combo)) is already in use"
            return nil
        }
        let target = (targets[kind] ?? "").trimmingCharacters(in: .whitespaces)
        guard !target.isEmpty else {
            errorLabel.stringValue = switch kind {
            case .app: "Choose an app"
            case .command: "Type a command"
            case .script: "Choose a script"
            }
            return nil
        }
        let name = nameField.stringValue.trimmingCharacters(in: .whitespaces)
        return Slot(
            id: original?.id ?? Self.makeID(name: name, key: key),
            hotkey: combo,
            label: name.isEmpty ? nil : name,
            action: action(target: target)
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

    /// The combo as it will be once saved (with General's current Hotkey).
    private func liveCombo(for key: String) -> String {
        SlotKeys.retarget(combo(for: key), from: modifier, to: liveModifier)
    }

    /// Keeps the original action's extras (name, interpreter, an inline script
    /// body) unless the kind or target changed.
    private func action(target: String) -> SlotAction {
        guard var action = original?.action, action.type == kind.rawValue else {
            return SlotAction(type: kind.rawValue, target: target)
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
