import AppKit
import UniformTypeIdentifiers

/// Advanced page: config file tools, raw TOML editing (in a sheet, only when
/// asked for), and the logs.
@MainActor
final class AdvancedSettingsView: NSView {
    /// Called after the config file was replaced (import) or should be re-read
    /// (reload), so the window and the app pick it up.
    var onConfigReplaced: (() -> Void)?

    /// Supplies the config as currently shown (including unsaved edits) for
    /// the TOML editor to start from.
    var currentConfig: (() -> Config)?

    private var consoleController: ConsoleWindowController?
    private var tomlSheet: TOMLEditorSheet?

    override init(frame: NSRect) {
        super.init(frame: frame)
        build()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("not supported")
    }

    private func build() {
        let fileButtons = NSStackView(views: [
            SettingsStyle.button("Open Folder", target: self, action: #selector(openFolder)),
            SettingsStyle.button("Import…", target: self, action: #selector(importConfig)),
            SettingsStyle.button("Export…", target: self, action: #selector(exportConfig)),
            SettingsStyle.button("Reload", target: self, action: #selector(reloadConfig)),
        ])
        fileButtons.spacing = 6
        let tools = FormGroup(rows: [
            ("Config file", fileButtons),
            (
                "Edit config as TOML",
                SettingsStyle.button("Edit…", target: self, action: #selector(editTOML))
            ),
            ("Logs", SettingsStyle.button("Show Logs…", target: self, action: #selector(showLogs))),
        ])
        SettingsStyle.layoutPage(self, [
            SettingsStyle.header("Advanced"),
            tools,
            SettingsStyle
                .footnote(
                    "Your settings live in ~/.config/leap/config.toml. Import and export let you share them."
                ),
        ])
    }

    @objc private func editTOML() {
        guard let window else { return }
        let config = currentConfig?() ?? ConfigStore.load()
        let text = (try? ConfigStore.serialize(config)) ?? ConfigStore.rawText()
        let sheet = TOMLEditorSheet(text: text)
        tomlSheet = sheet
        sheet.present(over: window) { [weak self] saved in
            self?.tomlSheet = nil
            if saved {
                self?.onConfigReplaced?()
            }
        }
    }

    @objc private func openFolder() {
        NSWorkspace.shared.open(ConfigStore.directory)
    }

    @objc private func reloadConfig() {
        onConfigReplaced?()
    }

    @objc private func importConfig() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.init(filenameExtension: "toml")!, .plainText]
        panel.allowsMultipleSelection = false
        panel.message = "Choose a Leap config to import (your current one is backed up)."
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try ConfigStore.import(from: url)
            onConfigReplaced?()
        } catch {
            presentError("Import failed", error)
        }
    }

    @objc private func exportConfig() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.init(filenameExtension: "toml")!]
        panel.nameFieldStringValue = "leap-config.toml"
        panel.message = "Export your config to share it."
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try ConfigStore.export(to: url)
        } catch {
            presentError("Export failed", error)
        }
    }

    @objc private func showLogs() {
        if consoleController == nil {
            consoleController = ConsoleWindowController()
        }
        consoleController?.showWindow(nil)
        consoleController?.window?.makeKeyAndOrderFront(nil)
    }

    private func presentError(_ title: String, _ error: Error) {
        Log.app.error("\(title): \(error.localizedDescription)")
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = error.localizedDescription
        alert.alertStyle = .warning
        if let window {
            alert.beginSheetModal(for: window)
        } else {
            alert.runModal()
        }
    }
}
