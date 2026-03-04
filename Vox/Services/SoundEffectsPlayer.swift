import AppKit

enum SoundCue {
    case start
    case stop
    case paste
    case error
}

protocol SoundPlaying: AnyObject {
    func play(_ cue: SoundCue)
}

final class SoundEffectsPlayer: SoundPlaying {
    func play(_ cue: SoundCue) {
        switch cue {
        case .start:
            NSSound(named: "Glass")?.play()
        case .stop:
            NSSound(named: "Tink")?.play()
        case .paste:
            NSSound(named: "Ping")?.play()
        case .error:
            NSSound.beep()
        }
    }
}
