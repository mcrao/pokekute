import Foundation

/// Records whether someone is typing or clicking so the UI can decide when to wake a sleeping pet
/// even if `ActivityDetector` was reset (for example when re-enabling reactions).
public struct ActivityLatch: Equatable, Sendable {
    public private(set) var lastKeyboardAt: TimeInterval?
    public private(set) var lastClickAt: TimeInterval?

    public init() {}

    public mutating func record(_ delta: ActivityDelta, at now: TimeInterval) {
        if delta.keyPresses > 0 { lastKeyboardAt = now }
        if delta.mouseClicks > 0 { lastClickAt = now }
    }
}
