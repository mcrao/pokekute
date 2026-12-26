import Foundation

public struct BehaviorConfig: Equatable, Sendable {
    public var sensitivity: ReactionSensitivity
    /// Seconds without activity before a natural nap. Zero disables natural naps.
    public var napAfter: TimeInterval
    public var idleFlourishes: Bool

    public static let rollingWindow: TimeInterval = 1.0
    public static let typingLinger: TimeInterval = 0.75
    public static let flourishIntervalRange: ClosedRange<TimeInterval> = 4.0...8.0

    public init(
        sensitivity: ReactionSensitivity = .balanced,
        napAfter: TimeInterval = 180,
        idleFlourishes: Bool = true
    ) {
        self.sensitivity = sensitivity
        self.napAfter = max(0, napAfter)
        self.idleFlourishes = idleFlourishes
    }

    public var frenzyThreshold: Int { sensitivity.frenzyThreshold }
    public var calmThreshold: Int { sensitivity.calmThreshold }
}
