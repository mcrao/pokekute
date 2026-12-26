import Foundation
@testable import Pokekute

/// Records bundled sound playback without touching audio hardware.
@MainActor
final class FakeSoundPlayer: SoundPlaying {
    private(set) var breakReminderPlayCount = 0
    private(set) var petClickPlayCount = 0

    func playBreakReminderSound() {
        breakReminderPlayCount += 1
    }

    func playPetClickSound() {
        petClickPlayCount += 1
    }
}
