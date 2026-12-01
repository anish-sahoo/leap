import Carbon.HIToolbox

/// Parses a combo string like "alt+shift+3" into a Carbon keycode + modifier mask.
struct Hotkey: Hashable {
    let keyCode: UInt32
    let modifiers: UInt32

    static func parse(_ string: String) -> Hotkey? {
        let parts = string.lowercased()
            .split(separator: "+")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        guard !parts.isEmpty else { return nil }

        var modifiers: UInt32 = 0
        var keyToken: String?

        for part in parts {
            switch part {
            case "alt", "opt", "option": modifiers |= UInt32(optionKey)
            case "cmd", "command": modifiers |= UInt32(cmdKey)
            case "ctrl", "control": modifiers |= UInt32(controlKey)
            case "shift": modifiers |= UInt32(shiftKey)
            default: keyToken = part
            }
        }

        guard let token = keyToken, let code = keyCode(for: token) else { return nil }
        return Hotkey(keyCode: code, modifiers: modifiers)
    }

    /// Render a combo as menu-style symbols with a space before the key, e.g.
    /// "alt+1" -> "⌥ 1", "cmd+shift+3" -> "⇧⌘ 3". Modifiers are ordered ⌃⌥⇧⌘ per
    /// macOS convention.
    static func symbols(for combo: String) -> String {
        let symbolByModifier = [
            "ctrl": "⌃", "control": "⌃",
            "alt": "⌥", "opt": "⌥", "option": "⌥",
            "shift": "⇧",
            "cmd": "⌘", "command": "⌘",
        ]
        let order = ["⌃", "⌥", "⇧", "⌘"]
        var mods: Set<String> = []
        var key = ""
        for part in combo.lowercased().split(separator: "+")
            .map({ $0.trimmingCharacters(in: .whitespaces) }) {
            if let symbol = symbolByModifier[part] {
                mods.insert(symbol)
            } else {
                key = part.uppercased()
            }
        }
        let modifiers = order.filter { mods.contains($0) }.joined()
        return [modifiers, key].filter { !$0.isEmpty }.joined(separator: " ")
    }

    /// Digits, letters and F1–F12 (see SlotKeys.available).
    private static func keyCode(for token: String) -> UInt32? {
        keyCodes[token].map(UInt32.init)
    }

    private static let keyCodes: [String: Int] = [
        "0": kVK_ANSI_0, "1": kVK_ANSI_1, "2": kVK_ANSI_2, "3": kVK_ANSI_3,
        "4": kVK_ANSI_4, "5": kVK_ANSI_5, "6": kVK_ANSI_6, "7": kVK_ANSI_7,
        "8": kVK_ANSI_8, "9": kVK_ANSI_9,
        "a": kVK_ANSI_A, "b": kVK_ANSI_B, "c": kVK_ANSI_C, "d": kVK_ANSI_D,
        "e": kVK_ANSI_E, "f": kVK_ANSI_F, "g": kVK_ANSI_G, "h": kVK_ANSI_H,
        "i": kVK_ANSI_I, "j": kVK_ANSI_J, "k": kVK_ANSI_K, "l": kVK_ANSI_L,
        "m": kVK_ANSI_M, "n": kVK_ANSI_N, "o": kVK_ANSI_O, "p": kVK_ANSI_P,
        "q": kVK_ANSI_Q, "r": kVK_ANSI_R, "s": kVK_ANSI_S, "t": kVK_ANSI_T,
        "u": kVK_ANSI_U, "v": kVK_ANSI_V, "w": kVK_ANSI_W, "x": kVK_ANSI_X,
        "y": kVK_ANSI_Y, "z": kVK_ANSI_Z,
        "f1": kVK_F1, "f2": kVK_F2, "f3": kVK_F3, "f4": kVK_F4,
        "f5": kVK_F5, "f6": kVK_F6, "f7": kVK_F7, "f8": kVK_F8,
        "f9": kVK_F9, "f10": kVK_F10, "f11": kVK_F11, "f12": kVK_F12,
    ]
}
