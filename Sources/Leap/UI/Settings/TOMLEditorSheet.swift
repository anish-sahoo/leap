import AppKit

/// Sheet for editing the config file as raw TOML. Opened from Advanced only, so
/// regular users never see the file unless they ask for it. Saving writes the
/// file and applies it right away; invalid TOML is never saved.
@MainActor
final class TOMLEditorSheet: NSWindowController {
    private let editor = TOMLTabView()
    private var completion: ((Bool) -> Void)?

    convenience init(text: String) {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 640, height: 480),
            styleMask: [.titled, .resizable],
            backing: .buffered,
            defer: false
        )
        window.minSize = NSSize(width: 480, height: 320)
        self.init(window: window)
        build()
        editor.setText(text)
    }

    /// `completion` gets true after a successful save, false on cancel.
    func present(over parent: NSWindow, completion: @escaping (Bool) -> Void) {
        self.completion = completion
        parent.beginSheet(window!)
    }

    private func build() {
        guard let content = window?.contentView else { return }
        let page = NSView()
        page.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(page)

        let cancel = SettingsStyle.button("Cancel", target: self, action: #selector(cancel))
        cancel.keyEquivalent = "\u{1b}"
        let save = SettingsStyle.button(
            "Save",
            prominent: true,
            target: self,
            action: #selector(save)
        )
        // Return belongs to the text editor here; save with ⌘Return instead.
        save.keyEquivalentModifierMask = .command
        let buttons = SettingsStyle.buttonRow([cancel, save])
        content.addSubview(buttons)

        SettingsStyle.layoutPage(page, [
            SettingsStyle.header("Edit Config File"),
            SettingsStyle.footnote(
                "This is ~/.config/leap/config.toml. Saving applies it right away; invalid TOML isn't saved."
            ),
            editor,
        ], fill: editor)
        NSLayoutConstraint.activate([
            page.topAnchor.constraint(equalTo: content.topAnchor),
            page.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            page.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            page.bottomAnchor.constraint(equalTo: buttons.topAnchor),
            buttons.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20),
            buttons.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -16),
        ])
    }

    @objc private func cancel() {
        finish(saved: false)
    }

    @objc private func save() {
        do {
            try ConfigStore.writeRaw(editor.text)
            finish(saved: true)
        } catch {
            // The editor's status line already lists the problems.
            NSSound.beep()
        }
    }

    private func finish(saved: Bool) {
        if let window, let parent = window.sheetParent {
            parent.endSheet(window)
        }
        completion?(saved)
        completion = nil
    }
}
