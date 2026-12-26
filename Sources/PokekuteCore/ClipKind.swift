import CoreGraphics
import Foundation

public enum ClipKind: String, CaseIterable, Codable, Sendable {
    case idle
    case blink
    case ears
    case wink
    case tailWag
    case cheer
    case typing
    case frenzy
    case sleep
    case walk

    /// Looping clips repeat until the brain switches away; one-shots finish and fall back to idle.
    public var isLooping: Bool {
        switch self {
        case .idle, .typing, .frenzy, .sleep, .walk: return true
        case .blink, .ears, .wink, .tailWag, .cheer: return false
        }
    }

    /// How long a missing one-shot clip should hold its fallback frame.
    public var oneShotDuration: TimeInterval {
        switch self {
        case .blink: return 0.16
        case .ears: return 0.42
        case .wink: return 0.75
        case .tailWag: return 0.84
        case .cheer: return 0.90
        case .idle, .typing, .frenzy, .sleep, .walk: return 0
        }
    }

    /// Clips tried in order when a character does not define this clip.
    public var fallbackChain: [ClipKind] {
        switch self {
        case .idle: return []
        case .blink: return [.idle]
        case .ears: return [.blink, .idle]
        case .wink: return [.blink, .idle]
        case .tailWag: return [.idle]
        case .cheer: return [.idle]
        case .typing: return [.tailWag, .idle]
        case .frenzy: return [.typing, .tailWag, .idle]
        case .sleep: return [.idle]
        case .walk: return [.idle]
        }
    }
}
