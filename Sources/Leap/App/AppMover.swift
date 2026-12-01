import AppKit

/// Offers to move Leap into /Applications when it's launched from anywhere else
/// (the mounted DMG, Downloads, or a translocated copy). A login item pointing at
/// one of those paths stops working once the DMG is ejected or the Mac restarts.
@MainActor
enum AppMover {
    private static let suppressKey = "suppressMoveToApplications"

    /// Returns true when a copy in /Applications is about to launch and this
    /// process should quit.
    static func moveIfNeeded() -> Bool {
        let source = Bundle.main.bundleURL
        guard source.pathExtension == "app",
              !isInApplicationsFolder(source),
              !UserDefaults.standard.bool(forKey: suppressKey)
        else { return false }

        let alert = NSAlert()
        alert.messageText = "Move Leap to the Applications folder?"
        alert.informativeText = "Leap needs to run from Applications to start at login and keep its permissions."
        alert.addButton(withTitle: "Move to Applications")
        alert.addButton(withTitle: "Not Now")
        alert.showsSuppressionButton = true
        alert.suppressionButton?.title = "Don't ask again"
        NSApp.activate(ignoringOtherApps: true)
        let response = alert.runModal()
        guard response == .alertFirstButtonReturn else {
            if alert.suppressionButton?.state == .on {
                UserDefaults.standard.set(true, forKey: suppressKey)
            }
            return false
        }

        let destination = URL(fileURLWithPath: "/Applications")
            .appendingPathComponent(source.lastPathComponent)
        do {
            try install(source, at: destination)
        } catch {
            Log.app.error("move to Applications failed: \(error.localizedDescription)")
            let failure = NSAlert()
            failure.messageText = "Couldn't move Leap to Applications"
            failure.informativeText = "\(error.localizedDescription)\n\n"
                + "Drag Leap into the Applications folder yourself, then open it from there."
            failure.runModal()
            return false
        }
        Log.app.info("moved to \(destination.path); relaunching")
        relaunch(at: destination)
        return true
    }

    private static func isInApplicationsFolder(_ url: URL) -> Bool {
        let path = url.resolvingSymlinksInPath().path
        let folders = ["/Applications/", NSHomeDirectory() + "/Applications/"]
        return folders.contains { path.hasPrefix($0) }
    }

    private static func install(_ source: URL, at destination: URL) throws {
        // Quit an older copy (e.g. started at login) before replacing it.
        let me = ProcessInfo.processInfo.processIdentifier
        if let id = Bundle.main.bundleIdentifier {
            for app in NSRunningApplication.runningApplications(withBundleIdentifier: id)
                where app.processIdentifier != me {
                app.terminate()
            }
        }
        let files = FileManager.default
        if files.fileExists(atPath: destination.path) {
            try files.trashItem(at: destination, resultingItemURL: nil)
        }
        try files.copyItem(at: source, to: destination)
        // Without this, macOS keeps launching the quarantined copy from a
        // randomized read-only path (App Translocation), since Finder didn't move it.
        let xattr = Process()
        xattr.executableURL = URL(fileURLWithPath: "/usr/bin/xattr")
        xattr.arguments = ["-dr", "com.apple.quarantine", destination.path]
        try xattr.run()
        xattr.waitUntilExit()
    }

    /// Opens the new copy once this process has exited, so the two never hold
    /// the same hotkeys at once.
    private static func relaunch(at destination: URL) {
        let pid = ProcessInfo.processInfo.processIdentifier
        let script = "while /bin/kill -0 \(pid) 2>/dev/null; do /bin/sleep 0.1; done; /usr/bin/open \"$1\""
        let shell = Process()
        shell.executableURL = URL(fileURLWithPath: "/bin/sh")
        shell.arguments = ["-c", script, "sh", destination.path]
        try? shell.run()
    }
}
