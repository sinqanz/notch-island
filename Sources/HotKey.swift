import Carbon.HIToolbox

/// A keyboard shortcut that works in every app. Carbon hot keys need no Accessibility permission.
final class HotKey {
    private var ref: EventHotKeyRef?
    private let id: UInt32
    /// False when another app already uses the same shortcut.
    private(set) var isRegistered = false

    private static var handlers: [UInt32: () -> Void] = [:]
    private static var handlerInstalled = false

    /// `keyCode` is a `kVK_…` constant, `modifiers` a combination of `controlKey`, `optionKey`, `cmdKey` and `shiftKey`.
    init(keyCode: Int, modifiers: Int, id: UInt32, action: @escaping () -> Void) {
        self.id = id
        Self.installHandler()
        Self.handlers[id] = action
        let hotKeyID = EventHotKeyID(signature: OSType(0x4E49_534C), id: id)   // "NISL"
        isRegistered = RegisterEventHotKey(UInt32(keyCode), UInt32(modifiers), hotKeyID, GetApplicationEventTarget(), 0, &ref) == noErr
    }

    deinit {
        if let ref { UnregisterEventHotKey(ref) }
        Self.handlers[id] = nil
    }

    private static func installHandler() {
        guard !handlerInstalled else { return }
        handlerInstalled = true
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var pressed = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                              MemoryLayout<EventHotKeyID>.size, nil, &pressed)
            HotKey.handlers[pressed.id]?()
            return noErr
        }, 1, &spec, nil, nil)
    }
}
