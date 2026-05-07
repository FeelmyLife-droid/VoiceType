# 🎙️ VoiceType

[![Swift](https://img.shields.io/badge/Swift-5.9-orange.svg)](https://swift.org)
[![macOS](https://img.shields.io/badge/macOS-13.0+-blue.svg)](https://www.apple.com/macos)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

> **Hands-free voice typing for macOS.**  
> Press a hotkey, speak, and watch your words appear in any app.

VoiceType is a lightweight menu-bar app that turns your voice into text using Apple's native speech recognition. It lives in the background, has no Dock icon, and works globally — just press `⌘⇧Space` in any text field and start speaking.

<!-- Replace with a demo GIF -->
<!-- ![Demo](docs/demo.gif) -->

---

## ✨ Features

| Feature | Description |
|---------|-------------|
| 🎙️ **Voice-to-Text** | Real-time speech recognition via Apple's `Speech.framework` |
| ⌨️ **Global Hotkey** | `⌘⇧Space` works from any app, anytime |
| 🎚️ **Audio Visualizer** | Live waveform + recording timer in a floating overlay |
| ⏱️ **Auto-Stop** | Recording stops automatically after 1.5 s of silence |
| 📝 **Smart Injection** | Types text via virtual keyboard (`CGEvent`) or pastes from clipboard |
| 🔒 **Privacy-First** | Uses on-device + cloud recognition; no third-party servers |
| 🚀 **Menu-Bar Only** | Runs as `LSUIElement` — no Dock icon, no window clutter |
| 🔧 **Settings** | Language, hotkey, silence threshold, clipboard fallback |
| 🔔 **Audio Cues** | Sound feedback on start/stop |

---

## 📋 Requirements

- **macOS** 13.0+ (Ventura or later)
- **Xcode** 15+ (for building from source)
- **Permissions** (granted on first launch):
  - 🎤 **Microphone** — for audio capture
  - 🗣️ **Speech Recognition** — for voice-to-text
  - ♿ **Accessibility** — for typing into other applications

---

## 🚀 Installation

### Option 1 — Pre-built `.app`
1. Download the latest `VoiceType.app` from [Releases](../../releases).
2. Drag it to your **Applications** folder.
3. Launch it.  
   > ⚠️ If macOS warns about an unidentified developer, go to **System Settings → Privacy & Security → Security** and click **Open Anyway**.

### Option 2 — Build from source
```bash
git clone https://github.com/yourusername/VoiceType.git
cd VoiceType
xcodebuild -project VoiceType.xcodeproj -scheme VoiceType -configuration Release build
```
The compiled `.app` will be located at:
```
~/Library/Developer/Xcode/DerivedData/VoiceType-*/Build/Products/Release/VoiceType.app
```

---

## 🎯 Usage

1. **Activate** — Press `⌘⇧Space` in any text field (Terminal, Notes, Browser, etc.).
2. **Speak** — A floating overlay appears with a live audio waveform and timer.
3. **Pause** — Stop talking; after ~1.5 s of silence recording auto-stops.
4. **Result** — The recognized text is injected into the app you were using before activation.

### Menu-Bar Menu
Click the 🎙️ icon in the menu bar to:
- **Start / Stop Recording**
- **Settings…** (`⌘,`)
- **Quit VoiceType** (`⌘Q`)

---

## 🔐 Permissions

VoiceType needs three system permissions. The app will prompt you when they are required.

| Permission | Why it is needed | How to grant |
|------------|-----------------|--------------|
| **Microphone** | Captures your voice for recognition | `System Settings → Privacy & Security → Microphone → VoiceType` |
| **Speech Recognition** | Converts audio to text | `System Settings → Privacy & Security → Speech Recognition → VoiceType` |
| **Accessibility** | Simulates keystrokes to type text into other apps | `System Settings → Privacy & Security → Accessibility → VoiceType` |

> **Tip:** If text injection does not work, 99 % of the time the **Accessibility** permission is missing.

---

## 💻 Moving to Another Mac

`VoiceType.app` is a self-contained bundle — just copy it.

```bash
# Copy to a USB drive / cloud / AirDrop
cp -R /Applications/VoiceType.app /Volumes/MyUSB/

# On the new Mac, copy to Applications
cp -R /Volumes/MyUSB/VoiceType.app /Applications/
```

After copying, launch the app and grant the three permissions listed above.  
If Gatekeeper blocks the app, go to **System Settings → Privacy & Security → Security** and click **Open Anyway**.

---

## 🛠️ Development

### Project Structure
```
VoiceType/
├── VoiceType/
│   ├── VoiceTypeApp.swift           # App entry point & coordinator
│   ├── Core/
│   │   ├── StatusBarManager.swift   # Menu-bar item & menu
│   │   ├── HotKeyManager.swift      # Carbon global hotkey (⌘⇧Space)
│   │   ├── AudioCaptureManager.swift # AVAudioEngine + silence detection
│   │   ├── SpeechRecognizer.swift   # SFSpeechRecognizer wrapper
│   │   ├── TextInjector.swift       # CGEvent virtual keyboard / clipboard paste
│   │   ├── SoundManager.swift       # Start/stop sound effects
│   │   └── AutoLauncher.swift       # Login item via LaunchAgent
│   ├── UI/
│   │   ├── RecordingOverlay.swift   # Floating overlay with waveform & timer
│   │   └── SettingsView.swift       # SwiftUI preferences window
│   └── Utils/
│       ├── Logger.swift             # OSLog wrapper
│       └── Permissions.swift        # Permission helpers
├── VoiceType.xcodeproj/
└── Info.plist                       # LSUIElement, entitlements
```

### Tech Stack
- **Swift 5.9** + SwiftUI
- **Speech.framework** — on-device & cloud speech recognition
- **AVFoundation** — real-time audio capture
- **Carbon.framework** — global hotkey registration
- **CoreGraphics** — low-level event posting (`CGEvent`)
- **ServiceManagement** — LaunchAgent auto-start

---

## 📝 License

MIT License — see [LICENSE](LICENSE) for details.

---

<p align="center">
  Made with 🎙️ for macOS
</p>
