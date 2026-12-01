/// Common Mac shortcuts that live in apps' menus (or text fields, or the
/// terminal). macOS can't report these, so they're listed here to keep slots
/// from taking them. Keyed by the shared modifier, then the key.
enum StandardShortcuts {
    /// Why `key` with `modifier` (e.g. "cmd", "s") is taken, or nil.
    static func use(modifier: String, key: String) -> String? {
        switch modifier {
        case "cmd", "command":
            if let name = command[key] {
                return "\(name) in most apps"
            }
            return key.count == 1 && key.first?.isNumber == true ? "switches tabs in browsers" : nil
        case "ctrl", "control":
            return control[key]
        case "shift":
            // ⇧ + a letter or digit just types a character.
            return key.count == 1 ? "types text" : nil
        default:
            return nil
        }
    }

    private static let command = [
        "a": "Select All", "b": "Bold", "c": "Copy", "d": "Duplicate", "e": "Use for Find",
        "f": "Find", "g": "Find Next", "h": "Hide", "i": "Italic", "j": "Jump to Selection",
        "k": "Add Link", "l": "Go to Address", "m": "Minimize", "n": "New", "o": "Open",
        "p": "Print", "q": "Quit", "r": "Reload", "s": "Save", "t": "New Tab",
        "u": "Underline", "v": "Paste", "w": "Close", "x": "Cut", "y": "History", "z": "Undo",
        "0": "Actual Size",
    ]

    private static let control = [
        "a": "start of line in text", "e": "end of line in text", "b": "back a character",
        "f": "forward a character", "n": "next line", "p": "previous line",
        "d": "delete forward", "h": "delete backward", "k": "delete to end of line",
        "o": "insert line", "t": "swap characters", "v": "page down",
        "c": "stops programs in Terminal", "z": "pauses programs in Terminal",
        "r": "searches history in Terminal", "l": "clears Terminal",
        "u": "clears the line in Terminal",
        "w": "deletes a word in Terminal",
    ]
}
