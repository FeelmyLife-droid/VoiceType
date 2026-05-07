import SwiftUI
import AppKit
import AVFoundation
import Speech

// MARK: - App Entry Point

@main
struct VoiceTypeApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    
    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}

// MARK: - App Delegate

final class AppDelegate: NSObject, NSApplicationDelegate {
    
    // MARK: - Managers
    private let statusBarManager = StatusBarManager.shared
    private let hotKeyManager = HotKeyManager.shared
    private let audioManager = AudioCaptureManager.shared
    private let speechRecognizer = SpeechRecognizer.shared
    private let textInjector = TextInjector.shared
    private let soundManager = SoundManager.shared
    private let autoLauncher = AutoLauncher.shared
    private let permissions = Permissions.shared
    private let logger = Logger.shared
    
    private var overlayController = RecordingOverlayController.shared
    private var isRecording = false
    private var previousApp: NSRunningApplication?
    
    // MARK: - App Lifecycle
    
    func applicationDidFinishLaunching(_ notification: Notification) {
        logger.info("VoiceType launched")
        
        setupPermissions()
        setupHotKey()
        setupAudioCapture()
        setupSpeechRecognition()
        setupNotifications()
        setupStatusBar()
        
        logger.info("VoiceType initialization complete")
    }
    
    func applicationWillTerminate(_ notification: Notification) {
        if isRecording {
            stopRecording()
        }
        hotKeyManager.unregisterHotKey()
        logger.info("VoiceType terminated")
    }
    
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        return false
    }
    
    // MARK: - Setup
    
    private func setupPermissions() {
        Task {
            _ = await permissions.requestAllPermissions()
        }
    }
    
    private func setupStatusBar() {
        statusBarManager.setupStatusBar()
    }
    
    private func setupHotKey() {
        let success = hotKeyManager.registerDefaultHotKey()
        if success {
            logger.info("Hotkey registered: ⌘⇧Space")
        } else {
            logger.error("Failed to register hotkey")
        }
        
        hotKeyManager.onHotKeyPressed = { [weak self] in
            self?.toggleRecording()
        }
    }
    
    private func setupAudioCapture() {
        audioManager.delegate = self
    }
    
    private func setupSpeechRecognition() {
        speechRecognizer.delegate = self
    }
    
    private func setupNotifications() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleStartRecording),
            name: .startRecordingRequested,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleStopRecording),
            name: .stopRecordingRequested,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleShowSettings),
            name: .showSettingsWindow,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleQuit),
            name: .applicationWillQuit,
            object: nil
        )
    }
    
    // MARK: - Recording Control
    
    @objc private func toggleRecording() {
        if isRecording {
            stopRecording()
        } else {
            startRecording()
        }
    }
    
    @objc private func handleStartRecording() {
        startRecording()
    }
    
    @objc private func handleStopRecording() {
        stopRecording()
    }
    
    @objc private func handleShowSettings() {
        SettingsWindowController.shared.show()
    }
    
    @objc private func handleQuit() {
        NSApplication.shared.terminate(nil)
    }
    
    private func startRecording() {
        guard !isRecording else { return }
        
        // Check permissions
        guard permissions.checkMicrophonePermission() == .authorized else {
            logger.error("Cannot start recording: microphone permission not granted")
            soundManager.playErrorSound()
            Task { @MainActor in
                permissions.openPrivacySettings()
            }
            return
        }
        
        guard permissions.checkSpeechRecognitionPermission() == .authorized else {
            logger.error("Cannot start recording: speech recognition permission not granted")
            soundManager.playErrorSound()
            Task { @MainActor in
                permissions.openPrivacySettings()
            }
            return
        }
        
        do {
            previousApp = NSWorkspace.shared.frontmostApplication
            try speechRecognizer.startRecognition()
            try audioManager.startRecording()
            
            isRecording = true
            statusBarManager.updateRecordingState(true)
            overlayController.show()
            soundManager.playStartSound()
            
            logger.info("Recording started")
        } catch {
            logger.logError(error)
            soundManager.playErrorSound()
            cleanupAfterError()
        }
    }
    
    private func stopRecording() {
        guard isRecording else { return }
        
        audioManager.stopRecording()
        speechRecognizer.stopRecognition()
        
        isRecording = false
        statusBarManager.updateRecordingState(false)
        overlayController.isRecording = false
        overlayController.hide()
        soundManager.playStopSound()
        
        logger.info("Recording stopped")
    }
    
    private func cleanupAfterError() {
        isRecording = false
        statusBarManager.updateRecordingState(false)
        overlayController.hide()
        
        do {
            try speechRecognizer.startRecognition()
        } catch {
            logger.error("Speech recognizer not available: \(error.localizedDescription)")
        }
    }
}

