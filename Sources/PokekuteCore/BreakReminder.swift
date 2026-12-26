import Foundation

/// How long a focus stretch lasts before Pikachu reminds the user to take a break.
public enum BreakReminderInterval: Int, Codable, CaseIterable, Sendable {
    case fifteenMinutes = 15
    case thirtyMinutes = 30
    case fortyFiveMinutes = 45
    case sixtyMinutes = 60

    public var minutes: Int { rawValue }
    public var seconds: TimeInterval { TimeInterval(rawValue * 60) }
    public var title: String { "\(rawValue) minutes" }

    /// Snaps a stored number of minutes to the nearest supported duration, climbing on ties.
    public static func clamped(minutes: Int) -> BreakReminderInterval {
        let values = allCases.map(\.rawValue)
        let bounded = min(max(minutes, values.min() ?? 0), values.max() ?? 0)
        return allCases.reduce(BreakReminderInterval.thirtyMinutes) { best, option in
            abs(option.rawValue - bounded) <= abs(best.rawValue - bounded) ? option : best
        }
    }
}

public enum BreakReminderPhase: Equatable, Sendable {
    case idle
    case running
    case finished
}

/// What the app and settings UI show for the break reminder.
public struct BreakReminderStatus: Equatable, Sendable {
    public let phase: BreakReminderPhase
    public let interval: BreakReminderInterval
    /// Whole seconds left, rounded up so a fresh 15-minute timer reads 15:00 until the first tick.
    public let remainingSeconds: Int

    public init(phase: BreakReminderPhase, interval: BreakReminderInterval, remainingSeconds: Int) {
        self.phase = phase
        self.interval = interval
        self.remainingSeconds = remainingSeconds
    }

    public var isRunning: Bool { phase == .running }
    public var isFinished: Bool { phase == .finished }
    public var isActive: Bool { phase != .idle }

    /// `m:ss` countdown text for the settings window and menu.
    public var remainingText: String {
        String(format: "%d:%02d", remainingSeconds / 60, remainingSeconds % 60)
    }

    public static let idle = BreakReminderStatus(phase: .idle, interval: .thirtyMinutes, remainingSeconds: 0)
}

/// A deterministic countdown owner. Time arrives through `at now` parameters; no clocks live here.
public struct BreakTimer: Equatable, Sendable {
    public private(set) var phase: BreakReminderPhase = .idle
    public private(set) var interval: BreakReminderInterval = .thirtyMinutes
    public private(set) var endsAt: TimeInterval?

    public init() {}

    public mutating func start(interval: BreakReminderInterval, at now: TimeInterval) {
        phase = .running
        self.interval = interval
        endsAt = now + interval.seconds
    }

    public mutating func stop() {
        phase = .idle
        endsAt = nil
    }

    /// Advances the countdown. Returns `true` exactly once, on the step that reaches the deadline.
    @discardableResult
    public mutating func advance(to now: TimeInterval) -> Bool {
        guard phase == .running, let endsAt, now >= endsAt else { return false }
        phase = .finished
        self.endsAt = nil
        return true
    }

    public func remaining(at now: TimeInterval) -> TimeInterval {
        guard phase == .running, let endsAt else { return 0 }
        return max(0, endsAt - now)
    }

    public func status(at now: TimeInterval) -> BreakReminderStatus {
        guard phase != .idle else { return .idle }
        // Clamp to the interval so floating-point noise at large uptimes cannot display m:ss above it.
        let remainingSeconds = phase == .running ? Int(min(interval.seconds, ceil(remaining(at: now)))) : 0
        return BreakReminderStatus(phase: phase, interval: interval, remainingSeconds: remainingSeconds)
    }
}
