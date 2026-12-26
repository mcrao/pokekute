import CoreGraphics
import Foundation

public enum Perch: String, Codable, CaseIterable, Sendable {
    case islandLeading
    case islandTrailing
    case cornerLeading
    case cornerTrailing

    public var isIsland: Bool {
        self == .islandLeading || self == .islandTrailing
    }

    public var isLeading: Bool {
        self == .islandLeading || self == .cornerLeading
    }

    public var title: String {
        switch self {
        case .islandLeading: return "Island · left"
        case .islandTrailing: return "Island · right"
        case .cornerLeading: return "Corner · bottom left"
        case .cornerTrailing: return "Corner · bottom right"
        }
    }

    /// Clockwise tour used by "Move to next perch" and roaming.
    public var next: Perch {
        switch self {
        case .islandLeading: return .islandTrailing
        case .islandTrailing: return .cornerTrailing
        case .cornerTrailing: return .cornerLeading
        case .cornerLeading: return .islandLeading
        }
    }
}