// MARK: - AudioCaptureDelegate

extension AppDelegate: AudioCaptureDelegate {
    func audioCaptureDidStart() {
        logger.debug("Audio capture delegate: did start")
    }
    
    func audioCaptureDidStop() {
        logger.debug("Audio capture delegate: did stop")
    }
    
    func audioCaptureDidDetectSilence() {
        logger.info("Silence detected, auto-stopping recording")
        DispatchQueue.main.async { [weak self] in
            self?.stopRecording()
        }
    }
    
    func audioCapture(_ manager: AudioCaptureManager, didCapture buffer: AVAudioPCMBuffer, rmsLevel: Float) {
        speechRecognizer.feedAudioBuffer(buffer)
        statusBarManager.updateAudioLevel(rmsLevel)
        DispatchQueue.main.async {
            self.overlayController.audioLevel = rmsLevel
            self.logger.debug("Overlay audioLevel updated: \(String(format: "%.1f", rmsLevel)) dB")
        }
    }
}

// MARK: - SpeechRecognizerDelegate

extension AppDelegate: SpeechRecognizerDelegate {
    func speechRecognizer(_ recognizer: SpeechRecognizer, didReceivePartialResult text: String) {
        statusBarManager.updateRecognizedText(text)
        overlayController.recognizedText = text
        logger.debug("Partial result: \"\(text)\"")
    }
    
    func speechRecognizer(_ recognizer: SpeechRecognizer, didReceiveFinalResult text: String) {
        logger.info("Final result: \"\(text)\"")
        
        guard !text.isEmpty else {
            logger.warning("Empty final result, skipping injection")
            overlayController.recognizedText = ""
            return
        }
        
        statusBarManager.updateRecognizedText(text)
        overlayController.recognizedText = text + " ✓"
        
        // Small delay to let recording fully stop
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            self?.injectText(text)
        }
    }
    
    func speechRecognizer(_ recognizer: SpeechRecognizer, didFailWithError error: Error) {
        logger.logError(error)
        soundManager.playErrorSound()
        
        if isRecording {
            stopRecording()
        }
    }
    
    private func injectText(_ text: String) {
        let useClipboard = UserDefaults.standard.bool(forKey: "useClipboardFallback")
        
        // Check accessibility permissions
        if !Permissions.shared.checkAccessibilityPermission() {
            logger.error("Accessibility permission not granted — cannot inject text")
            DispatchQueue.main.async {
                Permissions.shared.showAccessibilityAlert()
            }
            return
        }
        
        logger.info("Injecting text into previous app: \(self.previousApp?.localizedName ?? "unknown")")
        
        // Activate the previous application before injecting text
        previousApp?.activate(options: .activateIgnoringOtherApps)
        
        // Small delay for app switch
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            guard let self = self else { return }
            
            if useClipboard {
                self.logger.info("Using clipboard fallback (paste)")
                self.textInjector.pasteText(text)
            } else {
                self.logger.info("Using virtual keystrokes (typeText)")
                self.textInjector.typeText(text)
            }
            
            self.logger.info("Text injected: \"\(text)\"")
        }
    }
}
