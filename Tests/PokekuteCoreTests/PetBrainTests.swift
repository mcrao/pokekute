import Testing
import Foundation
@testable import PokekuteCore

@Suite struct PetBrainTests {
    private func makeBrain(
        sensitivity: ReactionSensitivity = .balanced,
        napAfter: TimeInterval = 180,
        idleFlourishes: Bool = false,
        seed: UInt64 = 42
    ) -> PetBrain {
        PetBrain(
            character: PikachuArt.character,
            config: BehaviorConfig(sensitivity: sensitivity, napAfter: napAfter, idleFlourishes: idleFlourishes),
            seed: seed
        )
    }

    private let key = PetActivity(keyPresses: 1)
    private let click = PetActivity(mouseClicks: 1)

    // MARK: - RNG

    @Test
    func testSeededRNGFollowsKnownSplitMix64Vector() {
        var rng = SeededRNG(seed: 0)
        XCTAssertEqual(rng.next(), 0xE220_A839_7B1D_CDAF)
    }

    @Test
    func testSeededRNGIsDeterministic() {
        var first = SeededRNG(seed: 1234)
        var second = SeededRNG(seed: 1234)
        var different = SeededRNG(seed: 1235)
        for _ in 0..<8 {
            XCTAssertEqual(first.next(), second.next())
        }
        var baseline = SeededRNG(seed: 1234)
        XCTAssertNotEqual(different.next(), baseline.next())
    }

    @Test
    func testSeededRNGUnitValuesStayInRangeAndVary() {
        var rng = SeededRNG(seed: 1235)
        let units = (0..<8).map { _ in rng.nextUnit() }
        XCTAssertTrue(units.allSatisfy { $0 >= 0 && $0 < 1 })
        XCTAssertGreaterThan(Set(units).count, 1)
    }

    // MARK: - Basic states

    @Test
    func testStartsIdleOnTheFirstIdleFrame() {
        var brain = makeBrain()
        let state = brain.advance(to: 0)
        let idle = PikachuArt.character.resolvedClip(for: .idle)
        XCTAssertEqual(state.clip, .idle)
        XCTAssertEqual(state.frameIndex, idle.frameIndices[0])
        XCTAssertFalse(state.isSleeping)
        XCTAssertFalse(state.isTyping)
        XCTAssertFalse(state.isFrenzied)
        XCTAssertFalse(state.isOneShot)
        XCTAssertFalse(brain.isSleeping)
    }

    @Test
    func testKeyboardPressStartsTypingAndLingersBeforeReturningToIdle() {
        var brain = makeBrain()
        _ = brain.advance(to: 1.0)
        let typed = brain.advance(to: 1.1, activity: key)
        XCTAssertEqual(typed.clip, .typing)
        XCTAssertTrue(typed.isTyping)
        XCTAssertFalse(typed.isOneShot)
        XCTAssertFalse(typed.isFrenzied)

        XCTAssertEqual(brain.advance(to: 1.5).clip, .typing)
        XCTAssertEqual(brain.advance(to: 1.84).clip, .typing)
        let settled = brain.advance(to: 1.85)
        XCTAssertEqual(settled.clip, .idle)
        XCTAssertFalse(settled.isTyping)
    }

    @Test
    func testTypingClipAdvancesFramesOverTime() {
        var brain = makeBrain()
        _ = brain.advance(to: 0)
        _ = brain.advance(to: 0.01, activity: key)
        let typing = PikachuArt.character.resolvedClip(for: .typing)
        var seenFrames: Set<Int> = []
        for step in 0..<18 {
            // Keep the typing state alive long enough to observe several animation frames.
            let now = 0.01 + Double(step) * 0.04
            let state = brain.advance(to: now, activity: step % 9 == 0 ? key : .none)
            seenFrames.insert(state.frameIndex)
        }
        XCTAssertGreaterThan(seenFrames.count, 1, "Typing animation should cycle through multiple frames")
        XCTAssertTrue(seenFrames.isSubset(of: Set(typing.frameIndices)))
    }

