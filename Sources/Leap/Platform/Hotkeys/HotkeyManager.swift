import AppKit
import Carbon.HIToolbox
import Logging

/// Registers global hotkeys via Carbon's RegisterEventHotKey (no special
/// permission needed, unlike a CGEventTap). `@MainActor` because Carbon delivers
/// hotkey events on the main run loop.
@MainActor
final class HotkeyManager {
    static let shared = HotkeyManager()

    private var handlers: [UInt32: @MainActor () -> Void] = [:]
    private var refs: [EventHotKeyRef?] = []
    /// Combos Leap itself has registered right now.
    private var registered: Set<Hotkey> = []
    private var nextID: UInt32 = 1
    private var installed = false

    private init() {}

    func start() {
        guard !installed else { return }
        installed = true

        var spec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: OSType(kEventHotKeyPressed)
        )

        // Non-capturing closure so it's a valid @convention(c) callback; Carbon
        // runs it on the main thread, so assuming main-actor isolation is safe.
        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, _ -> OSStatus in
                var hkID = EventHotKeyID()
                GetEventParameter(
                    event,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &hkID
                )
                let id = hkID.id
                MainActor.assumeIsolated {
                    HotkeyManager.shared.fire(id: id)
                }
                return noErr
            },
            1,
            &spec,
            nil,
            nil
        )
    }

    /// Register one combo. Returns false if the OS refused (e.g. already taken).
    @discardableResult
    func register(_ hotkey: Hotkey, handler: @escaping @MainActor () -> Void) -> Bool {
        let id = nextID
        nextID += 1

        let hkID = EventHotKeyID(signature: OSType(0x4C45_4150) /* 'LEAP' */, id: id)
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(
            hotkey.keyCode,
            hotkey.modifiers,
            hkID,
            GetApplicationEventTarget(),
            0,
            &ref
        )
        guard status == noErr, ref != nil else {
            Log.hotkeys.error("failed to register (status \(status))")
            return false
        }
        handlers[id] = handler
        refs.append(ref)
        registered.insert(hotkey)
        return true
    }

    enum Conflict {
        case system, otherApp
    }

    /// Why `hotkey` can't be used, or nil if it's free (or already Leap's own).
    /// Checks macOS's own shortcuts (Spotlight, Mission Control, …) and other
    /// apps' global hotkeys. Ordinary menu shortcuts inside apps aren't visible.
    func conflict(for hotkey: Hotkey) -> Conflict? {
        if registered.contains(hotkey) {
            return nil
        }
        if Self.systemHotkeys().contains(hotkey) {
            return .system
        }
        return probe(hotkey) ? nil : .otherApp
    }

    /// Registers and immediately releases `hotkey`; false if the OS refused.
    private func probe(_ hotkey: Hotkey) -> Bool {
        var ref: EventHotKeyRef?
        let probe = EventHotKeyID(signature: OSType(0x4C45_4150), id: 0)
        let status = RegisterEventHotKey(
            hotkey.keyCode,
            hotkey.modifiers,
            probe,
            GetApplicationEventTarget(),
            0,
            &ref
        )
        guard status == noErr, let ref else { return false }
        UnregisterEventHotKey(ref)
        return true
    }

    /// Enabled macOS keyboard shortcuts (System Settings ▸ Keyboard Shortcuts).
    private static func systemHotkeys() -> Set<Hotkey> {
        var unmanaged: Unmanaged<CFArray>?
        guard CopySymbolicHotKeys(&unmanaged) == noErr,
              let entries = unmanaged?.takeRetainedValue() as? [[String: Any]] else { return [] }
        let relevant = UInt32(cmdKey | optionKey | controlKey | shiftKey)
        return Set(entries.compactMap { entry -> Hotkey? in
            guard (entry[kHISymbolicHotKeyEnabled] as? Bool) == true,
                  let code = entry[kHISymbolicHotKeyCode] as? Int,
                  let mods = entry[kHISymbolicHotKeyModifiers] as? Int else { return nil }
            return Hotkey(keyCode: UInt32(code), modifiers: UInt32(mods) & relevant)
        })
    }

    func reset() {
        for ref in refs where ref != nil {
            UnregisterEventHotKey(ref)
        }
        refs.removeAll()
        registered.removeAll()
        handlers.removeAll()
        nextID = 1
    }

    private func fire(id: UInt32) {
        handlers[id]?()
    }
}
