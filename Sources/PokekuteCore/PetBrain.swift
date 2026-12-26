import Foundation

/// The companion's complete behaviour: idle flourishes, typing/frenzy, reactions, and sleep.
///
/// Time and activity arrive through `advance(to:activity:)`; menu actions are queued with
/// `queue(_:)` and applied on the next advance. No clocks, timers, or OS APIs are touched here.
public struct PetBrain: Sendable {
    private enum SleepState: Equatable, Sendable {
        case awake
        case natural
        case forced

        var isSleeping: Bool { self != .awake }
    }

    private struct OneShot: Equatable, Sendable {
        let kind: ClipKind
        let startedAt: TimeInterval
    }

    public let character: Character
    public private(set) var config: BehaviorConfig

    private var rng: SeededRNG
    private var hasStarted = false
    private var lastTick: TimeInterval = 0
    private var lastActivityAt: TimeInterval = 0
    private var keyTimes: [TimeInterval] = []
    private var typingUntil: TimeInterval = -.infinity
    private var sleepState: SleepState = .awake
    private var isFrenzied = false
    private var oneShot: OneShot?
    private var loopClip: ClipKind = .idle
    private var loopStartedAt: TimeInterval = 0
    private var nextFlourishAt: TimeInterval = 0
    private var queuedCommands: [PetCommand] = []

    public init(character: Character, config: BehaviorConfig = BehaviorConfig(), seed: UInt64 = 0x506F_6B65_4375_7465) {
        self.character = character
        self.config = config
        self.rng = SeededRNG(seed: seed)
    }

    public var isSleeping: Bool { sleepState.isSleeping }

    /// Queue a menu action. It takes effect on the next `advance`.
    public mutating func queue(_ command: PetCommand) {
        queuedCommands.append(command)
    }

    /// Update behaviour settings without resetting the current mood.
    public mutating func updateConfig(_ newConfig: BehaviorConfig) {
        config = newConfig
        if !newConfig.idleFlourishes {
            nextFlourishAt = .infinity
        } else if nextFlourishAt == .infinity, hasStarted {
            nextFlourishAt = lastTick + nextFlourishDelay()
        }
    }

    /// Advance the companion to `now` and return the frame to display.
    public mutating func advance(to now: TimeInterval, activity: PetActivity = .none) -> PetRenderState {
        if !hasStarted {
            hasStarted = true
            lastActivityAt = now
            loopStartedAt = now
            nextFlourishAt = config.idleFlourishes ? now + nextFlourishDelay() : .infinity
        }
        lastTick = now

        processCommands(at: now)
        pruneKeyTimes(at: now)

        // A manual nap stays asleep through ordinary activity (including the click that opens the
        // menu bar); only an explicit Wake Up/Cheer/Wink command or a break-reminder cheer can end it.
        if sleepState != .forced {
            if activity.keyPresses > 0 || activity.mouseClicks > 0 || activity.inputObserved {
                lastActivityAt = now
                if sleepState.isSleeping {
                    wake(at: now)
                }
            }

            if activity.keyPresses > 0 {
                for _ in 0..<activity.keyPresses {
                    keyTimes.append(now)
                }
                typingUntil = now + BehaviorConfig.typingLinger
            }
            if activity.mouseClicks > 0 {
                pruneKeyTimes(at: now)
                // A click is an immediate, cheerful hello (and wakes a naturally sleeping Pikachu).
                startOneShot(.cheer, at: now)
            }
        }

        updateFrenzy(at: now)
        updateNaturalSleep(at: now)

        let baseClip = baseLoopClip(at: now)
        if baseClip != loopClip {
            loopClip = baseClip
            loopStartedAt = now
        }

        // A finished one-shot falls through to the underlying state in this same tick.
        if let active = oneShot {
            let elapsed = max(0, now - active.startedAt)
            let resolved = character.resolvedClip(for: active.kind)
            let frame = resolved.frameIndex(at: elapsed)
            if frame.finished {
                oneShot = nil
            } else {
                refreshFlourishSchedule(at: now)
                return renderState(clip: active.kind, frameIndex: frame.frameIndex, baseClip: baseClip, oneShotActive: true)
            }
        }

        if baseClip == .idle, config.idleFlourishes, now >= nextFlourishAt {
            let kind = chooseFlourish()
            let resolved = character.resolvedClip(for: kind)
            let frame = resolved.frameIndex(at: 0)
            if !frame.finished {
                oneShot = OneShot(kind: kind, startedAt: now)
                refreshFlourishSchedule(at: now)
                return renderState(clip: kind, frameIndex: frame.frameIndex, baseClip: baseClip, oneShotActive: true)
            }
        }

        refreshFlourishSchedule(at: now)
        let elapsed = max(0, now - loopStartedAt)
        let frame = character.resolvedClip(for: baseClip).frameIndex(at: elapsed)
        return renderState(clip: baseClip, frameIndex: frame.frameIndex, baseClip: baseClip, oneShotActive: false)
    }