    @Test
    func testMouseClickTriggersCheerOneShotThenFallsBackToIdle() {
        var brain = makeBrain()
        _ = brain.advance(to: 0)
        let cheer = brain.advance(to: 0.1, activity: click)
        let resolved = PikachuArt.character.resolvedClip(for: .cheer)
        XCTAssertEqual(cheer.clip, .cheer)
        XCTAssertTrue(cheer.isOneShot)
        XCTAssertFalse(cheer.isTyping)
        XCTAssertEqual(cheer.frameIndex, resolved.frameIndices[0])

        let midway = brain.advance(to: 0.1 + 0.4)
        XCTAssertEqual(midway.clip, .cheer)
        XCTAssertEqual(midway.frameIndex, resolved.frameIndex(at: 0.4).frameIndex)
        XCTAssertTrue(midway.isOneShot)

        let done = brain.advance(to: 0.1 + resolved.totalDuration + 0.001)
        XCTAssertEqual(done.clip, .idle)
        XCTAssertFalse(done.isOneShot)
    }

    @Test
    func testCheerRunsOverTypingButTypingStateResumesAfterwards() {
        var brain = makeBrain()
        _ = brain.advance(to: 0)
        _ = brain.advance(to: 1.0, activity: key)
        let both = brain.advance(to: 1.01, activity: click)
        XCTAssertEqual(both.clip, .cheer)
        XCTAssertTrue(both.isOneShot)
        XCTAssertTrue(both.isTyping)

        // Cheer lasts 0.8 s while typing lingers 0.75 s, so the typist has stopped by the time it ends.
        let afterCheer = brain.advance(to: 1.01 + 0.8 + 0.001)
        XCTAssertEqual(afterCheer.clip, .idle)
        XCTAssertFalse(afterCheer.isTyping)
    }

    // MARK: - Frenzy

    @Test
    func testFrenzyRequiresSustainedBurst() {
        var brain = makeBrain(sensitivity: .balanced)
        _ = brain.advance(to: 0)
        var state = brain.advance(to: 0.1)
        for press in 1...7 {
            state = brain.advance(to: 0.1 + Double(press) * 0.05, activity: key)
            XCTAssertEqual(state.clip, .typing, "press \(press) is below the balanced threshold")
            XCTAssertFalse(state.isFrenzied)
        }
        state = brain.advance(to: 0.1 + 8 * 0.05, activity: key)
        XCTAssertEqual(state.clip, .frenzy)
        XCTAssertTrue(state.isFrenzied)
        XCTAssertTrue(state.isTyping)
    }

    @Test
    func testFrenzyCalmsDownOnlyAfterCountDropsBelowHysteresisThreshold() {
        var brain = makeBrain(sensitivity: .balanced)
        _ = brain.advance(to: 0)
        // Eight presses in one second trigger frenzy.
        var state = brain.advance(to: 1.0, activity: PetActivity(keyPresses: 8))
        XCTAssertEqual(state.clip, .frenzy)
        XCTAssertTrue(state.isFrenzied)

        // Four more presses at 1.5 s keep the pet in frenzy; typing lingers until 2.25 s.
        state = brain.advance(to: 1.5, activity: PetActivity(keyPresses: 4))
        XCTAssertTrue(state.isFrenzied)

        // At 2.05 s the first eight presses have expired, leaving exactly four: still frenzied.
        state = brain.advance(to: 2.05)
        XCTAssertTrue(state.isFrenzied)
        XCTAssertEqual(state.clip, .frenzy)
        XCTAssertFalse(state.isOneShot)

        // At 2.3 s typing has expired, yet four presses remain in the window so frenzy holds.
        state = brain.advance(to: 2.3)
        XCTAssertTrue(state.isFrenzied)
        XCTAssertEqual(state.clip, .frenzy)

        // At 2.6 s all presses have expired: frenzy ends and the pet returns to idle.
        state = brain.advance(to: 2.6)
        XCTAssertFalse(state.isFrenzied)
        XCTAssertEqual(state.clip, .idle)
        XCTAssertFalse(state.isTyping)
    }

    @Test
    func testFrenzyThresholdsScaleWithSensitivity() {
        for (sensitivity, threshold) in [(ReactionSensitivity.relaxed, 12), (.balanced, 8), (.energetic, 5)] {
            var brain = makeBrain(sensitivity: sensitivity)
            _ = brain.advance(to: 0)
            let below = brain.advance(to: 1.0, activity: PetActivity(keyPresses: threshold - 1))
            XCTAssertFalse(below.isFrenzied, "\(sensitivity) should not frenzy below \(threshold)")
            XCTAssertEqual(below.clip, .typing)
            let atThreshold = brain.advance(to: 1.05, activity: key)
            XCTAssertTrue(atThreshold.isFrenzied, "\(sensitivity) should frenzy at \(threshold)")
            XCTAssertEqual(atThreshold.clip, .frenzy)
        }
        XCTAssertEqual(ReactionSensitivity.relaxed.calmThreshold, 6)
        XCTAssertEqual(ReactionSensitivity.balanced.calmThreshold, 4)
        XCTAssertEqual(ReactionSensitivity.energetic.calmThreshold, 3)
    }

