import Foundation

/// Seam for the app's synthesized reminder sound so tests can verify when it is played.
@MainActor
protocol SoundPlaying {
    func playPikachuChime()
}
