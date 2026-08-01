import AppKit
import Carbon.HIToolbox

/// A single system-wide hotkey via Carbon — still the only way to get one
/// without asking for Accessibility permission.
final class Hotkey {
    static let shared = Hotkey()
    private var ref: EventHotKeyRef?
    private var installed: EventHandlerRef?
    var onFire: (() -> Void)?

    private init() {}

    func register(keyCode: UInt32, modifiers: UInt32) {
        installHandlerIfNeeded()
        unregister()
        var out: EventHotKeyRef?
        let id = EventHotKeyID(signature: OSType(0x53504252), id: 1)   // 'SPBR'
        let status = RegisterEventHotKey(keyCode, modifiers, id, GetApplicationEventTarget(), 0, &out)
        if status == noErr { ref = out } else {
            NSLog("Spacebar: hotkey registration failed (\(status)) — another app may own it")
        }
    }

    func unregister() {
        if let ref { UnregisterEventHotKey(ref) }
        ref = nil
    }

    fileprivate func fire() { onFire?() }

    private func installHandlerIfNeeded() {
        guard installed == nil else { return }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                                 eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), hotkeyHandler, 1, &spec, nil, &installed)
    }
}

private let hotkeyHandler: EventHandlerUPP = { _, event, _ -> OSStatus in
    guard let event else { return OSStatus(eventNotHandledErr) }
    var id = EventHotKeyID()
    let status = GetEventParameter(event, EventParamName(kEventParamDirectObject),
                                   EventParamType(typeEventHotKeyID), nil,
                                   MemoryLayout<EventHotKeyID>.size, nil, &id)
    guard status == noErr else { return status }
    DispatchQueue.main.async { Hotkey.shared.fire() }
    return noErr
}
