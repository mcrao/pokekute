import Foundation
@testable import Pokekute

/// Records reminder chimes without touching audio hardware.
@MainActor
final class FakeSoundPlayer: SoundPlaying {
    private(set) var playCount = 0

    func playPikachuChime() {
        playCount += 1
    }
}
