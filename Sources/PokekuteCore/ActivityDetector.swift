import Foundation

/// Turns event-age samples into activity counts.
///
/// With no new event, an age grows by exactly the time elapsed between samples. An age that grows
/// by less than that means a new event happened. The comparison tolerance (2 ms) absorbs clock
/// jitter without missing real presses under normal 30 Hz polling.
public struct ActivityDetector: Sendable {
    private static let tolerance: TimeInterval = 0.002

    private var previousSample: ActivitySample?
    private var previousTime: TimeInterval?

    public init() {}

    public mutating func ingest(_ sample: ActivitySample, at now: TimeInterval) -> ActivityDelta {
        let current = ActivitySample(
            keyboardAge: Self.sanitize(sample.keyboardAge),
            mouseClickAge: Self.sanitize(sample.mouseClickAge)
        )
        defer {
            previousSample = current
            previousTime = now
        }
        guard let previous = previousSample, let previousTime, now >= previousTime else {
            return .zero
        }
        let elapsed = now - previousTime
        let keys = Self.didEventHappen(previous: previous.keyboardAge, current: current.keyboardAge, elapsed: elapsed) ? 1 : 0
        let clicks = Self.didEventHappen(previous: previous.mouseClickAge, current: current.mouseClickAge, elapsed: elapsed) ? 1 : 0
        return ActivityDelta(keyPresses: keys, mouseClicks: clicks)
    }

    public mutating func reset() {
        previousSample = nil
        previousTime = nil
    }

    private static func didEventHappen(previous: TimeInterval?, current: TimeInterval?, elapsed: TimeInterval) -> Bool {
        guard let previous, let current else { return false }
        let predicted = previous + elapsed
        return current + tolerance < predicted
    }

    private static func sanitize(_ age: TimeInterval?) -> TimeInterval? {
        guard let age, age.isFinite, age >= 0 else { return nil }
        return age
    }
}
