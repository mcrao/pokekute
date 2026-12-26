import Foundation

public enum ReactionSensitivity: String, Codable, CaseIterable, Sendable {
    case relaxed
    case balanced
    case energetic

    /// Key presses within a rolling one-second window that start a frenzy.
    public var frenzyThreshold: Int {
        switch self {
        case .relaxed: return 12
        case .balanced: return 8
        case .energetic: return 5
        }
    }

    /// The rolling count must drop below this before frenzy ends (hysteresis).
    public var calmThreshold: Int {
        switch self {
        case .relaxed: return 6
        case .balanced: return 4
        case .energetic: return 3
        }
    }
}
