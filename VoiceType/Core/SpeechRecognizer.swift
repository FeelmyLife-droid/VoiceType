import Foundation
import Speech
import AVFoundation

protocol SpeechRecognizerDelegate: AnyObject {
    func speechRecognizer(_ recognizer: SpeechRecognizer, didReceivePartialResult text: String)
    func speechRecognizer(_ recognizer: SpeechRecognizer, didReceiveFinalResult text: String)
    func speechRecognizer(_ recognizer: SpeechRecognizer, didFailWithError error: Error)
}

final class SpeechRecognizer: NSObject {
    static let shared = SpeechRecognizer()
    
    weak var delegate: SpeechRecognizerDelegate?
    
    var locale: Locale = Locale(identifier: "ru_RU") {
        didSet {
            setupRecognizer()
        }
    }
    
    private(set) var isAvailable: Bool = false
    private(set) var isRecognizing: Bool = false
    
    private var speechRecognizer: SFSpeechRecognizer?
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private let logger = Logger.shared
    private var cleanupWorkItem: DispatchWorkItem?
    
    private override init() {
        super.init()
        setupRecognizer()
    }
    
    private func setupRecognizer() {
        speechRecognizer = SFSpeechRecognizer(locale: locale)
        speechRecognizer?.delegate = self
        isAvailable = speechRecognizer?.isAvailable ?? false
        logger.info("Speech recognizer set up with locale: \(locale.identifier), available: \(isAvailable)")
    }
    
    // MARK: - Authorization
    
    func requestAuthorization() async -> SFSpeechRecognizerAuthorizationStatus {
        let status = SFSpeechRecognizer.authorizationStatus()
        
        switch status {
        case .notDetermined:
            logger.info("Requesting speech recognition authorization...")
            return await withCheckedContinuation { continuation in
                SFSpeechRecognizer.requestAuthorization { newStatus in
                    DispatchQueue.main.async {
                        self.logger.info("Speech recognition authorization status: \(newStatus.rawValue)")
                        continuation.resume(returning: newStatus)
                    }
                }
            }
        default:
            logger.debug("Speech recognition authorization status: \(status.rawValue)")
            return status
        }
    }
    
    // MARK: - Recognition Control
    
    func startRecognition() throws {
        guard !isRecognizing else {
            logger.warning("Recognition already in progress")
            return
        }
        
        guard SFSpeechRecognizer.authorizationStatus() == .authorized else {
            logger.error("Speech recognition not authorized")
            throw SpeechRecognizerError.notAuthorized
        }
        
        guard let recognizer = speechRecognizer, recognizer.isAvailable else {
            logger.error("Speech recognizer not available")
            throw SpeechRecognizerError.unavailable
        }
        
        recognitionTask?.cancel()
        recognitionTask = nil
        
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.requiresOnDeviceRecognition = false
        
        if #available(macOS 13.0, *) {
            request.addsPunctuation = true
        }
        
        self.recognitionRequest = request
        
        recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
            guard let self = self else { return }
            
            if let error = error {
                let nsError = error as NSError
                if nsError.domain == "kAFAssistantErrorDomain" && nsError.code == 216 {
                    self.logger.debug("Recognition task cancelled (expected)")
                    self.cleanup()
                    return
                }
                self.logger.error("Recognition error: \(error.localizedDescription)")
                DispatchQueue.main.async {
                    self.delegate?.speechRecognizer(self, didFailWithError: error)
                }
                self.cleanup()
                return
            }
            
            guard let result = result else { return }
            
            let text = result.bestTranscription.formattedString
            
            DispatchQueue.main.async {
                if result.isFinal {
                    self.logger.info("Final recognition result: \"\(text)\"")
                    self.delegate?.speechRecognizer(self, didReceiveFinalResult: text)
                    self.cleanup()
                } else {
                    self.delegate?.speechRecognizer(self, didReceivePartialResult: text)
                }
            }
        }
        
        isRecognizing = true
        logger.info("Speech recognition started")
    }
    
    func feedAudioBuffer(_ buffer: AVAudioPCMBuffer) {
        guard isRecognizing else { return }
        recognitionRequest?.append(buffer)
    }
    
    func stopRecognition() {
        guard isRecognizing else { return }
        
        recognitionRequest?.endAudio()
        // Не отменяем задачу — ждём финальный результат
        
        // Fallback: если финальный результат не пришёл за 5 секунд, принудительно очищаем
        cleanupWorkItem?.cancel()
        cleanupWorkItem = DispatchWorkItem { [weak self] in
            guard let self = self, self.isRecognizing else { return }
            self.logger.warning("Timeout waiting for final result, forcing cleanup")
            self.cleanup()
        }
        if let workItem = cleanupWorkItem {
            DispatchQueue.main.asyncAfter(deadline: .now() + 5.0, execute: workItem)
        }
        
        logger.info("Speech recognition endAudio sent, waiting for final result")
    }
    
    private func cleanup() {
        cleanupWorkItem?.cancel()
        cleanupWorkItem = nil
        recognitionRequest = nil
        recognitionTask = nil
        isRecognizing = false
        logger.info("Speech recognition cleaned up")
    }
    
    // MARK: - Language Support
    
    func setLocale(identifier: String) {
        locale = Locale(identifier: identifier)
        logger.info("Locale changed to: \(identifier)")
    }
    
    static func supportedLocales() -> [Locale] {
        return [
            Locale(identifier: "ru_RU"),
            Locale(identifier: "en_US"),
            Locale(identifier: "en_GB"),
            Locale(identifier: "de_DE"),
            Locale(identifier: "fr_FR"),
            Locale(identifier: "es_ES"),
            Locale(identifier: "it_IT"),
            Locale(identifier: "pt_BR"),
            Locale(identifier: "ja_JP"),
            Locale(identifier: "zh_CN"),
            Locale(identifier: "ko_KR"),
        ]
    }
}

extension SpeechRecognizer: SFSpeechRecognizerDelegate {
    func speechRecognizer(_ speechRecognizer: SFSpeechRecognizer, availabilityDidChange available: Bool) {
        isAvailable = available
        logger.info("Speech recognizer availability changed: \(available)")
    }
}

enum SpeechRecognizerError: Error, LocalizedError {
    case notAuthorized
    case unavailable
    case recognitionInProgress
    case audioBufferError
    
    var errorDescription: String? {
        switch self {
        case .notAuthorized:
            return "Speech recognition not authorized. Enable in System Settings > Privacy & Security."
        case .unavailable:
            return "Speech recognizer is not available. Check internet connection."
        case .recognitionInProgress:
            return "Recognition already in progress"
        case .audioBufferError:
            return "Error processing audio buffer"
        }
    }
}
