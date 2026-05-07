import Foundation
import AVFoundation

protocol AudioCaptureDelegate: AnyObject {
    func audioCaptureDidStart()
    func audioCaptureDidStop()
    func audioCaptureDidDetectSilence()
    func audioCapture(_ manager: AudioCaptureManager, didCapture buffer: AVAudioPCMBuffer, rmsLevel: Float)
}

final class AudioCaptureManager {
    static let shared = AudioCaptureManager()
    
    weak var delegate: AudioCaptureDelegate?
    
    private(set) var isRecording: Bool = false
    var silenceThreshold: Float = -40.0
    var silenceDuration: TimeInterval = 1.5
    
    private var audioEngine: AVAudioEngine?
    private var silenceTimer: Timer?
    private var recordingStartTime: Date?
    private let recordingQueue = DispatchQueue(label: "com.voicetype.audio", qos: .userInitiated)
    private let logger = Logger.shared
    
    private var currentRMSLevel: Float = -60.0
    private var silenceStartTime: Date?
    
    private init() {}
    
    // MARK: - Recording Control
    
    func startRecording() throws {
        guard !isRecording else {
            logger.warning("Recording already in progress")
            return
        }
        
        let engine = AVAudioEngine()
        self.audioEngine = engine
        
        let inputNode = engine.inputNode
        let format = inputNode.outputFormat(forBus: 0)
        
        guard format.sampleRate > 0 else {
            logger.error("Invalid audio format: sampleRate=\(format.sampleRate)")
            throw AudioCaptureError.invalidFormat
        }
        
        inputNode.installTap(onBus: 0,
                             bufferSize: 4096,
                             format: format) { [weak self] buffer, _ in
            self?.processAudioBuffer(buffer)
        }
        
        try engine.start()
        
        isRecording = true
        recordingStartTime = Date()
        silenceStartTime = nil
        currentRMSLevel = -60.0
        
        logger.info("Recording started")
        delegate?.audioCaptureDidStart()
    }
    
    func stopRecording() {
        guard isRecording else { return }
        
        silenceTimer?.invalidate()
        silenceTimer = nil
        
        if let engine = audioEngine {
            engine.inputNode.removeTap(onBus: 0)
            engine.stop()
        }
        audioEngine = nil
        
        isRecording = false
        recordingStartTime = nil
        silenceStartTime = nil
        currentRMSLevel = -60.0
        
        logger.info("Recording stopped")
        delegate?.audioCaptureDidStop()
    }
    
    // MARK: - Audio Processing
    
    private func processAudioBuffer(_ buffer: AVAudioPCMBuffer) {
        let rms = calculateRMS(buffer)
        currentRMSLevel = rms
        logger.debug("Audio RMS: \(String(format: "%.1f", rms)) dB")
        
        recordingQueue.async { [weak self] in
            guard let self = self else { return }
            
            self.delegate?.audioCapture(self, didCapture: buffer, rmsLevel: rms)
            
            let threshold = self.silenceThreshold
            if rms < threshold {
                if self.silenceStartTime == nil {
                    self.silenceStartTime = Date()
                    self.logger.debug("Silence detected, starting timer (RMS: \(rms) dB)")
                }
                
                if let startTime = self.silenceStartTime,
                   Date().timeIntervalSince(startTime) >= self.silenceDuration {
                    self.logger.info("Silence duration exceeded (\(self.silenceDuration)s), auto-stopping")
                    DispatchQueue.main.async {
                        self.delegate?.audioCaptureDidDetectSilence()
                    }
                    self.silenceStartTime = nil
                }
            } else {
                if self.silenceStartTime != nil {
                    self.logger.debug("Sound resumed, resetting silence timer (RMS: \(rms) dB)")
                }
                self.silenceStartTime = nil
            }
        }
    }
    
    private func calculateRMS(_ buffer: AVAudioPCMBuffer) -> Float {
        guard let channelData = buffer.floatChannelData else { return -60.0 }
        
        let channelDataValue = channelData.pointee
        let channelDataValueArray = stride(from: 0,
                                            to: Int(buffer.frameLength),
                                            by: buffer.stride)
            .map { channelDataValue[$0] }
        
        let rms = sqrt(channelDataValueArray.map { $0 * $0 }.reduce(0, +) / Float(buffer.frameLength))
        
        guard rms > 0 else { return -60.0 }
        
        let db = 20 * log10(rms)
        return max(-60.0, min(0.0, db))
    }
    
    var recordingDuration: TimeInterval? {
        guard let startTime = recordingStartTime else { return nil }
        return Date().timeIntervalSince(startTime)
    }
}

enum AudioCaptureError: Error, LocalizedError {
    case invalidFormat
    case engineStartFailed(String)
    case noMicrophoneAccess
    
    var errorDescription: String? {
        switch self {
        case .invalidFormat:
            return "Invalid audio format from input device"
        case .engineStartFailed(let msg):
            return "Failed to start audio engine: \(msg)"
        case .noMicrophoneAccess:
            return "Microphone access not granted"
        }
    }
}
