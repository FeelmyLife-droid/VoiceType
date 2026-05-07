import Foundation
import AVFoundation
import Speech
import AppKit

enum PermissionError: Error, LocalizedError {
    case microphoneDenied
    case speechRecognitionDenied
    case microphoneRestricted
    case speechRecognitionRestricted
    case notDetermined
    
    var errorDescription: String? {
        switch self {
        case .microphoneDenied:
            return "Microphone access denied. Please enable it in System Settings > Privacy & Security > Microphone."
        case .speechRecognitionDenied:
            return "Speech recognition access denied. Please enable it in System Settings > Privacy & Security > Speech Recognition."
        case .microphoneRestricted:
            return "Microphone access is restricted (likely by parental controls)."
        case .speechRecognitionRestricted:
            return "Speech recognition access is restricted (likely by parental controls)."
        case .notDetermined:
            return "Permission status not determined yet."
        }
    }
}

final class Permissions {
    static let shared = Permissions()
    
    private let logger = Logger.shared
    
    private init() {}
    
    // MARK: - Microphone Permission
    
    func checkMicrophonePermission() -> AVAuthorizationStatus {
        let status = AVCaptureDevice.authorizationStatus(for: .audio)
        logger.debug("Microphone permission status: \(status.rawValue)")
        return status
    }
    
    func requestMicrophonePermission() async -> Bool {
        let status = checkMicrophonePermission()
        
        switch status {
        case .authorized:
            logger.info("Microphone permission already granted")
            return true
            
        case .notDetermined:
            logger.info("Requesting microphone permission...")
            let granted = await AVCaptureDevice.requestAccess(for: .audio)
            if granted {
                logger.info("Microphone permission granted")
            } else {
                logger.warning("Microphone permission denied")
            }
            return granted
            
        case .denied:
            logger.error("Microphone permission denied")
            await showPermissionAlert(.microphoneDenied)
            return false
            
        case .restricted:
            logger.error("Microphone permission restricted")
            await showPermissionAlert(.microphoneRestricted)
            return false
            
        @unknown default:
            logger.error("Unknown microphone permission status: \(status.rawValue)")
            return false
        }
    }
    
    // MARK: - Speech Recognition Permission
    
    func checkSpeechRecognitionPermission() -> SFSpeechRecognizerAuthorizationStatus {
        let status = SFSpeechRecognizer.authorizationStatus()
        logger.debug("Speech recognition permission status: \(status.rawValue)")
        return status
    }
    
    func requestSpeechRecognitionPermission() async -> SFSpeechRecognizerAuthorizationStatus {
        let status = checkSpeechRecognitionPermission()
        
        switch status {
        case .authorized:
            logger.info("Speech recognition permission already granted")
            return status
            
        case .notDetermined:
            logger.info("Requesting speech recognition permission...")
            return await withCheckedContinuation { continuation in
                SFSpeechRecognizer.requestAuthorization { newStatus in
                    DispatchQueue.main.async {
                        if newStatus == .authorized {
                            Logger.shared.info("Speech recognition permission granted")
                        } else {
                            Logger.shared.warning("Speech recognition permission status: \(newStatus.rawValue)")
                        }
                        continuation.resume(returning: newStatus)
                    }
                }
            }
            
        case .denied:
            logger.error("Speech recognition permission denied")
            await showPermissionAlert(.speechRecognitionDenied)
            return status
            
        case .restricted:
            logger.error("Speech recognition permission restricted")
            await showPermissionAlert(.speechRecognitionRestricted)
            return status
            
        @unknown default:
            logger.error("Unknown speech recognition permission status: \(status.rawValue)")
            return status
        }
    }
    
    // MARK: - Batch Permission Request
    
    func requestAllPermissions() async -> Bool {
        logger.info("Requesting all permissions...")
        
        let micGranted = await requestMicrophonePermission()
        let speechStatus = await requestSpeechRecognitionPermission()
        let speechGranted = (speechStatus == .authorized)
        
        let allGranted = micGranted && speechGranted
        
        if allGranted {
            logger.info("All permissions granted")
        } else {
            logger.warning("Some permissions not granted — mic: \(micGranted), speech: \(speechGranted)")
        }
        
        return allGranted
    }
    
    // MARK: - Open System Settings
    
    @MainActor
    func openPrivacySettings() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy")!
        NSWorkspace.shared.open(url)
    }
    
    // MARK: - Accessibility Permission
    
    func checkAccessibilityPermission() -> Bool {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: false] as CFDictionary
        let trusted = AXIsProcessTrustedWithOptions(options)
        logger.debug("Accessibility permission: \(trusted)")
        return trusted
    }
    
    @MainActor
    func showAccessibilityAlert() {
        let alert = NSAlert()
        alert.messageText = "Accessibility Access Required"
        alert.informativeText = "VoiceType needs Accessibility permission to type text into other applications. Please enable it in System Settings > Privacy & Security > Accessibility."
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Open Settings")
        alert.addButton(withTitle: "Cancel")
        
        let response = alert.runModal()
        if response == .alertFirstButtonReturn {
            let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
            NSWorkspace.shared.open(url)
        }
    }
    
    @MainActor
    private func showPermissionAlert(_ error: PermissionError) {
        let alert = NSAlert()
        alert.messageText = "Permission Required"
        alert.informativeText = error.localizedDescription
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Open Settings")
        alert.addButton(withTitle: "Cancel")
        
        let response = alert.runModal()
        if response == .alertFirstButtonReturn {
            openPrivacySettings()
        }
    }
}
