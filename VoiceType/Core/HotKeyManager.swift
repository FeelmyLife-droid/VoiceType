import Foundation
import Carbon

final class HotKeyManager {
    static let shared = HotKeyManager()
    
    var onHotKeyPressed: (() -> Void)?
    
    private var eventHandler: EventHandlerRef?
    private var registeredHotKey: EventHotKeyRef?
    private let hotKeyID = EventHotKeyID(signature: fourCharCode("VTYP"),
                                        id: 1)
    private let logger = Logger.shared
    private let hotKeyQueue = DispatchQueue(label: "com.voicetype.hotkey", qos: .userInteractive)
    
    private init() {}
    
    // MARK: - Registration
    
    @discardableResult
    func registerDefaultHotKey() -> Bool {
        return registerHotKey(keyCode: UInt32(kVK_Space), modifiers: UInt32(cmdKey | shiftKey))
    }
    
    @discardableResult
    func registerHotKey(keyCode: UInt32, modifiers: UInt32) -> Bool {
        unregisterHotKey()
        
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        
        let selfPtr = Unmanaged.passUnretained(self).toOpaque()
        
        let callback: EventHandlerUPP = { handlerCallRef, eventRef, userData in
            guard let userData = userData else {
                return noErr
            }
            let manager = Unmanaged<HotKeyManager>.fromOpaque(userData).takeUnretainedValue()
            manager.handleHotKeyPressed()
            return noErr
        }
        
        var handlerRef: EventHandlerRef?
        let installStatus = InstallEventHandler(
            GetEventDispatcherTarget(),
            callback,
            1,
            &eventType,
            selfPtr,
            &handlerRef
        )
        
        guard installStatus == noErr else {
            logger.error("Failed to install event handler: \(installStatus)")
            return false
        }
        
        self.eventHandler = handlerRef
        
        var hotKeyRef: EventHotKeyRef?
        let registerStatus = RegisterEventHotKey(
            keyCode,
            modifiers,
            hotKeyID,
            GetEventDispatcherTarget(),
            0,
            &hotKeyRef
        )
        
        guard registerStatus == noErr else {
            logger.error("Failed to register hotkey: \(registerStatus)")
            RemoveEventHandler(handlerRef)
            self.eventHandler = nil
            return false
        }
        
        self.registeredHotKey = hotKeyRef
        logger.info("Hotkey registered: keyCode=\(keyCode), modifiers=\(modifiers)")
        return true
    }
    
    func unregisterHotKey() {
        if let hotKey = registeredHotKey {
            UnregisterEventHotKey(hotKey)
            registeredHotKey = nil
            logger.debug("Hotkey unregistered")
        }
        
        if let handler = eventHandler {
            RemoveEventHandler(handler)
            eventHandler = nil
            logger.debug("Event handler removed")
        }
    }
    
    // MARK: - Handler
    
    private func handleHotKeyPressed() {
        hotKeyQueue.async { [weak self] in
            DispatchQueue.main.async {
                self?.logger.debug("Global hotkey pressed")
                self?.onHotKeyPressed?()
            }
        }
    }
    
    deinit {
        unregisterHotKey()
    }
}

// MARK: - Helper

private func fourCharCode(_ string: String) -> FourCharCode {
    var result: FourCharCode = 0
    let utf8 = string.utf8
    for (index, byte) in utf8.enumerated() where index < 4 {
        result = result << 8 | FourCharCode(byte)
    }
    return result
}
