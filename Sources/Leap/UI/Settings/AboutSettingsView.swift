import AppKit

/// About page: version, credits, and where to report bugs.
@MainActor
final class AboutSettingsView: NSView {
    private static let repo = URL(string: "https://github.com/anish-sahoo/leap")!

    override init(frame: NSRect) {
        super.init(frame: frame)
        build()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("not supported")
    }

    private func build() {
        let icon = NSImageView(image: NSApp.applicationIconImage ?? NSImage())
        icon.widthAnchor.constraint(equalToConstant: 96).isActive = true
        icon.heightAnchor.constraint(equalToConstant: 96).isActive = true
        let name = NSTextField(labelWithString: "Leap")
        name.font = .systemFont(ofSize: 22, weight: .semibold)
        let version = NSTextField(labelWithString: "Version \(appVersion)")
        version.textColor = .secondaryLabelColor
        version.isSelectable = true
        let tagline = NSTextField(labelWithString: "Leap between windows on macOS")
        tagline.textColor = .secondaryLabelColor

        let report = SettingsStyle.button(
            "Report an Issue…",
            target: self,
            action: #selector(reportIssue)
        )
        let source = SettingsStyle.button(
            "View on GitHub",
            target: self,
            action: #selector(openRepo)
        )
        for button in [report, source] {
            SettingsStyle.sized(button, width: 160)
        }
        let links = FormGroup(rows: [
            ("Found a bug or have an idea?", report),
            ("Source code", source),
        ])
        let credits = SettingsStyle.footnote(
            "Made by Anish Sahoo. Open source under the MIT License."
        )
        credits.alignment = .center

        let header = NSStackView(views: [icon, name, version, tagline])
        header.orientation = .vertical
        header.spacing = 4
        header.setCustomSpacing(12, after: icon)

        let stack = NSStackView(views: [header, links, credits])
        stack.orientation = .vertical
        stack.spacing = 24
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            links.widthAnchor.constraint(equalTo: stack.widthAnchor),
            credits.widthAnchor.constraint(equalTo: stack.widthAnchor),
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 32),
            stack.centerXAnchor.constraint(equalTo: centerXAnchor),
            stack.widthAnchor.constraint(equalToConstant: 480),
        ])
    }

    @objc private func reportIssue() {
        NSWorkspace.shared.open(Self.repo.appendingPathComponent("issues/new"))
    }

    @objc private func openRepo() {
        NSWorkspace.shared.open(Self.repo)
    }
}
