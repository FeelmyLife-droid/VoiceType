import SwiftUI
import Carbon
import ServiceManagement

struct SettingsView: View {
    @AppStorage("hotkeyKeyCode") private var hotkeyKeyCode: Int = 49
    @AppStorage("hotkeyModifiers") private var hotkeyModifiers: Int = 7680
    @AppStorage("recognitionLocale") private var recognitionLocale: String = "ru_RU"
    @AppStorage("silenceThreshold") private var silenceThreshold: Double = -40.0
    @AppStorage("silenceDuration") private var silenceDuration: Double = 1.5
    @AppStorage("autoLaunch") private var autoLaunch: Bool = false
    @AppStorage("useClipboardFallback") private var useClipboardFallback: Bool = false
    @AppStorage("soundEnabled") private var soundEnabled: Bool = true
    
    @State private var showingResetAlert = false
    @State private var selectedTab = 0
    
    private let locales = [
        ("Russian", "ru_RU"),
        ("English (US)", "en_US"),
        ("English (UK)", "en_GB"),
        ("German", "de_DE"),
        ("French", "fr_FR"),
        ("Spanish", "es_ES"),
        ("Auto-detect", "auto")
    ]
    
    private var hotkeyDescription: String {
        var parts: [String] = []
        let mods = hotkeyModifiers
        if (mods & Int(cmdKey)) != 0 { parts.append("⌘") }
        if (mods & Int(optionKey)) != 0 { parts.append("⌥") }
        if (mods & Int(shiftKey)) != 0 { parts.append("⇧") }
        if (mods & Int(controlKey)) != 0 { parts.append("⌃") }
        
        let keyNames: [Int: String] = [
            49: "Space",
            36: "↵",
            48: "⇥",
            53: "⎋",
            51: "⌫",
            117: "⌦",
            123: "←", 124: "→", 125: "↓", 126: "↑",
            122: "F1", 120: "F2", 99: "F3", 118: "F4",
            96: "F5", 97: "F6", 98: "F7", 100: "F8",
            101: "F9", 109: "F10", 103: "F11", 111: "F12"
        ]
        
        let keyName = keyNames[hotkeyKeyCode] ?? "Key(\(hotkeyKeyCode))"
        parts.append(keyName)
        
        return parts.joined()
    }
    
    var body: some View {
        TabView(selection: $selectedTab) {
            generalTab
                .tabItem {
                    Label("General", systemImage: "gear")
                }
                .tag(0)
            
            audioTab
                .tabItem {
                    Label("Audio", systemImage: "waveform")
                }
                .tag(1)
            
            advancedTab
                .tabItem {
                    Label("Advanced", systemImage: "gearshape.2")
                }
                .tag(2)
        }
        .frame(width: 480, height: 340)
        .padding()
    }
    
    // MARK: - General Tab
    
    private var generalTab: some View {
        Form {
            Section {
                HStack {
                    Text("Shortcut")
                        .frame(width: 100, alignment: .leading)
                    
                    Text(hotkeyDescription)
                        .font(.system(.body, design: .monospaced))
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.secondary.opacity(0.1))
                        .cornerRadius(6)
                }
                
                HStack {
                    Text("Language")
                        .frame(width: 100, alignment: .leading)
                    
                    Picker("", selection: $recognitionLocale) {
                        ForEach(locales, id: \.1) { name, code in
                            Text(name).tag(code)
                        }
                    }
                    .pickerStyle(.menu)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                
                HStack {
                    Text("Sounds")
                        .frame(width: 100, alignment: .leading)
                    Toggle("Enable sound effects", isOn: $soundEnabled)
                }
            } header: {
                Text("Recognition")
                    .font(.headline)
                    .foregroundColor(.primary)
            }
            
            Section {
                Toggle("Use clipboard for text insertion", isOn: $useClipboardFallback)
                    .help("Copy text to clipboard and paste instead of simulating keystrokes")
            } header: {
                Text("Text Insertion")
                    .font(.headline)
                    .foregroundColor(.primary)
            }
        }
        .formStyle(.grouped)
    }
    
    // MARK: - Audio Tab
    
