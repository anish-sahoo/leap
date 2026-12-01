import Foundation

/// Plain-English summary of what a slot does, for the Slots list.
enum SlotDescription {
    static func text(for slot: Slot) -> String {
        let target = slot.action.target ?? ""
        switch slot.action.type {
        case "app":
            guard FileManager.default.fileExists(atPath: target) else {
                return "App not found: \(target)"
            }
            return "Opens \(appName(atPath: target))"
        case "command":
            return "Runs “\(target)” in the terminal"
        case "script":
            if slot.action.body != nil {
                return "Runs an inline script"
            }
            return "Runs \((target as NSString).lastPathComponent)"
        default:
            return target
        }
    }

    /// "/Applications/Google Chrome.app" -> "Google Chrome"
    static func appName(atPath path: String) -> String {
        FileManager.default.displayName(atPath: path)
            .replacingOccurrences(of: ".app", with: "")
    }
}
