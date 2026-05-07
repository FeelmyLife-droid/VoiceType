import Foundation
import CoreGraphics
import AppKit

final class TextInjector {
    static let shared = TextInjector()
    
    private let logger = Logger.shared
    private let typingDelay: TimeInterval = 0.01
    
    private init() {}
    
    // MARK: - Primary Method: Virtual Keystrokes
    
    func typeText(_ text: String) {
        guard !text.isEmpty else { return }
        
        logger.info("Typing text: \"\(text)\"")
        
        guard let source = CGEventSource(stateID: .combinedSessionState) else {
            logger.error("Failed to create CGEventSource")
            pasteText(text)
            return
        }
        
        var success = true
        let textToType = text + " "
        
        for character in textToType {
            let keyDown = CGEvent(keyboardEventSource: source,
                                   virtualKey: 0,
                                   keyDown: true)
            let keyUp = CGEvent(keyboardEventSource: source,
                                 virtualKey: 0,
                                 keyDown: false)
            
            let chars = String(character)
            let utf16Chars = Array(chars.utf16)
            
            keyDown?.keyboardSetUnicodeString(stringLength: utf16Chars.count,
                                               unicodeString: utf16Chars)
            keyUp?.keyboardSetUnicodeString(stringLength: utf16Chars.count,
                                             unicodeString: utf16Chars)
            
            keyDown?.flags = .maskNonCoalesced
            keyUp?.flags = .maskNonCoalesced
            
            keyDown?.post(tap: CGEventTapLocation(rawValue: 0)!)
            keyUp?.post(tap: CGEventTapLocation(rawValue: 0)!)
            
            Thread.sleep(forTimeInterval: typingDelay)
        }
        
        if success {
            logger.debug("Text typed successfully")
        }
    }
    
    // MARK: - Fallback: Clipboard Paste
    
    func pasteText(_ text: String) {
        logger.info("Pasting text via clipboard: \"\(text)\"")
        
        copyToClipboard(text)
        
        guard let source = CGEventSource(stateID: .combinedSessionState) else {
            logger.error("Failed to create CGEventSource for paste")
            return
        }
        
        let cmdDown = CGEvent(keyboardEventSource: source,
                               virtualKey: UInt16(kVK_Command),
                               keyDown: true)
        let vDown = CGEvent(keyboardEventSource: source,
                             virtualKey: UInt16(kVK_ANSI_V),
                             keyDown: true)
        let vUp = CGEvent(keyboardEventSource: source,
                           virtualKey: UInt16(kVK_ANSI_V),
                           keyDown: false)
        let cmdUp = CGEvent(keyboardEventSource: source,
                             virtualKey: UInt16(kVK_Command),
                             keyDown: false)
        
        vDown?.flags = .maskCommand
        vUp?.flags = .maskCommand
        
        cmdDown?.post(tap: CGEventTapLocation(rawValue: 0)!)
        vDown?.post(tap: CGEventTapLocation(rawValue: 0)!)
        vUp?.post(tap: CGEventTapLocation(rawValue: 0)!)
        cmdUp?.post(tap: CGEventTapLocation(rawValue: 0)!)
        
        logger.debug("Cmd+V sent")
    }
    
    // MARK: - Clipboard
    
    func copyToClipboard(_ text: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        logger.debug("Text copied to clipboard")
    }
    
    // MARK: - Key Code Mapping
    
    func typeKey(keyCode: UInt16, modifiers: CGEventFlags = []) {
        guard let source = CGEventSource(stateID: .combinedSessionState) else {
            logger.error("Failed to create CGEventSource")
            return
        }
        
        let keyDown = CGEvent(keyboardEventSource: source,
                               virtualKey: keyCode,
                               keyDown: true)
        let keyUp = CGEvent(keyboardEventSource: source,
                             virtualKey: keyCode,
                             keyDown: false)
        
        if !modifiers.isEmpty {
            keyDown?.flags = modifiers
            keyUp?.flags = modifiers
        }
        
        keyDown?.post(tap: CGEventTapLocation(rawValue: 0)!)
        keyUp?.post(tap: CGEventTapLocation(rawValue: 0)!)
    }
    
    // MARK: - Press Enter/Return
    
    func pressReturn() {
        typeKey(keyCode: UInt16(kVK_Return))
        logger.debug("Return key pressed")
    }
    
    // MARK: - Press Escape
    
    func pressEscape() {
        typeKey(keyCode: UInt16(kVK_Escape))
        logger.debug("Escape key pressed")
    }
}

// MARK: - Virtual Key Codes