    private var audioTab: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Silence threshold")
                            .frame(width: 130, alignment: .leading)
                        Text("\(Int(silenceThreshold)) dB")
                            .foregroundColor(.secondary)
                            .frame(width: 60, alignment: .trailing)
                    }
                    
                    Slider(value: $silenceThreshold, in: -60...(-20), step: 1)
                        .tint(.red)
                }
                
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Silence duration")
                            .frame(width: 130, alignment: .leading)
                        Text(String(format: "%.1f s", silenceDuration))
                            .foregroundColor(.secondary)
                            .frame(width: 60, alignment: .trailing)
                    }
                    
                    Slider(value: $silenceDuration, in: 0.5...3.0, step: 0.1)
                        .tint(.red)
                }
            } header: {
                Text("Silence Detection")
                    .font(.headline)
                    .foregroundColor(.primary)
            }
            
            Section {
                HStack {
                    Text("These settings control when recording automatically stops.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    Spacer()
                    
                    Button("Test Microphone") {
                        testMicrophone()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
        }
        .formStyle(.grouped)
    }
    
    // MARK: - Advanced Tab
    
    private var advancedTab: some View {
        Form {
            Section {
                Toggle("Launch at login", isOn: $autoLaunch)
                    .onChange(of: autoLaunch) { newValue in
                        if newValue {
                            let success = AutoLauncher.shared.enableAutoLaunch()
                            if !success {
                                autoLaunch = false
                            }
                        } else {
                            AutoLauncher.shared.disableAutoLaunch()
                        }
                    }
            } header: {
                Text("Startup")
                    .font(.headline)
                    .foregroundColor(.primary)
            }
            
            Section {
                HStack {
                    Text("Reset all settings to defaults")
                        .frame(maxWidth: .infinity, alignment: .leading)
                    
                    Button("Reset") {
                        showingResetAlert = true
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .alert("Reset Settings", isPresented: $showingResetAlert) {
                        Button("Cancel", role: .cancel) { }
                        Button("Reset", role: .destructive) {
                            resetToDefaults()
                        }
                    } message: {
                        Text("This will reset all settings to their default values.")
                    }
                }
            } header: {
                Text("Reset")
                    .font(.headline)
                    .foregroundColor(.primary)
            }
            
            Section {
                HStack {
                    Text("Version")
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text("1.0.0 (1)")
                        .foregroundColor(.secondary)
                }
                
                HStack {
                    Text("Build")
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text("2026.05.07")
                        .foregroundColor(.secondary)
                }
            } header: {
                Text("About")
                    .font(.headline)
                    .foregroundColor(.primary)
            }
        }
        .formStyle(.grouped)
    }
    
    // MARK: - Actions
    
    private func testMicrophone() {
        Logger.shared.info("Test microphone requested from settings")
        Task {
            do {
                try AudioCaptureManager.shared.startRecording()
                try? await Task.sleep(nanoseconds: 3_000_000_000)
                AudioCaptureManager.shared.stopRecording()
            } catch {
                Logger.shared.error("Microphone test failed: \(error.localizedDescription)")
            }
        }
    }
    
    private func resetToDefaults() {
        hotkeyKeyCode = 49
        hotkeyModifiers = 7680
        recognitionLocale = "ru_RU"
        silenceThreshold = -40.0
        silenceDuration = 1.5
        autoLaunch = false
        useClipboardFallback = false
        soundEnabled = true
        
        Logger.shared.info("Settings reset to defaults")
    }
}

// MARK: - Settings Window Controller

final class SettingsWindowController: NSObject {
    static let shared = SettingsWindowController()
    
    private var window: NSWindow?
    
    private override init() {}
    
    func show() {
        if let window = window {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }
        
        let settingsView = SettingsView()
        let hostingView = NSHostingView(rootView: settingsView)
        
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 520, height: 400),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        
        window.title = "VoiceType Settings"
        window.contentView = hostingView
        window.center()
        window.isReleasedWhenClosed = false
        window.delegate = self
        
        self.window = window
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
    
    func close() {
        window?.close()
    }
}

extension SettingsWindowController: NSWindowDelegate {
    func windowWillClose(_ notification: Notification) {
        // Window is kept in memory (isReleasedWhenClosed = false)
    }
}
