import CoreGraphics
import Foundation

public enum PetSize: String, Codable, CaseIterable, Sendable {
    case small
    case medium
    case large

    /// Integer multiples of the default 48-pixel canvas keep every art pixel square.
    public var points: CGFloat {
        switch self {
        case .small: return 48
        case .medium: return 96
        case .large: return 144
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
