import AppKit
import Foundation

/// Plays the synthesized break chime through the default audio output; failures simply stay silent.
@MainActor
final class PikachuSoundPlayer: SoundPlaying {
    private let data: Data
    private var activeSound: NSSound?

    init(data: Data = PikachuChime.wavData()) {
        self.data = data
    }

    func playPikachuChime() {
        activeSound?.stop()
        guard let sound = NSSound(data: data) else { return }
        activeSound = sound
        sound.play()
    }
}