    @Test
    func testPressesOlderThanOneSecondDoNotCountTowardFrenzy() {
        var brain = makeBrain(sensitivity: .energetic)
        _ = brain.advance(to: 0)
        // Five presses at 1.0 s trigger frenzy...
        XCTAssertTrue(brain.advance(to: 1.0, activity: PetActivity(keyPresses: 5)).isFrenzied)
        // ...but by 2.2 s all five are outside the one-second window.
        let state = brain.advance(to: 2.2)
        XCTAssertFalse(state.isFrenzied)
        XCTAssertEqual(state.clip, .idle)
    }

    // MARK: - Sleep

    @Test
    func testPetFallsAsleepAfterInactivityTimeout() {
        var brain = makeBrain(napAfter: 180)
        _ = brain.advance(to: 0)
        XCTAssertEqual(brain.advance(to: 179.99).clip, .idle)
        let asleep = brain.advance(to: 180.0)
        XCTAssertTrue(asleep.isSleeping)
        XCTAssertEqual(asleep.clip, .sleep)
        XCTAssertFalse(asleep.isTyping)
        XCTAssertFalse(asleep.isFrenzied)
        XCTAssertTrue(brain.isSleeping)
        XCTAssertEqual(brain.advance(to: 400).clip, .sleep)
    }

    @Test
    func testActivityResetsInactivityTimer() {
        var brain = makeBrain(napAfter: 180)
        _ = brain.advance(to: 0)
        _ = brain.advance(to: 100, activity: click)
        XCTAssertEqual(brain.advance(to: 279.9).clip, .idle)
        XCTAssertEqual(brain.advance(to: 280.0).clip, .sleep)
    }

    @Test
    func testNaturalNapCanBeDisabled() {
        var brain = makeBrain(napAfter: 0)
        _ = brain.advance(to: 0)
        let state = brain.advance(to: 100_000)
        XCTAssertFalse(state.isSleeping)
        XCTAssertEqual(state.clip, .idle)
    }

    @Test
    func testActivityWakesSleepingPetAndKeyboardStartsTyping() {
        var brain = makeBrain(napAfter: 60)
        _ = brain.advance(to: 0)
        XCTAssertTrue(brain.advance(to: 60).isSleeping)

        let wokenByKey = brain.advance(to: 61, activity: key)
        XCTAssertFalse(wokenByKey.isSleeping)
        XCTAssertEqual(wokenByKey.clip, .typing)
        XCTAssertTrue(wokenByKey.isTyping)
        XCTAssertTrue(wokenByKey.isOneShot == false)
        // Typing lingers briefly, then the nap timer restarted from the wake-up runs out at 121 s.
        XCTAssertEqual(brain.advance(to: 61.5).clip, .typing)
        XCTAssertEqual(brain.advance(to: 61.8).clip, .idle)
        XCTAssertEqual(brain.advance(to: 120.9).clip, .idle)
        XCTAssertEqual(brain.advance(to: 121.0).clip, .sleep)
        XCTAssertEqual(brain.advance(to: 241.0).clip, .sleep)

        let wokenByClick = brain.advance(to: 242, activity: click)
        XCTAssertFalse(wokenByClick.isSleeping)
        XCTAssertEqual(wokenByClick.clip, .cheer)
        XCTAssertTrue(wokenByClick.isOneShot)
    }

    @Test
    func testSleepingPetDoesNotFrenzy() {
        var brain = makeBrain(napAfter: 10)
        _ = brain.advance(to: 0)
        XCTAssertTrue(brain.advance(to: 10).isSleeping)
        XCTAssertFalse(brain.advance(to: 10.5).isFrenzied)
        XCTAssertEqual(brain.advance(to: 11).clip, .sleep)
    }

    // MARK: - Commands

