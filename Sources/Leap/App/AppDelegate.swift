import AppKit
import Carbon.HIToolbox

/// Menu-bar-resident app: loads config, registers global hotkeys, and runs the
/// launch/focus/cycle behavior (or a script/command) when one is pressed.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private var accessibilityItem: NSMenuItem?
    private var config = Config.starter
    private var settingsController: SettingsWindowController?
    private let dispatcher = ActionDispatcher(windows: AXWindowController())
    private let cheatsheet = CheatsheetController()

    func applicationDidFinishLaunching(_: Notification) {
        // Accessory = lives in the menu bar, no Dock icon, doesn't steal focus.
        NSApp.setActivationPolicy(.accessory)

        if AppMover.moveIfNeeded() {
            NSApp.terminate(nil)
            return
        }

        let hasCompletedOnboarding = FileManager.default
            .fileExists(atPath: ConfigStore.fileURL.path)

        setupStatusItem()
        HotkeyManager.shared.start()
        cheatsheet.onActivateSlot = { [weak self] slot in
            Log.app.info("clicked \(slot.hotkey) -> \(slot.displayName)")
            self?.dispatcher.perform(slot.action, label: slot.displayName)
        }
        cheatsheet.onOpenSettings = { [weak self] in self?.editConfig() }
        cheatsheet.start()

        let isTrusted = Accessibility.isTrusted
        if Accessibility.shouldRequestOnLaunch(
            isTrusted: isTrusted,
            hasCompletedOnboarding: hasCompletedOnboarding
        ) {
            _ = Accessibility.requestIfNeeded()
            Log.app.info("accessibility permission requested")
        } else if isTrusted {
            Log.app.info("accessibility: granted")
        } else {
            Log.app.debug("accessibility not granted; use the menu item to open System Settings")
        }

        reload()

        // Dev preview: show the cheat sheet on launch (no Option needed).
        if ProcessInfo.processInfo.environment["LEAP_DEBUG_SHOW_CHEATSHEET"] == "1" {
            cheatsheet.previewNow()
        }
        // Dev preview: open Settings on a page, e.g. LEAP_DEBUG_OPEN_SETTINGS=slots.
        if let page = ProcessInfo.processInfo.environment["LEAP_DEBUG_OPEN_SETTINGS"] {
            editConfig()
            settingsController?.show(pageNamed: page)
        }
    }

    // MARK: - Menu bar

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.title = "⌥"

        let menu = NSMenu()
        menu.addItem(withTitle: "Settings…", action: #selector(editConfig), keyEquivalent: ",")
            .target = self
        accessibilityItem = menu.addItem(
            withTitle: "Accessibility Access",
            action: #selector(openAccessibility),
            keyEquivalent: ""
        )
        accessibilityItem?.target = self
        let loginItem = menu.addItem(
            withTitle: "Start at Login",
            action: #selector(toggleLoginItem),
            keyEquivalent: ""
        )
        loginItem.target = self
        loginItem.state = LoginItem.isEnabled ? .on : .off
        menu.addItem(.separator())
        menu.addItem(withTitle: "About Leap", action: #selector(showAbout), keyEquivalent: "")
            .target = self
        menu.addItem(withTitle: "Quit Leap", action: #selector(quit), keyEquivalent: "q")
            .target = self
        menu.delegate = self
        statusItem.menu = menu
    }

    /// Refresh the Accessibility item each time the menu opens: a checkmark when
    /// Leap has access, otherwise a prompt to allow it.
    func menuNeedsUpdate(_: NSMenu) {
        let trusted = Accessibility.isTrusted
        accessibilityItem?.state = trusted ? .on : .off
        accessibilityItem?.title = trusted ? "Accessibility Access" : "Allow Accessibility Access…"
    }

    // MARK: - Actions

    @objc private func reload() {
        HotkeyManager.shared.reset()
        config = ConfigStore.load()

        for slot in config.slots {
            guard let hotkey = Hotkey.parse(slot.hotkey) else {
                Log.app.warning("could not parse hotkey '\(slot.hotkey)' for slot '\(slot.id)'")
                continue
            }
            let label = slot.displayName
            let combo = slot.hotkey
            let action = slot.action
            let ok = HotkeyManager.shared.register(hotkey) { [weak self] in
                self?.cheatsheet.dismiss()
                Log.app.info("fired \(combo) -> \(label)")
                self?.dispatcher.perform(action, label: label)
            }
            Log.app.info("bound \(combo) -> \(label) \(ok ? "✓" : "✗ (in use?)")")
        }

        dispatcher.terminal = TerminalApp(config.terminal)
        dispatcher.terminalCommand = config.terminalCommand
        registerSettingsHotkey()
        cheatsheet.configure(config.cheatsheet)
        cheatsheet.update(slots: config.slots)
        Log.app.info("ready — \(config.slots.count) slots")
    }

    /// Built-in shortcut (shared modifier + comma, e.g. ⌥ ,) that opens settings;
    /// the cheat sheet shows it too.
    private func registerSettingsHotkey() {
        let modifiers = Hotkey.parse(SlotKeys.combo(
            modifier: config.cheatsheet?.trigger ?? "alt",
            key: "1"
        ))?
            .modifiers ?? UInt32(optionKey)
        let hotkey = Hotkey(keyCode: UInt32(kVK_ANSI_Comma), modifiers: modifiers)
        HotkeyManager.shared.register(hotkey) { [weak self] in
            self?.cheatsheet.dismiss()
            self?.editConfig()
        }
    }

    @objc private func editConfig() {
        if settingsController == nil {
            settingsController = SettingsWindowController()
            settingsController?.onSaved = { [weak self] in self?.reload() }
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsController?.showWindow(nil)
        settingsController?.window?.makeKeyAndOrderFront(nil)
    }

    @objc private func showAbout() {
        editConfig()
        settingsController?.show(pageNamed: "about")
    }

    @objc private func openAccessibility() {
        if Accessibility.isTrusted {
            Log.app.info("accessibility already granted")
        }
        Accessibility.openSettings()
    }

    @objc private func toggleLoginItem(_ sender: NSMenuItem) {
        let newValue = !LoginItem.isEnabled
        LoginItem.setEnabled(newValue)
        sender.state = LoginItem.isEnabled ? .on : .off
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
