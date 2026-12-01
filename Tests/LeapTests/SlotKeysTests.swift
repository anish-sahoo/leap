@testable import Leap
import Testing

@Suite("Slot keys")
struct SlotKeysTests {
    @Test func splitsKeyAndModifiers() {
        #expect(SlotKeys.key(of: "alt+1") == "1")
        #expect(SlotKeys.key(of: "option + shift + 3") == "3")
        #expect(SlotKeys.modifiers(of: "option+shift+3") == ["alt", "shift"])
    }

    @Test func detectsSharedModifier() {
        #expect(SlotKeys.usesShared("opt+2", modifier: "alt"))
        #expect(!SlotKeys.usesShared("alt+shift+2", modifier: "alt"))
        #expect(!SlotKeys.usesShared("cmd+2", modifier: "alt"))
    }

    @Test func everyAvailableKeyParses() {
        for key in SlotKeys.available {
            #expect(Hotkey.parse("alt+\(key)") != nil, "alt+\(key)")
        }
    }

    @Test func symbolsHaveASpaceBeforeTheKey() {
        #expect(Hotkey.symbols(for: "alt+1") == "⌥ 1")
        #expect(Hotkey.symbols(for: "cmd+shift+3") == "⇧⌘ 3")
        #expect(Hotkey.symbols(for: "alt+,") == "⌥ ,")
    }

    @Test func retargetsOnlySharedCombos() {
        #expect(SlotKeys.retarget("alt+1", from: "alt", to: "cmd") == "cmd+1")
        #expect(SlotKeys.retarget("ctrl+shift+1", from: "alt", to: "cmd") == "ctrl+shift+1")
        #expect(SlotKeys.retarget("alt+1", from: "alt", to: "alt") == "alt+1")
    }
}
