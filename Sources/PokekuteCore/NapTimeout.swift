import CoreGraphics
import Foundation

public enum NapTimeout: Int, Codable, CaseIterable, Sendable {
    case never = 0
    case oneMinute = 60
    case threeMinutes = 180
    case fiveMinutes = 300
    case fifteenMinutes = 900

    public var seconds: TimeInterval { TimeInterval(rawValue) }

    /// Snaps a stored number of seconds to the nearest supported option, bounding it to the
    /// supported range. Ties prefer the longer timeout so a pet never naps sooner than configured.
    public static func clamped(seconds: Int) -> NapTimeout {
        let values = allCases.map(\.rawValue)
        let bounded = min(max(seconds, values.min() ?? 0), values.max() ?? 0)
        return allCases.reduce(NapTimeout.never) { best, option in
            abs(option.rawValue - bounded) <= abs(best.rawValue - bounded) ? option : best
        }
    }

    public var title: String {
        switch self {
        case .never: return "Never"
        case .oneMinute: return "After 1 minute"
        case .threeMinutes: return "After 3 minutes"
        case .fiveMinutes: return "After 5 minutes"
        case .fifteenMinutes: return "After 15 minutes"
        }
    }
}
