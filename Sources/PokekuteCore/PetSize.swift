import CoreGraphics
import Foundation

public enum PetSize: String, Codable, CaseIterable, Sendable {
    case small
    case medium
    case large

    /// Displayed edge length in points for every character, including custom and imported ones.
    /// Medium is 72 pt (48 canvas pixels at 1.5× or 24 at 3×) so the pet stays compact beside the notch.
    public var points: CGFloat {
        switch self {
        case .small: return 48
        case .medium: return 72
        case .large: return 96
        }
    }

    public var title: String {
        switch self {
        case .small: return "Small"
        case .medium: return "Medium"
        case .large: return "Large"
        }
    }
}
