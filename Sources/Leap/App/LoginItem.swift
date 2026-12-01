import ServiceManagement

/// Launch-at-login via the modern ServiceManagement API (macOS 13+).
///
/// Only the bundled `.app` (see Scripts/bundle.sh) may register. Called from the
/// bare SPM binary, register() doesn't throw: it adds that executable as a login
/// item, and at the next login macOS opens it in Terminal with the logs showing.
/// Unregistering stays allowed so a bare build can remove an entry like that.
@MainActor
enum LoginItem {
    static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    /// True when running from a `.app` bundle rather than the bare SPM binary.
    static var isAvailable: Bool {
        Bundle.main.bundleURL.pathExtension == "app"
    }

    static func setEnabled(_ enabled: Bool) {
        if enabled, !isAvailable {
            Log.login
                .error("start-at-login needs the bundled Leap.app; not registering the bare binary")
            return
        }
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            Log.login.info("start-at-login \(enabled ? "enabled" : "disabled")")
        } catch {
            Log.login
                .error(
                    "failed to \(enabled ? "enable" : "disable"): \(error)"
                )
        }
    }
}
