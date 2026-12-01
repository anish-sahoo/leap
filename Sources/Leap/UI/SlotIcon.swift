import AppKit

/// Icon for a slot: the app's own icon, or an SF Symbol for commands/scripts.
@MainActor
enum SlotIcon {
    static func image(for slot: Slot, size: CGFloat) -> NSImage {
        if slot.action.type == "app", let path = slot.action.target,
           FileManager.default.fileExists(atPath: path) {
            let image = NSWorkspace.shared.icon(forFile: path)
            image.size = NSSize(width: size, height: size)
            return image
        }
        let symbol = switch slot.action.type {
        case "script": "scroll"
        case "command": "terminal"
        default: "app.dashed"
        }
        let config = NSImage.SymbolConfiguration(pointSize: size - 4, weight: .regular)
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
            .withSymbolConfiguration(config)
        return image ?? NSImage()
    }
}
