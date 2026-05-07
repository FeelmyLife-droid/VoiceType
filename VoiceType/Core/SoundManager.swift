import Foundation
import AppKit

enum RecordingEvent {
    case started
    case stopped
    case cancelled
    case error
}

final class SoundManager {
    static let shared = SoundManager()
    
    private let logger = Logger.shared
    
    private var startSound: NSSound?
    private var stopSound: NSSound?
    private var errorSound: NSSound?
    private var cancelSound: NSSound?
    
    private var isMuted: Bool = false
    private var volume: Float = 0.7
    
    private init() {
        setupSounds()
    }
    
    private func setupSounds() {
        startSound = NSSound(named: "Glass")
        stopSound = NSSound(named: "Tink")
        errorSound = NSSound(named: "Basso")
        cancelSound = NSSound(named: "Pop")
        
        if startSound == nil {
            logger.warning("Start sound (Glass) not found, will use beep fallback")
        }
        if stopSound == nil {
            logger.warning("Stop sound (Tink) not found, will use beep fallback")
        }
        if errorSound == nil {
            logger.warning("Error sound (Basso) not found, will use beep fallback")
        }
    }
    
    // MARK: - Playback Controls
    
    func playStartSound() {
        play(event: .started)
    }
    
    func playStopSound() {
        play(event: .stopped)
    }
    
    func playErrorSound() {
        play(event: .error)
    }
    
    func playCancelledSound() {
        play(event: .cancelled)
    }
    
    func play(event: RecordingEvent) {
        guard !isMuted else { return }
        
        var sound: NSSound?
        
        switch event {
        case .started:
            sound = startSound
            logger.debug("Playing start sound")
        case .stopped:
            sound = stopSound
            logger.debug("Playing stop sound")
        case .cancelled:
            sound = cancelSound
            logger.debug("Playing cancelled sound")
        case .error:
            sound = errorSound
            logger.debug("Playing error sound")
        }
        
        if let sound = sound {
            sound.volume = volume
            let played = sound.play()
            if !played {
                logger.warning("Failed to play sound for event: \(event)")
                NSSound.beep()
            }
        } else {
            logger.debug("No sound available for event: \(event), using beep")
            NSSound.beep()
        }
    }
    
    // MARK: - Volume & Mute
    
    func setVolume(_ vol: Float) {
        volume = max(0.0, min(1.0, vol))
        logger.debug("Sound volume set to \(volume)")
    }
    
    func setMuted(_ muted: Bool) {
        isMuted = muted
        logger.debug("Sound muted: \(muted)")
    }
    
    func toggleMute() {
        isMuted.toggle()
        logger.debug("Sound muted toggled: \(isMuted)")
    }
}
