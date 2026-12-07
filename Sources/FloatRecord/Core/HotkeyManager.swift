import AppKit
import Carbon

/// 全局快捷键组合。使用 Carbon 虚拟键码 + 修饰掩码，不依赖任何第三方库。
struct HotkeyCombo {
    var keyCode: UInt32
    var modifiers: UInt32

    static let defaultPanel = HotkeyCombo(keyCode: 11, modifiers: UInt32(cmdKey | shiftKey)) // ⌘⇧B
    static let defaultHistory = HotkeyCombo(keyCode: 9, modifiers: UInt32(cmdKey | shiftKey))  // ⌘⇧V

    var display: String {
        var parts: [String] = []
        if modifiers & UInt32(cmdKey) != 0 { parts.append("⌘") }
        if modifiers & UInt32(shiftKey) != 0 { parts.append("⇧") }
        if modifiers & UInt32(optionKey) != 0 { parts.append("⌥") }
        if modifiers & UInt32(controlKey) != 0 { parts.append("^") }
        parts.append(Self.keyName(keyCode))
        return parts.joined()
    }

    static func from(event: NSEvent) -> HotkeyCombo {
        var modifiers: UInt32 = 0
        let flags = event.modifierFlags
        if flags.contains(.command) { modifiers |= UInt32(cmdKey) }
        if flags.contains(.shift) { modifiers |= UInt32(shiftKey) }
        if flags.contains(.option) { modifiers |= UInt32(optionKey) }
        if flags.contains(.control) { modifiers |= UInt32(controlKey) }
        return HotkeyCombo(keyCode: UInt32(event.keyCode), modifiers: modifiers)
    }

    private static func keyName(_ code: UInt32) -> String {
        let map: [UInt32: String] = [
            0: "A", 1: "S", 2: "D", 3: "F", 4: "H", 5: "G", 6: "Z", 7: "X", 8: "C", 9: "V",
            11: "B", 12: "Q", 13: "W", 14: "E", 15: "R", 16: "Y", 17: "T",
            18: "1", 19: "2", 20: "3", 21: "4", 22: "6", 23: "5", 24: "=", 25: "9",
            26: "7", 27: "-", 28: "8", 29: "0", 30: "]", 31: "O", 32: "U", 33: "[",
            34: "I", 35: "P", 36: "↩", 37: "L", 38: "J", 39: "'", 40: "K", 41: ";",
            42: "\\", 43: ",", 44: "/", 45: "N", 46: "M", 47: ".", 48: "⇥", 49: "␣",
            50: "`", 51: "⌫"
        ]
        return map[code] ?? "键码\(code)"
    }
}

/// 基于 Carbon RegisterEventHotKey 的全局热键，无需辅助功能权限。
final class HotkeyManager {
    static let shared = HotkeyManager()

    private struct Registration {
        let ref: EventHotKeyRef
        let handler: () -> Void
    }

    private var registrations: [UInt32: Registration] = [:]
    private var nextID: UInt32 = 1
    private var handlerRef: EventHandlerRef?

    private init() {}

    @discardableResult
    func register(_ combo: HotkeyCombo, handler: @escaping () -> Void) -> UInt32 {
        installEventHandlerIfNeeded()
        let id = nextID
        nextID += 1
        let hotKeyID = EventHotKeyID(signature: OSType(0x46524543), id: id) // 'FREC'
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(
            combo.keyCode,
            combo.modifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            OptionBits(0),
            &ref
        )
        if status == noErr, let ref {
            registrations[id] = Registration(ref: ref, handler: handler)
        } else {
            NSLog("FloatRecord: RegisterEventHotKey failed with status \(status)")
        }
        return id
    }

    func unregister(_ id: UInt32) {
        guard let registration = registrations.removeValue(forKey: id) else { return }
        UnregisterEventHotKey(registration.ref)
    }

    func replace(_ id: UInt32, with combo: HotkeyCombo, handler: @escaping () -> Void) -> UInt32 {
        unregister(id)
        return register(combo, handler: handler)
    }

    fileprivate func fire(_ id: UInt32) {
        registrations[id]?.handler()
    }

    private func installEventHandlerIfNeeded() {
        guard handlerRef == nil else { return }
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let status = InstallEventHandler(
            GetApplicationEventTarget(),
            hotKeyEventHandler,
            1,
            &eventType,
            nil,
            &handlerRef
        )
        if status != noErr {
            NSLog("FloatRecord: InstallEventHandler failed with status \(status)")
        }
    }
}

private let hotKeyEventHandler: EventHandlerUPP = { _, event, _ in
    var hotKeyID = EventHotKeyID()
    let status = GetEventParameter(
        event,
        EventParamName(kEventParamDirectObject),
        EventParamType(typeEventHotKeyID),
        nil,
        MemoryLayout<EventHotKeyID>.size,
        nil,
        &hotKeyID
    )
    guard status == noErr else { return status }
    DispatchQueue.main.async {
        HotkeyManager.shared.fire(hotKeyID.id)
    }
    return noErr
}
