import Foundation

/// Counts new keyboard/mouse-button activity between two samples. Never more than one press per
/// poll interval per source, because polling cannot distinguish multiple events inside one tick.
public struct ActivityDelta: Equatable, Sendable {
    public var keyPresses: Int
    public var mouseClicks: Int

    public init(keyPresses: Int = 0, mouseClicks: Int = 0) {
        self.keyPresses = keyPresses
        self.mouseClicks = mouseClicks
    }

    public static let zero = ActivityDelta()

    public var isEmpty: Bool { keyPresses == 0 && mouseClicks == 0 }
}
