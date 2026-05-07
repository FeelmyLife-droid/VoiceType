import SwiftUI
import AppKit

struct RecordingOverlay: View {
    @EnvironmentObject var controller: RecordingOverlayController
    
    @State private var pulseScale: CGFloat = 1.0
    @State private var timerText: String = "00:00"
    @State private var startTime: Date?
    @State private var timer: Timer?
    
    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 12) {
                RecordingDot(isRecording: controller.isRecording, pulseScale: pulseScale)
                    .onAppear {
                        withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) {
                            pulseScale = 1.2
                        }
                    }
                
                Text(controller.isRecording ? "Listening..." : "Ready")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundColor(.primary)
                
                Spacer()
                
                Text(timerText)
                    .font(.system(size: 14, weight: .medium, design: .monospaced))
                    .foregroundColor(.secondary)
                    .frame(width: 50, alignment: .trailing)
            }
            
            AudioWaveView(audioLevel: controller.audioLevel)
                .frame(height: 40)
            
            if !controller.recognizedText.isEmpty {
                ScrollView {
                    Text(controller.recognizedText)
                        .font(.system(size: 14, weight: .regular))
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .lineLimit(3)
                }
                .frame(maxHeight: 60)
            } else {
                Text("Say something...")
                    .font(.system(size: 13, weight: .regular))
                    .foregroundColor(Color(nsColor: .tertiaryLabelColor))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(height: 40)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .frame(width: 320)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.white.opacity(0.15), lineWidth: 0.5)
        )
        .shadow(color: .black.opacity(0.15), radius: 20, x: 0, y: 8)
        .onAppear {
            if controller.isRecording {
                startTimer()
            }
        }
        .onChange(of: controller.isRecording) { newValue in
            if newValue {
                startTimer()
            } else {
                stopTimer()
                timerText = "00:00"
            }
        }
    }
    
    private func startTimer() {
        startTime = Date()
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in
            guard let startTime = startTime else { return }
            let elapsed = Date().timeIntervalSince(startTime)
            let minutes = Int(elapsed) / 60
            let seconds = Int(elapsed) % 60
            timerText = String(format: "%02d:%02d", minutes, seconds)
        }
    }
    
    private func stopTimer() {
        timer?.invalidate()
        timer = nil
        startTime = nil
    }
}

// MARK: - Recording Dot

struct RecordingDot: View {
    let isRecording: Bool
    let pulseScale: CGFloat
    
    var body: some View {
        Circle()
            .fill(isRecording ? Color.red : Color.green)
            .frame(width: 10, height: 10)
            .scaleEffect(pulseScale)
    }
}

// MARK: - Audio Wave

struct AudioWaveView: View {
    let audioLevel: Float
    private let barCount = 20
    
    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<barCount, id: \.self) { index in
                WaveBar(
                    index: index,
                    totalCount: barCount,
                    audioLevel: audioLevel
                )
            }
        }
        .frame(maxWidth: .infinity)
    }
}

struct WaveBar: View {
    let index: Int
    let totalCount: Int
    let audioLevel: Float
    @State private var randomSeed: CGFloat
    
    init(index: Int, totalCount: Int, audioLevel: Float) {
        self.index = index
        self.totalCount = totalCount
        self.audioLevel = audioLevel
        self._randomSeed = State(initialValue: CGFloat.random(in: 0.3...1.0))
    }
    
    private var normalizedLevel: CGFloat {
        let minDB: Float = -60.0
        let maxDB: Float = 0.0
        let clamped = max(minDB, min(maxDB, audioLevel))
        let normalized = (clamped - minDB) / (maxDB - minDB)
        return CGFloat(normalized)
    }
    
    private var barHeight: CGFloat {
        let centerDistance = abs(CGFloat(index) - CGFloat(totalCount - 1) / 2.0)
        let centerWeight = 1.0 - (centerDistance / (CGFloat(totalCount) / 2.0)) * 0.4
        let baseHeight: CGFloat = 4
        let maxHeight: CGFloat = 32
        let dynamicHeight = baseHeight + (maxHeight - baseHeight) * normalizedLevel * centerWeight * randomSeed
        return dynamicHeight
    }
    
    var body: some View {
        RoundedRectangle(cornerRadius: 2, style: .continuous)
            .fill(barColor)
            .frame(width: 6, height: barHeight)
            .animation(.easeInOut(duration: 0.1), value: audioLevel)
    }
    
    private var barColor: Color {
        if normalizedLevel > 0.7 {
            return .orange.opacity(0.9)
        } else if normalizedLevel > 0.3 {
            return .red.opacity(0.8)
        } else {
            return .red.opacity(0.5)
        }
    }
}

// MARK: - Overlay Window Controller

final class RecordingOverlayController: ObservableObject {
    static let shared = RecordingOverlayController()
    
    @Published var isRecording = false
    @Published var recognizedText = ""
    @Published var audioLevel: Float = -60.0
    
    private var panel: NSPanel?
    private var isVisible = false
    
    private init() {}
    
    func show() {
        guard !isVisible else { return }
        
        DispatchQueue.main.async { [weak self] in
            self?.createAndShowPanel()
        }
    }
    
    func hide() {
        guard isVisible else { return }
        
        DispatchQueue.main.async { [weak self] in
            self?.panel?.orderOut(nil)
            self?.panel = nil
            self?.isVisible = false
            self?.isRecording = false
            self?.recognizedText = ""
            self?.audioLevel = -60.0
        }
    }
    
    private func createAndShowPanel() {
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 320, height: 160),
            styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isOpaque = false
        panel.ignoresMouseEvents = false
        
        let contentView = RecordingOverlay()
            .environmentObject(self)
        
        let hostingController = NSHostingController(rootView: contentView)
        hostingController.view.frame = NSRect(x: 0, y: 0, width: 320, height: 160)
        panel.contentView = hostingController.view
        
        positionPanel(panel)
        
        self.panel = panel
        self.isVisible = true
        self.isRecording = true
        
        panel.orderFrontRegardless()
    }
    
    private func positionPanel(_ panel: NSPanel) {
        guard let screen = NSScreen.main ?? NSScreen.screens.first else { return }
        let screenFrame = screen.visibleFrame
        let panelSize = panel.frame.size
        let x = screenFrame.midX - panelSize.width / 2
        let y = screenFrame.maxY - panelSize.height - 40
        panel.setFrameOrigin(NSPoint(x: x, y: y))
    }
    
    func updateAudioLevel(_ level: Float) {
        audioLevel = level
    }
}
