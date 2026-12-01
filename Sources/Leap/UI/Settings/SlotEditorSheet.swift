import AppKit
import UniformTypeIdentifiers

/// Modal sheet for adding or editing a single slot. Calls `completion` with the
/// resulting slot on save, or nil on cancel.
@MainActor
final class SlotEditorSheet: NSWindowController {
    private let titleLabel = NSTextField(labelWithString: "")
    private let nameField = NSTextField()
    private let hotkeyField = NSTextField()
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
    private var completion: ((Slot?) -> Void)?

    convenience init(slot: Slot?) {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 460, height: 300),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        self.init(window: window, editingID: slot?.id)
        build()
        populate(from: slot)
        typeChanged()
    }

    private init(window: NSWindow, editingID: String?) {
        self.editingID = editingID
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
        hotkeyField.placeholderString = "alt+1"
        nameField.placeholderString = "Optional"
        for control: NSView in [nameField, hotkeyField, typeControl, appButton] {
            SettingsStyle.sized(control)
        }
        for field in [nameField, hotkeyField, targetField] {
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
            ("Hotkey", hotkeyField),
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

    private func populate(from slot: Slot?) {
        guard let slot else { return }
        nameField.stringValue = slot.label ?? ""
        hotkeyField.stringValue = slot.hotkey
        typeControl.selectedSegment = Self.types.firstIndex(of: slot.action.type) ?? 0
        targetField.stringValue = slot.action.target ?? slot.action.body ?? ""
    }

    // MARK: - Actions

    @objc private func typeChanged() {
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

    private func buildSlot() -> Slot? {
        let hotkey = hotkeyField.stringValue.trimmingCharacters(in: .whitespaces)
        guard Hotkey.parse(hotkey) != nil else {
            errorLabel.stringValue = "Invalid hotkey"
            return nil
        }
        let target = targetField.stringValue.trimmingCharacters(in: .whitespaces)
        guard !target.isEmpty else {
            errorLabel.stringValue = selectedType == "app" ? "Choose an app" : "This field is required"
            return nil
        }
        let name = nameField.stringValue.trimmingCharacters(in: .whitespaces)
        let action = SlotAction(type: selectedType, target: target)
        return Slot(
            id: editingID ?? Self.makeID(name: name, hotkey: hotkey),
            hotkey: hotkey,
            label: name.isEmpty ? nil : name,
            action: action
        )
    }

    private func finish(with slot: Slot?) {
        if let window, let parent = window.sheetParent {
            parent.endSheet(window)
        }
        completion?(slot)
        completion = nil
    }

    private static func makeID(name: String, hotkey: String) -> String {
        let base = name.isEmpty ? hotkey : name
        let slug = base.lowercased().filter { $0.isLetter || $0.isNumber }
        return slug.isEmpty ? "slot-\(UInt(bitPattern: hotkey.hashValue) % 100_000)" : slug
    }
}
