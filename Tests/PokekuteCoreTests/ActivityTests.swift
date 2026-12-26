import Testing
import Foundation
@testable import PokekuteCore

@Suite struct ActivityTests {
    @Test
    func testFirstSampleOnlyEstablishesBaseline() {
        var detector = ActivityDetector()
        XCTAssertEqual(detector.ingest(ActivitySample(keyboardAge: 0.0, mouseClickAge: 0.0), at: 100), .zero)
    }

    @Test
    func testAgesThatGrowWithElapsedTimeMeanNoActivity() {
        var detector = ActivityDetector()
        XCTAssertEqual(detector.ingest(ActivitySample(keyboardAge: 4.0, mouseClickAge: 9.0), at: 10.0), .zero)
        XCTAssertEqual(detector.ingest(ActivitySample(keyboardAge: 4.5, mouseClickAge: 9.5), at: 10.5), .zero)
        XCTAssertEqual(detector.ingest(ActivitySample(keyboardAge: 4.5 + 1.0 / 30.0, mouseClickAge: 9.5 + 1.0 / 30.0), at: 10.5 + 1.0 / 30.0), .zero)
    }

    @Test
    func testAgeGrowingLessThanElapsedMeansEvent() {
        var detector = ActivityDetector()
        XCTAssertEqual(detector.ingest(ActivitySample(keyboardAge: 3.0, mouseClickAge: 8.0), at: 20.0), .zero)
        let delta = detector.ingest(ActivitySample(keyboardAge: 0.02, mouseClickAge: 8.033), at: 20.033)
        XCTAssertEqual(delta, ActivityDelta(keyPresses: 1, mouseClicks: 0))
    }

    @Test
    func testClickIsDetectedIndependentlyOfKeyboard() {
        var detector = ActivityDetector()
        _ = detector.ingest(ActivitySample(keyboardAge: 3.0, mouseClickAge: 8.0), at: 20.0)
        let clickOnly = detector.ingest(ActivitySample(keyboardAge: 3.033, mouseClickAge: 0.01), at: 20.033)
        XCTAssertEqual(clickOnly, ActivityDelta(keyPresses: 0, mouseClicks: 1))

        let both = detector.ingest(ActivitySample(keyboardAge: 0.0, mouseClickAge: 0.0), at: 20.066)
        XCTAssertEqual(both, ActivityDelta(keyPresses: 1, mouseClicks: 1))
    }

    @Test
    func testSmallClockJitterWithinToleranceIsNotActivity() {
        var detector = ActivityDetector()
        _ = detector.ingest(ActivitySample(keyboardAge: 1.0, mouseClickAge: 1.0), at: 5.0)
        // The age grew 1 ms less than elapsed: inside the 2 ms tolerance.
        let delta = detector.ingest(ActivitySample(keyboardAge: 1.099, mouseClickAge: 1.099), at: 5.1)
        XCTAssertEqual(delta, .zero)
    }

    @Test
    func testSustainedTypingProducesOnePressPerPoll() {
        var detector = ActivityDetector()
        var total = 0
        _ = detector.ingest(ActivitySample(keyboardAge: 0.0, mouseClickAge: nil), at: 0)
        for tick in 1...30 {
            let now = Double(tick) / 30.0
            // A fresh keystroke just before each poll resets the keyboard idle time to ~0.
            let delta = detector.ingest(ActivitySample(keyboardAge: 0.005, mouseClickAge: nil), at: now)
            total += delta.keyPresses
        }
        XCTAssertEqual(total, 30)
    }

    @Test
    func testUnavailableSamplesAreIgnoredWithoutFalsePositives() {
        var detector = ActivityDetector()
        _ = detector.ingest(ActivitySample(keyboardAge: 1.0, mouseClickAge: 1.0), at: 5.0)
        XCTAssertEqual(detector.ingest(.unavailable, at: 5.1), .zero)
        XCTAssertEqual(detector.ingest(ActivitySample(keyboardAge: nil, mouseClickAge: 1.133), at: 5.133), .zero)
        // Recovering from unavailability establishes a new baseline.
        XCTAssertEqual(detector.ingest(ActivitySample(keyboardAge: 0.0, mouseClickAge: 1.166), at: 5.166), .zero)
        XCTAssertEqual(detector.ingest(ActivitySample(keyboardAge: 0.0, mouseClickAge: 0.0), at: 5.2), ActivityDelta(keyPresses: 1, mouseClicks: 1))
    }

    @Test
    func testNegativeAndNonFiniteAgesAreDiscarded() {
        var detector = ActivityDetector()
        _ = detector.ingest(ActivitySample(keyboardAge: 1.0, mouseClickAge: 1.0), at: 5.0)
        XCTAssertEqual(detector.ingest(ActivitySample(keyboardAge: -1.0, mouseClickAge: .nan), at: 5.1), .zero)
        XCTAssertEqual(detector.ingest(ActivitySample(keyboardAge: .infinity, mouseClickAge: 1.2), at: 5.2), .zero)
        // Keyboard re-established its baseline on the invalid sample, so only the click is new.
        XCTAssertEqual(detector.ingest(ActivitySample(keyboardAge: 0.0, mouseClickAge: 0.0), at: 5.3), ActivityDelta(keyPresses: 0, mouseClicks: 1))
    }

    @Test
    func testClockGoingBackwardsYieldsNoActivity() {
        var detector = ActivityDetector()
        _ = detector.ingest(ActivitySample(keyboardAge: 1.0, mouseClickAge: 1.0), at: 10.0)
        XCTAssertEqual(detector.ingest(ActivitySample(keyboardAge: 0.0, mouseClickAge: 0.0), at: 9.9), .zero)
    }

    @Test
    func testResetDiscardsBaseline() {
        var detector = ActivityDetector()
        _ = detector.ingest(ActivitySample(keyboardAge: 1.0, mouseClickAge: 1.0), at: 5.0)
        detector.reset()
        XCTAssertEqual(detector.ingest(ActivitySample(keyboardAge: 0.0, mouseClickAge: 0.0), at: 5.1), .zero)
    }

    @Test
    func testLatchRecordsMostRecentActivityTimes() {
        var latch = ActivityLatch()
        latch.record(ActivityDelta(keyPresses: 2, mouseClicks: 0), at: 10)
        XCTAssertEqual(latch.lastKeyboardAt, 10)
        XCTAssertNil(latch.lastClickAt)
        latch.record(ActivityDelta(keyPresses: 0, mouseClicks: 1), at: 12)
        XCTAssertEqual(latch.lastKeyboardAt, 10)
        XCTAssertEqual(latch.lastClickAt, 12)
        latch.record(.zero, at: 14)
        XCTAssertEqual(latch.lastKeyboardAt, 10)
        XCTAssertEqual(latch.lastClickAt, 12)
    }

    @Test
    func testNegativeActivityCountsAreClampedInPetActivity() {
        let activity = PetActivity(keyPresses: -4, mouseClicks: -1)
        XCTAssertEqual(activity, .none)
        XCTAssertEqual(PetActivity.none.keyPresses, 0)
    }
}
