/// Slot hotkeys are a shared modifier (the "Hotkey" setting, e.g. alt) plus one
/// key per slot. The config stores full combos ("alt+1"); these helpers split
/// and rebuild them so the UI can show and edit just the key.
enum SlotKeys {
    /// Keys a slot can use, grouped for menus (what Hotkey.parse supports).
    static let groups: [[String]] = [
        ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"],
        "abcdefghijklmnopqrstuvwxyz".map(String.init),
        (1 ... 12).map { "f\($0)" },
    ]

    static var available: [String] {
        groups.flatMap(\.self)
    }

    /// The key part of a combo: "alt+1" -> "1".
    static func key(of combo: String) -> String {
        parts(of: combo).last { !modifierNames.keys.contains($0) } ?? ""
    }

    /// Normalized modifiers of a combo: "option+shift+1" -> ["alt", "shift"].
    static func modifiers(of combo: String) -> Set<String> {
        Set(parts(of: combo).compactMap { modifierNames[$0] })
    }

    /// Whether a combo uses exactly the shared modifier (and nothing else).
    static func usesShared(_ combo: String, modifier: String) -> Bool {
        modifiers(of: combo) == modifiers(of: modifier)
    }

    static func combo(modifier: String, key: String) -> String {
        "\(modifier)+\(key)"
    }

    /// Moves a combo from the old shared modifier to a new one. Combos with
    /// other modifiers (hand-written in TOML) are left alone.
    static func retarget(_ combo: String, from old: String, to new: String) -> String {
        guard usesShared(combo, modifier: old) else { return combo }
        return self.combo(modifier: new, key: key(of: combo))
    }

    private static let modifierNames = [
        "alt": "alt", "opt": "alt", "option": "alt",
        "cmd": "cmd", "command": "cmd",
        "ctrl": "ctrl", "control": "ctrl",
        "shift": "shift",
    ]

    private static func parts(of combo: String) -> [String] {
        combo.lowercased()
            .split(separator: "+")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }
}
