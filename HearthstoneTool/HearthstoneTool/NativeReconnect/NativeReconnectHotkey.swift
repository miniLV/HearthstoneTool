import Carbon
import Foundation

/// A single system hotkey registration that routes into the same coordinator
/// as the primary button. It requires no Accessibility permission.
final class NativeReconnectHotkey {
    private var hotKeyRef: EventHotKeyRef?
    private var eventHandlerRef: EventHandlerRef?
    private let action: () -> Void

    init(action: @escaping () -> Void) {
        self.action = action
    }

    deinit {
        unregister()
    }

    func register(shortcut: String) -> Bool {
        unregister()
        guard let parsed = parse(shortcut) else { return false }

        let hotKeyID = EventHotKeyID(signature: 0x4853544C, id: 1) // HSTL
        guard RegisterEventHotKey(
            UInt32(parsed.keyCode),
            UInt32(parsed.modifiers),
            hotKeyID,
            GetEventDispatcherTarget(),
            0,
            &hotKeyRef
        ) == noErr else {
            return false
        }

        var eventSpec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: OSType(kEventHotKeyPressed)
        )
        guard InstallEventHandler(
            GetEventDispatcherTarget(),
            { _, _, userData in
                guard let userData else { return OSStatus(eventNotHandledErr) }
                Unmanaged<NativeReconnectHotkey>.fromOpaque(userData).takeUnretainedValue().action()
                return noErr
            },
            1,
            &eventSpec,
            Unmanaged.passUnretained(self).toOpaque(),
            &eventHandlerRef
        ) == noErr else {
            unregister()
            return false
        }
        return true
    }

    private func unregister() {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
        }
        if let eventHandlerRef {
            RemoveEventHandler(eventHandlerRef)
            self.eventHandlerRef = nil
        }
    }

    private func parse(_ shortcut: String) -> (keyCode: Int, modifiers: Int)? {
        var modifiers = 0
        var keyCode: Int?
        for component in shortcut.components(separatedBy: "+") {
            switch component.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() {
            case "CMD", "COMMAND": modifiers |= cmdKey
            case "SHIFT": modifiers |= shiftKey
            case "OPT", "OPTION", "ALT": modifiers |= optionKey
            case "CTRL", "CONTROL": modifiers |= controlKey
            case let key where key.count == 1:
                guard keyCode == nil, let character = key.first,
                      let code = keyCodes[character] else { return nil }
                keyCode = code
            default: return nil
            }
        }
        guard let keyCode else { return nil }
        return (keyCode, modifiers)
    }

    private var keyCodes: [Character: Int] {
        [
            "A": Int(kVK_ANSI_A), "B": Int(kVK_ANSI_B), "C": Int(kVK_ANSI_C), "D": Int(kVK_ANSI_D),
            "E": Int(kVK_ANSI_E), "F": Int(kVK_ANSI_F), "G": Int(kVK_ANSI_G), "H": Int(kVK_ANSI_H),
            "I": Int(kVK_ANSI_I), "J": Int(kVK_ANSI_J), "K": Int(kVK_ANSI_K), "L": Int(kVK_ANSI_L),
            "M": Int(kVK_ANSI_M), "N": Int(kVK_ANSI_N), "O": Int(kVK_ANSI_O), "P": Int(kVK_ANSI_P),
            "Q": Int(kVK_ANSI_Q), "R": Int(kVK_ANSI_R), "S": Int(kVK_ANSI_S), "T": Int(kVK_ANSI_T),
            "U": Int(kVK_ANSI_U), "V": Int(kVK_ANSI_V), "W": Int(kVK_ANSI_W), "X": Int(kVK_ANSI_X),
            "Y": Int(kVK_ANSI_Y), "Z": Int(kVK_ANSI_Z)
        ]
    }
}