let kVK_ANSI_A: UInt16 = 0x00
let kVK_ANSI_S: UInt16 = 0x01
let kVK_ANSI_D: UInt16 = 0x02
let kVK_ANSI_F: UInt16 = 0x03
let kVK_ANSI_H: UInt16 = 0x04
let kVK_ANSI_G: UInt16 = 0x05
let kVK_ANSI_Z: UInt16 = 0x06
let kVK_ANSI_X: UInt16 = 0x07
let kVK_ANSI_C: UInt16 = 0x08
let kVK_ANSI_V: UInt16 = 0x09
let kVK_ANSI_B: UInt16 = 0x0B
let kVK_ANSI_Q: UInt16 = 0x0C
let kVK_ANSI_W: UInt16 = 0x0D
let kVK_ANSI_E: UInt16 = 0x0E
let kVK_ANSI_R: UInt16 = 0x0F
let kVK_ANSI_Y: UInt16 = 0x10
let kVK_ANSI_T: UInt16 = 0x11
let kVK_ANSI_1: UInt16 = 0x12
let kVK_ANSI_2: UInt16 = 0x13
let kVK_ANSI_3: UInt16 = 0x14
let kVK_ANSI_4: UInt16 = 0x15
let kVK_ANSI_6: UInt16 = 0x16
let kVK_ANSI_5: UInt16 = 0x17
let kVK_ANSI_Equal: UInt16 = 0x18
let kVK_ANSI_9: UInt16 = 0x19
let kVK_ANSI_7: UInt16 = 0x1A
let kVK_ANSI_Minus: UInt16 = 0x1B
let kVK_ANSI_8: UInt16 = 0x1C
let kVK_ANSI_0: UInt16 = 0x1D
let kVK_ANSI_RightBracket: UInt16 = 0x1E
let kVK_ANSI_O: UInt16 = 0x1F
let kVK_ANSI_U: UInt16 = 0x20
let kVK_ANSI_LeftBracket: UInt16 = 0x21
let kVK_ANSI_I: UInt16 = 0x22
let kVK_ANSI_P: UInt16 = 0x23
let kVK_Return: UInt16 = 0x24
let kVK_ANSI_L: UInt16 = 0x25
let kVK_ANSI_J: UInt16 = 0x26
let kVK_ANSI_Quote: UInt16 = 0x27
let kVK_ANSI_K: UInt16 = 0x28
let kVK_ANSI_Semicolon: UInt16 = 0x29
let kVK_ANSI_Backslash: UInt16 = 0x2A
let kVK_ANSI_Comma: UInt16 = 0x2B
let kVK_ANSI_Slash: UInt16 = 0x2C
let kVK_ANSI_N: UInt16 = 0x2D
let kVK_ANSI_M: UInt16 = 0x2E
let kVK_ANSI_Period: UInt16 = 0x2F
let kVK_Tab: UInt16 = 0x30
let kVK_Space: UInt16 = 0x31
let kVK_ANSI_Grave: UInt16 = 0x32
let kVK_Delete: UInt16 = 0x33
let kVK_Escape: UInt16 = 0x35
let kVK_Command: UInt16 = 0x37
let kVK_Shift: UInt16 = 0x38
let kVK_CapsLock: UInt16 = 0x39
let kVK_Option: UInt16 = 0x3A
let kVK_Control: UInt16 = 0x3B
let kVK_RightCommand: UInt16 = 0x36
let kVK_RightOption: UInt16 = 0x3D
let kVK_Function: UInt16 = 0x3F
let kVK_F17: UInt16 = 0x40
let kVK_VolumeUp: UInt16 = 0x48
let kVK_VolumeDown: UInt16 = 0x49
let kVK_Mute: UInt16 = 0x4A
let kVK_F18: UInt16 = 0x4F
let kVK_F19: UInt16 = 0x50
let kVK_F20: UInt16 = 0x5A
let kVK_F5: UInt16 = 0x60
let kVK_F6: UInt16 = 0x61
let kVK_F7: UInt16 = 0x62
let kVK_F3: UInt16 = 0x63
let kVK_F8: UInt16 = 0x64
let kVK_F9: UInt16 = 0x65
let kVK_F11: UInt16 = 0x67
let kVK_F13: UInt16 = 0x69
let kVK_F16: UInt16 = 0x6A
let kVK_F14: UInt16 = 0x6B
let kVK_F10: UInt16 = 0x6D
let kVK_F12: UInt16 = 0x6F
let kVK_F15: UInt16 = 0x71
let kVK_Help: UInt16 = 0x72
let kVK_Home: UInt16 = 0x73
let kVK_PageUp: UInt16 = 0x74
let kVK_ForwardDelete: UInt16 = 0x75
let kVK_F4: UInt16 = 0x76
let kVK_End: UInt16 = 0x77
let kVK_F2: UInt16 = 0x78
let kVK_PageDown: UInt16 = 0x79
let kVK_F1: UInt16 = 0x7A
let kVK_LeftArrow: UInt16 = 0x7B
let kVK_RightArrow: UInt16 = 0x7C
let kVK_DownArrow: UInt16 = 0x7D
let kVK_UpArrow: UInt16 = 0x7E
