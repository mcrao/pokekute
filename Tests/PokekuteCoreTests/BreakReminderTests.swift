import Foundation
import Testing
@testable import PokekuteCore

@Suite struct BreakReminderTests {
    @Test
    func testIntervalsExposeTheirMinutesSecondsAndTitles() {
        XCTAssertEqual(BreakReminderInterval.allCases.map(\.minutes), [15, 30, 45, 60])
        XCTAssertEqual(BreakReminderInterval.fifteenMinutes.seconds, 900)
        XCTAssertEqual(BreakReminderInterval.thirtyMinutes.seconds, 1800)
        XCTAssertEqual(BreakReminderInterval.fortyFiveMinutes.seconds, 2700)
        XCTAssertEqual(BreakReminderInterval.sixtyMinutes.seconds, 3600)
        XCTAssertTrue(BreakReminderInterval.allCases.allSatisfy { $0.title.hasSuffix(" minutes") })
        XCTAssertEqual(Set(BreakReminderInterval.allCases.map(\.rawValue)).count, 4)
    }

    @Test
    func testClampedSnapsStoredMinutesToTheNearestSupportedDuration() {
        let cases: [(Int, BreakReminderInterval)] = [
            (-10, .fifteenMinutes), (0, .fifteenMinutes), (14, .fifteenMinutes), (15, .fifteenMinutes),
            (22, .fifteenMinutes), (23, .thirtyMinutes), (30, .thirtyMinutes), (37, .thirtyMinutes),
            (38, .fortyFiveMinutes), (45, .fortyFiveMinutes), (52, .fortyFiveMinutes), (53, .sixtyMinutes),
            (60, .sixtyMinutes), (500, .sixtyMinutes),
        ]
        for (minutes, expected) in cases {
            XCTAssertEqual(BreakReminderInterval.clamped(minutes: minutes), expected, "minutes \(minutes)")
        }
    }

    @Test
    func testTimerRunsFiresExactlyOnceAtTheDeadlineAndReportsCountdown() {
        var timer = BreakTimer()
        XCTAssertEqual(timer.phase, .idle)
        XCTAssertEqual(timer.status(at: 100), .idle)
        XCTAssertEqual(timer.remaining(at: 100), 0)
        XCTAssertFalse(timer.advance(to: 1_000))

        timer.start(interval: .fifteenMinutes, at: 100)
        XCTAssertEqual(timer.phase, .running)
        XCTAssertEqual(timer.endsAt, 1_000)
        XCTAssertEqual(timer.remaining(at: 100), 900)
        XCTAssertEqual(timer.remaining(at: 550), 450)
        XCTAssertEqual(timer.status(at: 100).remainingSeconds, 900)
        XCTAssertEqual(timer.status(at: 100).remainingText, "15:00")
        XCTAssertEqual(timer.status(at: 100.2).remainingSeconds, 900, "Partial seconds round up for display")
        XCTAssertEqual(timer.status(at: 550).remainingText, "7:30")
        XCTAssertEqual(timer.status(at: 999.2).remainingSeconds, 1)
        XCTAssertEqual(timer.status(at: 999.2).remainingText, "0:01")
        XCTAssertEqual(timer.status(at: 999.2).phase, .running)

        XCTAssertFalse(timer.advance(to: 999.9))
        XCTAssertEqual(timer.phase, .running)
        XCTAssertTrue(timer.advance(to: 1_000))
        XCTAssertEqual(timer.phase, .finished)
        XCTAssertNil(timer.endsAt)
        XCTAssertEqual(timer.remaining(at: 1_000), 0)
        XCTAssertEqual(timer.status(at: 1_000).remainingSeconds, 0)
        XCTAssertEqual(timer.status(at: 1_000).remainingText, "0:00")
        XCTAssertTrue(timer.status(at: 1_000).isFinished)
        XCTAssertFalse(timer.advance(to: 5_000), "The reminder fires only once")
        XCTAssertEqual(timer.phase, .finished)
    }

    @Test
    func testCountdownNeverRoundsAboveTheChosenDurationAtLargeUptimes() {
        var timer = BreakTimer()
        let now = 50_000_000.123_456_7
        timer.start(interval: .fifteenMinutes, at: now)
        XCTAssertEqual(timer.status(at: now).remainingSeconds, 900)
        XCTAssertLessThanOrEqual(timer.status(at: now).remainingSeconds, 900)
    }

    @Test
    func testRestartReplacesTheDeadlineAndStopResetsTheTimer() {
        var timer = BreakTimer()
        timer.start(interval: .fifteenMinutes, at: 0)
        timer.start(interval: .fortyFiveMinutes, at: 10)
        XCTAssertEqual(timer.interval, .fortyFiveMinutes)
        XCTAssertEqual(timer.endsAt, 10 + 2_700)
        XCTAssertEqual(timer.remaining(at: 10), 2_700)

        timer.stop()
        XCTAssertEqual(timer.phase, .idle)
        XCTAssertNil(timer.endsAt)
        XCTAssertEqual(timer.remaining(at: 10), 0)
        XCTAssertEqual(timer.status(at: 10).phase, .idle)
        XCTAssertFalse(timer.status(at: 10).isActive)
        XCTAssertFalse(timer.advance(to: 100_000))
    }
}
