import AppKit
import Foundation

/// The two WAV clips bundled inside the app's resource bundle.
enum PikachuSoundAssets {
    static let breakReminder = load(named: "pikachu")
    static let petClick = load(named: "pika")

    private static func load(named name: String) -> Data? {
        // The packaged app puts the WAVs directly in Contents/Resources; `swift run` and tests keep
        // SwiftPM's resource bundle beside the executable (or one directory above the test runner).
        if let url = Bundle.main.url(forResource: name, withExtension: "wav") {
            return try? Data(contentsOf: url)
        }
        for start in [Bundle.main.bundleURL, Bundle(for: PikachuSoundPlayer.self).bundleURL] {
            var directory = start
            for _ in 0..<4 {
                let bundleURL = directory.appendingPathComponent("Pokekute_Pokekute.bundle")
                if let bundle = Bundle(path: bundleURL.path),
                   let url = bundle.url(forResource: name, withExtension: "wav") {
                    return try? Data(contentsOf: url)
                }
                directory.deleteLastPathComponent()
            }
        }
        return nil
    }
}

/// Plays the bundled Pikachu WAVs through the default audio output; missing or unreadable sounds
/// simply stay silent. Separate slots let the reminder and pet click overlap without cutting each other off.
@MainActor
final class PikachuSoundPlayer: SoundPlaying {
    private let breakData: Data?
    private let clickData: Data?
    private var breakSound: NSSound?
    private var clickSound: NSSound?

    init(breakData: Data? = PikachuSoundAssets.breakReminder, clickData: Data? = PikachuSoundAssets.petClick) {
        self.breakData = breakData
        self.clickData = clickData
    }

    func playBreakReminderSound() {
        breakSound?.stop()
        guard let sound = makeSound(breakData) else { return }
        breakSound = sound
        sound.play()
    }

    func playPetClickSound() {
        clickSound?.stop()
        guard let sound = makeSound(clickData) else { return }
        clickSound = sound
        sound.play()
    }

    private func makeSound(_ data: Data?) -> NSSound? {
        guard let data else { return nil }
        return NSSound(data: data)
    }
}