    // MARK: - Commands

    private mutating func processCommands(at now: TimeInterval) {
        guard !queuedCommands.isEmpty else { return }
        let commands = queuedCommands
        queuedCommands.removeAll(keepingCapacity: true)
        for command in commands {
            switch command {
            case .cheer, .wink:
                if sleepState.isSleeping {
                    wake(at: now)
                }
                lastActivityAt = now
                let kind: ClipKind = command == .cheer ? .cheer : .wink
                startOneShot(kind, at: now)
            case .toggleNap:
                if sleepState.isSleeping {
                    wake(at: now)
                } else {
                    enterSleep(.forced, at: now)
                }
            }
        }
    }

    // MARK: - State helpers

    private func baseLoopClip(at now: TimeInterval) -> ClipKind {
        if sleepState.isSleeping { return .sleep }
        if isFrenzied { return .frenzy }
        if now < typingUntil { return .typing }
        return .idle
    }

    private func renderState(clip: ClipKind, frameIndex: Int, baseClip: ClipKind, oneShotActive: Bool) -> PetRenderState {
        PetRenderState(
            clip: clip,
            frameIndex: frameIndex,
            isSleeping: sleepState.isSleeping,
            isFrenzied: isFrenzied,
            isTyping: !sleepState.isSleeping && (isFrenzied || baseClip == .typing),
            isOneShot: oneShotActive
        )
    }

    private mutating func pruneKeyTimes(at now: TimeInterval) {
        let cutoff = now - BehaviorConfig.rollingWindow
        keyTimes.removeAll { $0 < cutoff }
    }

    private mutating func updateFrenzy(at now: TimeInterval) {
        guard !sleepState.isSleeping else {
            isFrenzied = false
            return
        }
        let recentCount = keyTimes.count
        if !isFrenzied, recentCount >= config.frenzyThreshold {
            isFrenzied = true
        } else if isFrenzied, recentCount < config.calmThreshold {
            isFrenzied = false
        }
    }

    private mutating func updateNaturalSleep(at now: TimeInterval) {
        guard sleepState == .awake, config.napAfter > 0 else { return }
        if now - lastActivityAt >= config.napAfter {
            enterSleep(.natural, at: now)
        }
    }

    private mutating func enterSleep(_ state: SleepState, at now: TimeInterval) {
        sleepState = state
        oneShot = nil
        isFrenzied = false
        typingUntil = -.infinity
        nextFlourishAt = .infinity
    }

    private mutating func wake(at now: TimeInterval) {
        sleepState = .awake
        lastActivityAt = now
        isFrenzied = false
        typingUntil = -.infinity
        oneShot = nil
        nextFlourishAt = config.idleFlourishes ? now + nextFlourishDelay() : .infinity
    }

    private mutating func startOneShot(_ kind: ClipKind, at now: TimeInterval) {
        oneShot = OneShot(kind: kind, startedAt: now)
    }

    // MARK: - Idle flourishes

    private mutating func nextFlourishDelay() -> TimeInterval {
        let range = BehaviorConfig.flourishIntervalRange
        return range.lowerBound + rng.nextUnit() * (range.upperBound - range.lowerBound)
    }

    /// While a higher-priority state owns the stage, push the next idle flourish into the future.
    private mutating func refreshFlourishSchedule(at now: TimeInterval) {
        guard config.idleFlourishes else {
            nextFlourishAt = .infinity
            return
        }
        let idleIsAvailable = !sleepState.isSleeping && !isFrenzied && now >= typingUntil && oneShot == nil
        if !idleIsAvailable || nextFlourishAt == .infinity {
            nextFlourishAt = now + nextFlourishDelay()
        }
    }

    private mutating func chooseFlourish() -> ClipKind {
        let roll = rng.nextUnit()
        if roll < 0.38 { return .blink }
        if roll < 0.62 { return .ears }
        if roll < 0.82 { return .tailWag }
        return .wink
    }
}
