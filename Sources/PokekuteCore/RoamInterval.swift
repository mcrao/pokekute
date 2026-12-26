import CoreGraphics
import Foundation

public enum RoamInterval: Int, Codable, CaseIterable, Sendable {
    case thirtySeconds = 30
    case ninetySeconds = 90
    case threeMinutes = 180
    case fiveMinutes = 300

    public var seconds: TimeInterval { TimeInterval(rawValue) }

    /// Snaps a stored number of seconds to the nearest supported option, bounding it to the
    /// supported range. Ties prefer the longer interval.
    public static func clamped(seconds: Int) -> RoamInterval {
        let values = allCases.map(\.rawValue)
        let bounded = min(max(seconds, values.min() ?? 0), values.max() ?? 0)
        return allCases.reduce(RoamInterval.thirtySeconds) { best, option in
            abs(option.rawValue - bounded) <= abs(best.rawValue - bounded) ? option : best
        }
    }

    public var title: String {
        switch self {
        case .thirtySeconds: return "Every 30 seconds"
        case .ninetySeconds: return "Every 90 seconds"
        case .threeMinutes: return "Every 3 minutes"
        case .fiveMinutes: return "Every 5 minutes"
        }
    }
}
