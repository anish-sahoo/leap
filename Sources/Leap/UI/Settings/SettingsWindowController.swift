import AppKit

/// Settings window: General, Slots, Advanced and About as icon tabs in a
/// preferences-style toolbar, with Revert and Save at the bottom right.
@MainActor
final class SettingsWindowController: NSWindowController, NSToolbarDelegate {
    /// Called after a successful save so the app can re-bind hotkeys.
    var onSaved: (() -> Void)?

    enum Page: Int, CaseIterable {
        case general, slots, advanced, about

        var identifier: NSToolbarItem.Identifier {
            NSToolbarItem.Identifier("page.\(rawValue)")
        }

        var symbol: String {
            switch self {
            case .general: "gearshape"
            case .slots: "square.grid.2x2"
            case .advanced: "gearshape.2"
            case .about: "info.circle"
            }
        }

        var title: String {
            switch self {
            case .general: "General"
            case .slots: "Slots"
            case .advanced: "Advanced"
            case .about: "About"
            }
        }

        /// About has nothing to save.
        var hasSettings: Bool {
            self != .about
        }
    }

    private let container = NSView()
    private let generalView = GeneralSettingsView()
    private let slotsView = SlotsSettingsView()
    private let advancedView = AdvancedSettingsView()
    private let aboutView = AboutSettingsView()
    private var pages: [Page: NSView] {
        [.general: generalView, .slots: slotsView, .advanced: advancedView, .about: aboutView]
    }

    private var buttonRow: NSStackView?
    private var addSlotButton: NSButton?
    private weak var saveButton: NSButton?
    private var current: Page = .general
    private var version = 1
    /// General ▸ Hotkey as loaded; slots using it follow a change on save.
    private var loadedTrigger = "alt"
    private var keyMonitor: Any?

