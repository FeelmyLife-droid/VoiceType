import SwiftUI
import AppKit
import Combine

extension Notification.Name {
    static let startRecordingRequested = Notification.Name("VoiceTypeStartRecording")
    static let stopRecordingRequested = Notification.Name("VoiceTypeStopRecording")
    static let showSettingsWindow = Notification.Name("VoiceTypeShowSettings")
    static let applicationWillQuit = Notification.Name("VoiceTypeQuit")
}

final class StatusBarManager: ObservableObject {
    static let shared = StatusBarManager()
    
    @Published var isRecording: Bool = false
    @Published var recognizedText: String = ""
    @Published var audioLevel: Float = -60.0
    
    private var statusItem: NSStatusItem?
    private var cancellables = Set<AnyCancellable>()
    private let logger = Logger.shared
    
    private init() {}
    
    // MARK: - Setup
    
    func setupStatusBar() {
        let statusBar = NSStatusBar.system
        statusItem = statusBar.statusItem(withLength: NSStatusItem.variableLength)
        
        guard let button = statusItem?.button else {
            logger.error("Failed to create status item button")
            return
        }
        
        button.image = NSImage(systemSymbolName: "mic.fill",
                                accessibilityDescription: "VoiceType")
        button.image?.size = NSSize(width: 18, height: 18)
        button.imagePosition = .imageLeft
        button.title = ""
        
        button.action = #selector(showMenu)
        button.target = self
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        
        setupMenu()
        
        $isRecording
            .receive(on: DispatchQueue.main)
            .sink { [weak self] recording in
                self?.updateStatusIcon(recording: recording)
            }
            .store(in: &cancellables)
        
        logger.info("Status bar setup complete")
    }
    
    private func setupMenu() {
        let menu = NSMenu()
        menu.autoenablesItems = false
        
        let startStopItem = NSMenuItem(
            title: "Start Recording",
            action: #selector(toggleRecordingFromMenu),
            keyEquivalent: ""
        )
        startStopItem.target = self
        menu.addItem(startStopItem)
        
        menu.addItem(NSMenuItem.separator())
        
        let settingsItem = NSMenuItem(
            title: "Settings...",
            action: #selector(openSettings),
            keyEquivalent: ","
        )
        settingsItem.target = self
        menu.addItem(settingsItem)
        
        menu.addItem(NSMenuItem.separator())
        
        let quitItem = NSMenuItem(
            title: "Quit VoiceType",
            action: #selector(quitApp),
            keyEquivalent: "q"
        )
        quitItem.target = self
        menu.addItem(quitItem)
        
        statusItem?.menu = menu
        
        $isRecording
            .receive(on: DispatchQueue.main)
            .sink { [weak self] recording in
                startStopItem.title = recording ? "Stop Recording" : "Start Recording"
            }
            .store(in: &cancellables)
    }
    
    // MARK: - Actions
    
    @objc private func showMenu() {
        statusItem?.button?.performClick(nil)
    }
    
    @objc private func toggleRecordingFromMenu() {
        if isRecording {
            NotificationCenter.default.post(name: .stopRecordingRequested, object: nil)
        } else {
            NotificationCenter.default.post(name: .startRecordingRequested, object: nil)
        }
    }
    
    @objc private func openSettings() {
        NotificationCenter.default.post(name: .showSettingsWindow, object: nil)
    }
    
    @objc private func quitApp() {
        logger.info("Quit requested from menu")
        NotificationCenter.default.post(name: .applicationWillQuit, object: nil)
        NSApplication.shared.terminate(nil)
    }
    
    // MARK: - State Updates
    
    func updateRecordingState(_ recording: Bool) {
        DispatchQueue.main.async {
            self.isRecording = recording
        }
    }
    
    func updateRecognizedText(_ text: String) {
        DispatchQueue.main.async {
            self.recognizedText = text
        }
    }
    
    func updateAudioLevel(_ level: Float) {
        DispatchQueue.main.async {
            self.audioLevel = level
        }
    }
    
    private func updateStatusIcon(recording: Bool) {
        guard let button = statusItem?.button else { return }
        
        if recording {
            button.image = NSImage(systemSymbolName: "record.circle.fill",
                                    accessibilityDescription: "Recording")
            button.image?.size = NSSize(width: 18, height: 18)
            if let image = button.image {
                image.isTemplate = false
                button.contentTintColor = .systemRed
            }
        } else {
            button.image = NSImage(systemSymbolName: "mic.fill",
                                    accessibilityDescription: "VoiceType")
            button.image?.size = NSSize(width: 18, height: 18)
            button.contentTintColor = nil
        }
    }
}