    @Test
    func testMenuCommandsCheerWinkAndToggleNap() {
        var brain = makeBrain(sensitivity: .balanced, napAfter: 0)
        _ = brain.advance(to: 0)

        brain.queue(.cheer)
        let cheer = brain.advance(to: 1)
        XCTAssertEqual(cheer.clip, .cheer)
        XCTAssertTrue(cheer.isOneShot)

        brain.queue(.wink)
        let wink = brain.advance(to: 2)
        XCTAssertEqual(wink.clip, .wink)
        XCTAssertTrue(wink.isOneShot)
        XCTAssertFalse(wink.isSleeping)

        brain.queue(.toggleNap)
        let napping = brain.advance(to: 3)
        XCTAssertTrue(napping.isSleeping)
        XCTAssertEqual(napping.clip, .sleep)
        XCTAssertTrue(brain.isSleeping)

        // Forced naps ignore the natural-nap timeout and stay asleep across time.
        XCTAssertEqual(brain.advance(to: 10_000).clip, .sleep)

        brain.queue(.toggleNap)
        let awake = brain.advance(to: 10_001)
        XCTAssertFalse(awake.isSleeping)
        XCTAssertEqual(awake.clip, .idle)
    }

    @Test
    func testForcedNapIgnoresActivityUntilToggleNapCommand() {
        var brain = makeBrain(napAfter: 0)
        _ = brain.advance(to: 0)
        brain.queue(.toggleNap)
        XCTAssertEqual(brain.advance(to: 1).clip, .sleep)

        let afterClick = brain.advance(to: 2, activity: click)
        XCTAssertTrue(afterClick.isSleeping, "A mouse click (such as opening the menu) must not end a manual nap")
        XCTAssertEqual(afterClick.clip, .sleep)
        XCTAssertFalse(afterClick.isOneShot)

        let afterKeys = brain.advance(to: 3, activity: PetActivity(keyPresses: 6))
        XCTAssertTrue(afterKeys.isSleeping)
        XCTAssertEqual(afterKeys.clip, .sleep)
        XCTAssertFalse(afterKeys.isTyping)

        let afterObserved = brain.advance(to: 4, activity: PetActivity(inputObserved: true))
        XCTAssertTrue(afterObserved.isSleeping)
        XCTAssertEqual(brain.advance(to: 10_000).clip, .sleep)

        brain.queue(.toggleNap)
        let awake = brain.advance(to: 10_001)
        XCTAssertFalse(awake.isSleeping)
        XCTAssertEqual(awake.clip, .idle)
    }

    @Test
    func testCheerCommandWakesSleepingPetEvenWhenNaturalNapDisabled() {
        var brain = makeBrain(napAfter: 0)
        _ = brain.advance(to: 0)
        brain.queue(.toggleNap)
        XCTAssertTrue(brain.advance(to: 1).isSleeping)

        brain.queue(.cheer)
        let state = brain.advance(to: 2)
        XCTAssertFalse(state.isSleeping)
        XCTAssertEqual(state.clip, .cheer)
    }

    @Test
    func testWinkCommandHoldsForClipDurationThenReturnsToIdle() {
        var brain = makeBrain(napAfter: 0)
        _ = brain.advance(to: 0)
        brain.queue(.wink)
        let wink = brain.advance(to: 1)
        let duration = PikachuArt.character.resolvedClip(for: .wink).totalDuration
        XCTAssertEqual(wink.clip, .wink)
        XCTAssertEqual(brain.advance(to: 1 + duration - 0.01).clip, .wink)
        XCTAssertEqual(brain.advance(to: 1 + duration + 0.001).clip, .idle)
    }

    @Test
    func testQueuedCommandsApplyInOrderOnNextAdvance() {
        var brain = makeBrain(napAfter: 0)
        _ = brain.advance(to: 0)
        brain.queue(.toggleNap)
        brain.queue(.toggleNap)
        let state = brain.advance(to: 1)
        XCTAssertFalse(state.isSleeping)
        XCTAssertEqual(state.clip, .idle)
    }

    // MARK: - Idle flourishes

