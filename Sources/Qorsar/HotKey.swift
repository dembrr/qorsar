import Carbon
import Dispatch

final class HotKey {
    private static var action: (() -> Void)?
    private static let signature: OSType = 0x51525352 // QRSR
    private static let id: UInt32 = 1

    private var hotKey: EventHotKeyRef?
    private var handler: EventHandlerRef?

    init(keyCode: Int, modifiers: Int, action: @escaping () -> Void) {
        let target = GetApplicationEventTarget()
        var event = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let handlerStatus = InstallEventHandler(target, { _, event, _ in
            var key = EventHotKeyID()
            let status = GetEventParameter(
                event, OSType(kEventParamDirectObject), OSType(typeEventHotKeyID),
                nil, MemoryLayout<EventHotKeyID>.size, nil, &key
            )
            guard status == noErr, key.signature == HotKey.signature, key.id == HotKey.id else {
                return OSStatus(eventNotHandledErr)
            }
            DispatchQueue.main.async { HotKey.action?() }
            return noErr
        }, 1, &event, nil, &handler)

        guard handlerStatus == noErr else { return }
        let key = EventHotKeyID(signature: Self.signature, id: Self.id)
        let registrationStatus = RegisterEventHotKey(UInt32(keyCode), UInt32(modifiers), key, target, 0, &hotKey)
        if registrationStatus == noErr {
            Self.action = action
        }
    }

    deinit {
        if let hotKey {
            UnregisterEventHotKey(hotKey)
            Self.action = nil
        }
        if let handler {
            RemoveEventHandler(handler)
        }
    }
}