    init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 660, height: 660),
            styleMask: [.titled, .closable, .resizable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.toolbarStyle = .preference
        window.minSize = NSSize(width: 600, height: 480)
        window.isReleasedWhenClosed = false
        super.init(window: window)
        build()
        loadFromDisk()
        window.center()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("not supported")
    }

    /// Jump to a page by name, e.g. "about".
    func show(pageNamed name: String) {
        guard let page = Page.allCases.first(where: { $0.title.lowercased() == name.lowercased() })
        else { return }
        showPage(page)
    }

    override func showWindow(_ sender: Any?) {
        super.showWindow(sender)
        window?.makeFirstResponder(nil)
        generalView.refreshAccessibility()
    }

    // MARK: - Layout

    private func build() {
        guard let window else { return }
        connectPages()

        let revertButton = SettingsStyle.button(
            "Revert",
            target: self,
            action: #selector(loadFromDisk)
        )
        let saveButton = SettingsStyle.button(
            "Save",
            prominent: true,
            target: self,
            action: #selector(save)
        )
        self.saveButton = saveButton
        let row = SettingsStyle.buttonRow([revertButton, saveButton])
        container.addSubview(row)
        buttonRow = row
        let add = slotsView.makeAddButton()
        add.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(add)
        addSlotButton = add

        for page in Page.allCases {
            guard let view = pages[page] else { continue }
            view.translatesAutoresizingMaskIntoConstraints = false
            container.addSubview(view)
            NSLayoutConstraint.activate([
                view.topAnchor.constraint(equalTo: container.topAnchor),
                view.leadingAnchor.constraint(equalTo: container.leadingAnchor),
                view.trailingAnchor.constraint(equalTo: container.trailingAnchor),
                view.bottomAnchor.constraint(equalTo: row.topAnchor, constant: -4),
            ])
        }
        NSLayoutConstraint.activate([
            row.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -20),
            row.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -16),
            add.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 24),
            add.centerYAnchor.constraint(equalTo: row.centerYAnchor),
        ])
        window.contentView = container

        let toolbar = NSToolbar(identifier: "LeapSettings")
        toolbar.delegate = self
        toolbar.displayMode = .iconAndLabel
        window.toolbar = toolbar

        installSaveShortcut()
        showPage(.general)
    }

    private func connectPages() {
        // Coming back from System Settings: show the new Accessibility state.
        NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.generalView.refreshAccessibility() }
        }
        generalView.onTriggerChange = { [weak self] trigger in
            self?.slotsView.liveModifier = trigger
        }
        advancedView.currentConfig = { [weak self] in self?.currentConfig() ?? ConfigStore.load() }
        advancedView.onConfigReplaced = { [weak self] in
            self?.loadFromDisk()
            self?.onSaved?()
        }
    }

    /// ⌘S saves (the app has no main menu to carry the shortcut).
    private func installSaveShortcut() {
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command,
                  event.charactersIgnoringModifiers == "s" else { return event }
            let handled = MainActor.assumeIsolated { () -> Bool in
                guard let self, event.window === self.window, self.current.hasSettings
                else { return false }
                self.save()
                return true
            }
            return handled ? nil : event
        }
    }

    // MARK: - Toolbar

    func toolbarDefaultItemIdentifiers(_: NSToolbar) -> [NSToolbarItem.Identifier] {
        Page.allCases.map(\.identifier)
    }

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        toolbarDefaultItemIdentifiers(toolbar)
    }

    func toolbarSelectableItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        toolbarDefaultItemIdentifiers(toolbar)
    }

    func toolbar(
        _: NSToolbar,
        itemForItemIdentifier id: NSToolbarItem.Identifier,
        willBeInsertedIntoToolbar _: Bool
    ) -> NSToolbarItem? {
        guard let page = Page.allCases.first(where: { $0.identifier == id }) else { return nil }
        let item = NSToolbarItem(itemIdentifier: id)
        item.label = page.title
        item.image = NSImage(systemSymbolName: page.symbol, accessibilityDescription: page.title)
        item.tag = page.rawValue
        item.target = self
        item.action = #selector(tabClicked(_:))
        return item
    }

    @objc private func tabClicked(_ sender: NSToolbarItem) {
        guard let page = Page(rawValue: sender.tag) else { return }
        showPage(page)
    }

    private func showPage(_ page: Page) {
        current = page
        for (key, view) in pages {
            view.isHidden = key != page
        }
        buttonRow?.isHidden = !page.hasSettings
        addSlotButton?.isHidden = page != .slots
        window?.toolbar?.selectedItemIdentifier = page.identifier
        window?.title = page.title
        // Don't leave a text field focused (and highlighted) on arrival.
        window?.makeFirstResponder(nil)
    }

    // MARK: - Sync

    @objc private func loadFromDisk() {
        let config = ConfigStore.load()
        version = config.version
        loadedTrigger = config.cheatsheet?.trigger ?? "alt"
        generalView.load(config)
        slotsView.modifier = loadedTrigger
        slotsView.liveModifier = loadedTrigger
        slotsView.load(config.slots)
    }

    private func currentConfig() -> Config {
        let trigger = generalView.trigger
        var config = Config(
            version: version,
            slots: slotsView.slots.map { slot in
                var slot = slot
                slot.hotkey = SlotKeys.retarget(slot.hotkey, from: loadedTrigger, to: trigger)
                return slot
            },
            cheatsheet: nil,
            terminal: nil,
            terminalCommand: nil
        )
        generalView.apply(to: &config)
        return config
    }

    // MARK: - Save

    @objc private func save() {
        do {
            try ConfigStore.save(currentConfig())
            confirmSaved()
            onSaved?()
        } catch {
            guard let window else { return }
            let alert = NSAlert()
            alert.messageText = "Couldn't save settings"
            alert.informativeText = error.localizedDescription
            alert.alertStyle = .warning
            alert.beginSheetModal(for: window)
        }
    }

    /// Briefly relabels the Save button as confirmation.
    private func confirmSaved() {
        saveButton?.title = "Saved"
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
            self?.saveButton?.title = "Save"
        }
    }
}