    @Test
    func testIdleFlourishesUseOnlyIdleClipsAndRespectMinimumInterval() {
        var brain = makeBrain(idleFlourishes: true, seed: 7)
        var flourishStarts: [TimeInterval] = []
        var flourishClips: [ClipKind] = []
        var previousWasFlourish = false
        var previousClip: ClipKind = .idle
        let step = 1.0 / 30.0
        for tick in 0..<(30 * 90) {
            let now = Double(tick) * step
            let state = brain.advance(to: now)
            let isFlourish = state.isOneShot && state.clip != .cheer
            if isFlourish && (!previousWasFlourish || state.clip != previousClip) {
                flourishStarts.append(now)
                flourishClips.append(state.clip)
            }
            previousWasFlourish = isFlourish
            previousClip = state.clip
        }
        XCTAssertGreaterThanOrEqual(flourishStarts.count, 8, "90 s of idling should produce a good number of flourishes")
        XCTAssertLessThanOrEqual(flourishStarts.count, 20)
        XCTAssertGreaterThanOrEqual(flourishStarts[0], 4.0 - step)
        for clip in flourishClips {
            XCTAssertTrue([ClipKind.blink, .ears, .tailWag, .wink].contains(clip), "Unexpected flourish \(clip)")
        }
        XCTAssertGreaterThanOrEqual(Set(flourishClips).count, 2, "Flourishes should vary")
        for pair in zip(flourishStarts, flourishStarts.dropFirst()) {
            XCTAssertGreaterThanOrEqual(pair.1 - pair.0, 4.0 - 0.001, "Flourishes must be at least four seconds apart")
        }
    }

    @Test
    func testIdleFlourishesCanBeDisabled() {
        var brain = makeBrain(idleFlourishes: false, seed: 7)
        for tick in 0..<(30 * 60) {
            let state = brain.advance(to: Double(tick) / 30.0)
            XCTAssertFalse(state.isOneShot)
            XCTAssertEqual(state.clip, .idle)
        }
    }

    @Test
    func testFlourishesAreSuppressedWhileTypingOrFrenzied() {
        var brain = makeBrain(napAfter: 0, idleFlourishes: true, seed: 11)
        _ = brain.advance(to: 0)
        var sawFrenzy = false
        for tick in 1...200 {
            let now = Double(tick) * 0.1
            let state = brain.advance(to: now, activity: key)
            XCTAssertFalse(state.isOneShot, "No idle flourish should interrupt activity at \(now)")
            XCTAssertTrue(state.clip == .typing || state.clip == .frenzy)
            if state.clip == .frenzy { sawFrenzy = true }
        }
        XCTAssertTrue(sawFrenzy)
    }

    @Test
    func testBrainIsDeterministicForSeedAndInputs() {
        func run(seed: UInt64) -> [PetRenderState] {
            var brain = makeBrain(napAfter: 6, idleFlourishes: true, seed: seed)
            var states: [PetRenderState] = []
            for tick in 0..<1200 {
                let now = Double(tick) / 30.0
                let activity: PetActivity
                if (300..<310).contains(tick) {
                    // A ten-press burst triggers frenzy.
                    activity = key
                } else if tick % 11 == 0 && tick < 200 {
                    // Steady typing, slow enough to avoid frenzy.
                    activity = key
                } else if tick == 120 || tick == 520 || tick == 900 {
                    activity = click
                } else {
                    // Long quiet stretches let the pet nap and idle-flourish.
                    activity = .none
                }
                states.append(brain.advance(to: now, activity: activity))
            }
            return states
        }
        let first = run(seed: 99)
        let second = run(seed: 99)
        XCTAssertEqual(first, second)
        let third = run(seed: 100)
        XCTAssertNotEqual(first, third, "Seeded RNG should make different seeds behave differently")
        XCTAssertTrue(first.contains { $0.clip == .typing })
        XCTAssertTrue(first.contains { $0.clip == .frenzy })
        XCTAssertTrue(first.contains { $0.isSleeping })
        XCTAssertTrue(first.contains { $0.isOneShot })
    }

    // MARK: - Live configuration updates

    @Test
    func testEnablingIdleFlourishesSchedulesFromCurrentTime() {
        var brain = makeBrain(idleFlourishes: false, seed: 3)
        for tick in 0...300 {
            _ = brain.advance(to: Double(tick) * 0.1)
        }
        brain.updateConfig(BehaviorConfig(sensitivity: .balanced, napAfter: 180, idleFlourishes: true))
        var firstFlourish: TimeInterval?
        for tick in 301...500 {
            let now = Double(tick) * 0.1
            let state = brain.advance(to: now)
            if state.isOneShot { firstFlourish = now; break }
        }
        let flourish = firstFlourish ?? .infinity
        XCTAssertGreaterThanOrEqual(flourish, 30.0 + 4.0 - 0.05, "Flourish should wait a fresh 4–8 s interval after enabling")
        XCTAssertLessThanOrEqual(flourish, 30.0 + 8.0 + 0.1)
    }

