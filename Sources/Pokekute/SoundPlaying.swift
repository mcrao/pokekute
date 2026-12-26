import Foundation

/// Seam for the bundled Pikachu sounds so tests can verify when each one is played.
@MainActor
protocol SoundPlaying {
    /// Plays `pikachu.wav` when a break reminder finishes or the user tests the sound.
    func playBreakReminderSound()
    /// Plays `pika.wav` when the user clicks the pet without dragging it.
    func playPetClickSound()
}
