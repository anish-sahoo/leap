import AppKit

/// General page: where commands run, plus the cheat sheet preferences.
@MainActor
final class GeneralSettingsView: NSView {
    /// Called when the Hotkey (shared modifier) choice changes, before saving.
    var onTriggerChange: ((String) -> Void)?

    private let terminalPopup = NSPopUpButton()
    private let terminalCommandField = NSTextField()
    private let enabledSwitch = NSSwitch()
    private let triggerPopup = NSPopUpButton()
    private let positionPopup = NSPopUpButton()
    private let orientationPopup = NSPopUpButton()
    private let delayField = NSTextField()
    private var commandsGroup: FormGroup?

    private let terminalTitles: [String: String] = [
        "auto": "Automatic", "terminal": "Terminal", "iterm2": "iTerm2", "ghostty": "Ghostty",
        "warp": "Warp", "kitty": "kitty", "alacritty": "Alacritty", "custom": "Custom",
    ]
    /// ⌘ and ⇧ aren't offered: most ⌘ keys are app shortcuts and ⇧ + a key
    /// types text, so almost nothing would be left for slots.
    private let triggers = [("Option ⌥", "alt"), ("Control ⌃", "ctrl")]
    private let positions = [
        "center", "top", "bottom", "left", "right",
        "top-left", "top-right", "bottom-left", "bottom-right",
    ]
    private let orientations = [("Vertical list", "vertical"), ("Horizontal row", "horizontal")]

    override init(frame: NSRect) {
        super.init(frame: frame)
        build()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("not supported")
    }

    // MARK: - Sync

    func load(_ config: Config) {
        select(terminalPopup, value: config.terminal ?? "auto")
        terminalCommandField.stringValue = config.terminalCommand ?? ""
        enabledSwitch.state = (config.cheatsheet?.enabled ?? true) ? .on : .off
        select(triggerPopup, value: config.cheatsheet?.trigger ?? "alt")
        select(positionPopup, value: config.cheatsheet?.position ?? "center")
        select(orientationPopup, value: config.cheatsheet?.orientation ?? "vertical")
        delayField.stringValue = String(config.cheatsheet?.delayMs ?? 150)
        updateEnabledStates()
    }

    /// The shared modifier currently picked (e.g. "alt").
    var trigger: String {
        value(of: triggerPopup) ?? "alt"
    }

    func apply(to config: inout Config) {
        config.cheatsheet = CheatsheetConfig(
            trigger: value(of: triggerPopup),
            position: value(of: positionPopup),
            orientation: value(of: orientationPopup),
            delayMs: Int(delayField.stringValue) ?? 150,
            enabled: enabledSwitch.state == .on
        )
        config.terminal = value(of: terminalPopup)
        let custom = terminalCommandField.stringValue.trimmingCharacters(in: .whitespaces)
        config.terminalCommand = custom.isEmpty ? nil : custom
    }

    // MARK: - Layout

    private func build() {
        configureControls()
        buildGroups()
    }

    private func configureControls() {
        fill(
            terminalPopup,
            TerminalApp.allCases.map { (terminalTitles[$0.rawValue] ?? $0.rawValue, $0.rawValue) }
        )
        fill(triggerPopup, triggers)
        fill(
            positionPopup,
            positions.map { ($0.replacingOccurrences(of: "-", with: " ").capitalized, $0) }
        )
        fill(orientationPopup, orientations)
        triggerPopup.target = self
        triggerPopup.action = #selector(triggerChanged)
        terminalPopup.target = self
        terminalPopup.action = #selector(updateEnabledStates)
        enabledSwitch.target = self
        enabledSwitch.action = #selector(updateEnabledStates)

        terminalCommandField.placeholderString = "wezterm start -- {cmd}"
        delayField.placeholderString = "150"
        for control: NSView in [
            terminalPopup, terminalCommandField, triggerPopup, positionPopup, orientationPopup,
            delayField,
        ] {
            SettingsStyle.sized(control)
        }
        SettingsStyle.singleLine(terminalCommandField)
        SettingsStyle.singleLine(delayField)
    }

    private func buildGroups() {
        let shortcuts = FormGroup(rows: [("Hotkey", triggerPopup)])
        let cheatsheet = FormGroup(rows: [
            ("Show cheat sheet", enabledSwitch),
            ("Position", positionPopup),
            ("Layout", orientationPopup),
            ("Delay before showing (ms)", delayField),
        ])
        let commands = FormGroup(rows: [
            ("Terminal app", terminalPopup),
            ("Custom command", terminalCommandField),
        ])
        commandsGroup = commands
        SettingsStyle.layoutPage(self, [
            SettingsStyle.header("Shortcuts"),
            shortcuts,
            SettingsStyle.footnote(
                "Press it with a slot's key to jump to that slot, e.g. ⌥ 1. Hold it on its own to see the cheat sheet."
            ),
            SettingsStyle.header("Cheat Sheet"),
            cheatsheet,
            SettingsStyle.header("Commands"),
            commands,
            SettingsStyle.footnote(
                "Slots that run a command open it here. For Custom, {cmd} in your command is replaced with it."
            ),
        ])
    }

    @objc private func triggerChanged() {
        onTriggerChange?(trigger)
    }

    @objc private func updateEnabledStates() {
        commandsGroup?.setRowHidden(1, value(of: terminalPopup) != "custom")
        let cheatsheetOn = enabledSwitch.state == .on
        for control: NSControl in [positionPopup, orientationPopup, delayField] {
            control.isEnabled = cheatsheetOn
        }
    }

    // MARK: - Popup helpers (title shown, raw config value stored)

    private func fill(_ popup: NSPopUpButton, _ items: [(String, String)]) {
        popup.removeAllItems()
        for (title, value) in items {
            popup.addItem(withTitle: title)
            popup.lastItem?.representedObject = value
        }
    }

    /// Selects `value`. A value set in TOML that the menu doesn't offer (e.g.
    /// trigger = "cmd") is added and shown rather than silently replaced.
    private func select(_ popup: NSPopUpButton, value: String) {
        let raw = value.lowercased()
        if popup.indexOfItem(withRepresentedObject: raw) < 0 {
            popup.addItem(withTitle: raw.capitalized)
            popup.lastItem?.representedObject = raw
        }
        popup.selectItem(at: popup.indexOfItem(withRepresentedObject: raw))
    }

    private func value(of popup: NSPopUpButton) -> String? {
        popup.selectedItem?.representedObject as? String
    }
}
