import CoreGraphics
import Foundation

/// Decides when the pet should wander to its next perch. Never fires while asleep or already travelling.
public struct RoamScheduler: Equatable, Sendable {
    public private(set) var nextRoamAt: TimeInterval?
    private var lastInterval: TimeInterval

    public init(interval: TimeInterval = 0) {
        self.lastInterval = max(0, interval)
    }

    /// Restart the countdown from `now`. A non-positive interval disables roaming.
    public mutating func reset(at now: TimeInterval, interval: TimeInterval) {
        lastInterval = max(0, interval)
        nextRoamAt = lastInterval > 0 ? now + lastInterval : nil
    }

    public mutating func disable() {
        nextRoamAt = nil
    }

    /// Call once per tick. Returning `true` schedules the following roam one interval later.
    public mutating func shouldRoam(
        at now: TimeInterval,
        isEnabled: Bool,
        interval: TimeInterval,
        isSleeping: Bool,
        isTravelling: Bool
    ) -> Bool {
        let effectiveInterval = max(0, interval)
        guard isEnabled, effectiveInterval > 0 else {
            nextRoamAt = nil
            lastInterval = effectiveInterval
            return false
        }
        if nextRoamAt == nil || effectiveInterval != lastInterval {
            lastInterval = effectiveInterval
            nextRoamAt = now + effectiveInterval
            return false
        }
        guard let due = nextRoamAt, now >= due else { return false }
        if isSleeping || isTravelling {
            // Defer without bunching up missed roams.
            nextRoamAt = now + effectiveInterval
            return false
        }
        nextRoamAt = now + effectiveInterval
        return true
    }
}