    @Test
    func testDisablingIdleFlourishesStopsScheduledFlourishes() {
        var brain = makeBrain(idleFlourishes: true, seed: 5)
        _ = brain.advance(to: 0)
        brain.updateConfig(BehaviorConfig(sensitivity: .balanced, napAfter: 180, idleFlourishes: false))
        for tick in 1...600 {
            let state = brain.advance(to: Double(tick) * 0.1)
            XCTAssertFalse(state.isOneShot)
        }
    }

    @Test
    func testUpdatingSensitivityReevaluatesCurrentFrenzyState() {
        var brain = makeBrain(sensitivity: .relaxed, napAfter: 0)
        _ = brain.advance(to: 0)
        let typing = brain.advance(to: 1.0, activity: PetActivity(keyPresses: 8))
        XCTAssertFalse(typing.isFrenzied, "Eight presses are below the relaxed threshold of twelve")
        brain.updateConfig(BehaviorConfig(sensitivity: .energetic, napAfter: 0, idleFlourishes: false))
        let frenzied = brain.advance(to: 1.1)
        XCTAssertTrue(frenzied.isFrenzied, "Eight presses exceed the energetic threshold of five")
        XCTAssertEqual(frenzied.clip, .frenzy)
    }

    @Test
    func testUpdatingNapTimeoutCanTriggerNapOnNextTick() {
        var brain = makeBrain(napAfter: 300)
        _ = brain.advance(to: 0)
        XCTAssertEqual(brain.advance(to: 100).clip, .idle)
        brain.updateConfig(BehaviorConfig(sensitivity: .balanced, napAfter: 60, idleFlourishes: false))
        let state = brain.advance(to: 101)
        XCTAssertTrue(state.isSleeping)
        XCTAssertEqual(state.clip, .sleep)
    }

    // MARK: - Minimal characters

    @Test
    func testMinimalCharacterWithoutOptionalClipsStillRunsEveryState() throws {
        let character = try Fixtures.minimalCharacter()
        var brain = PetBrain(character: character, config: BehaviorConfig(napAfter: 0, idleFlourishes: true), seed: 1)
        _ = brain.advance(to: 0)
        XCTAssertEqual(brain.advance(to: 0.1, activity: PetActivity(keyPresses: 8)).clip, .frenzy)
        XCTAssertEqual(brain.advance(to: 0.11, activity: click).clip, .cheer)
        brain.queue(.toggleNap)
        XCTAssertEqual(brain.advance(to: 1.0).clip, .sleep)
        brain.queue(.toggleNap)
        brain.queue(.wink)
        XCTAssertEqual(brain.advance(to: 1.1).clip, .wink)
        let idleFallback = character.resolvedClip(for: .idle)
        for tick in 0..<300 {
            let state = brain.advance(to: 2.0 + Double(tick) / 30.0)
            XCTAssertTrue(idleFallback.frameIndices.contains(state.frameIndex) || state.isOneShot)
        }
    }
    @Test
    func testSuppressedInputStillKeepsTheNapTimerFreshAndWakesThePet() {
        var brain = makeBrain(napAfter: 10)
        _ = brain.advance(to: 0)
        // Typing while reactions are suppressed: no typing or frenzy clip, but the nap clock resets.
        let quietTyping = brain.advance(to: 9, activity: PetActivity(inputObserved: true))
        XCTAssertEqual(quietTyping.clip, .idle)
        XCTAssertFalse(quietTyping.isTyping)
        XCTAssertFalse(quietTyping.isSleeping)
        let later = brain.advance(to: 15)
        XCTAssertFalse(later.isSleeping, "Nap timeout should count from the latest input, not launch")
        let asleep = brain.advance(to: 26)
        XCTAssertTrue(asleep.isSleeping)
        let woke = brain.advance(to: 27, activity: PetActivity(inputObserved: true))
        XCTAssertFalse(woke.isSleeping)
        XCTAssertEqual(woke.clip, .idle)
    }

}
