import CoreGraphics
import Testing
import Foundation
@testable import PokekuteCore

@Suite struct ScenePlannerTests {
    private let builtIn = ScreenInfo(
        id: 1,
        name: "Built-in Retina Display",
        frame: CGRect(x: 0, y: 0, width: 1710, height: 1107),
        visibleFrame: CGRect(x: 0, y: 0, width: 1710, height: 1073),
        safeAreaTop: 33,
        auxiliaryTopLeft: CGRect(x: 0, y: 1074, width: 763, height: 33),
        auxiliaryTopRight: CGRect(x: 948, y: 1074, width: 762, height: 33),
        isBuiltIn: true,
        isMain: true
    )

    private let external = ScreenInfo(
        id: 2,
        name: "External",
        frame: CGRect(x: -893, y: 1107, width: 3440, height: 1440),
        visibleFrame: CGRect(x: -893, y: 1107, width: 3440, height: 1440),
        isBuiltIn: false,
        isMain: false
    )

    // MARK: - Perch

    @Test
    func testPerchPropertiesAndClockwiseCycle() {
        XCTAssertTrue(Perch.islandLeading.isIsland)
        XCTAssertTrue(Perch.islandTrailing.isIsland)
        XCTAssertFalse(Perch.cornerLeading.isIsland)
        XCTAssertTrue(Perch.islandLeading.isLeading)
        XCTAssertTrue(Perch.cornerLeading.isLeading)
        XCTAssertFalse(Perch.islandTrailing.isLeading)
        XCTAssertFalse(Perch.cornerTrailing.isLeading)
        XCTAssertEqual(Perch.islandLeading.next, .islandTrailing)
        XCTAssertEqual(Perch.islandTrailing.next, .cornerTrailing)
        XCTAssertEqual(Perch.cornerTrailing.next, .cornerLeading)
        XCTAssertEqual(Perch.cornerLeading.next, .islandLeading)
        XCTAssertEqual(Set(Perch.allCases.map(\.title)).count, Perch.allCases.count)
        XCTAssertTrue(Perch.allCases.allSatisfy { !$0.title.isEmpty })
    }

    // MARK: - Notch geometry

    @Test
    func testNotchedScreenDerivesNotchRectFromPublicSafeAreaData() throws {
        XCTAssertTrue(builtIn.hasNotch)
        let notch = try XCTUnwrap(builtIn.notchRect)
        XCTAssertEqual(notch, CGRect(x: 763, y: 1074, width: 185, height: 33))
        XCTAssertEqual(builtIn.islandRect, notch)
    }

    @Test
    func testNotchDetectionRequiresConsistentSafeAreaAreas() {
        func screen(safeTop: CGFloat, left: CGRect?, right: CGRect?) -> ScreenInfo {
            ScreenInfo(id: 9, name: "Test", frame: CGRect(x: 0, y: 0, width: 1000, height: 800),
                       visibleFrame: CGRect(x: 0, y: 0, width: 1000, height: 780),
                       safeAreaTop: safeTop, auxiliaryTopLeft: left, auxiliaryTopRight: right)
        }
        let validLeft = CGRect(x: 0, y: 780, width: 400, height: 20)
        let validRight = CGRect(x: 500, y: 780, width: 500, height: 20)
        XCTAssertTrue(screen(safeTop: 20, left: validLeft, right: validRight).hasNotch)
        XCTAssertFalse(screen(safeTop: 0, left: validLeft, right: validRight).hasNotch)
        XCTAssertFalse(screen(safeTop: 20, left: nil, right: validRight).hasNotch)
        XCTAssertFalse(screen(safeTop: 20, left: validLeft, right: nil).hasNotch)
        XCTAssertFalse(screen(safeTop: 20, left: validLeft, right: CGRect(x: 400, y: 780, width: 600, height: 20)).hasNotch)
        XCTAssertFalse(screen(safeTop: 20, left: CGRect(x: 0, y: 780, width: 0, height: 20), right: validRight).hasNotch)
        XCTAssertNil(screen(safeTop: 20, left: validLeft, right: CGRect(x: 500, y: 780, width: 0, height: 20)).notchRect)
    }

    @Test
    func testIslandRectFallsBackToSimulatedPillOnNonNotchedDisplays() {
        XCTAssertFalse(external.hasNotch)
        XCTAssertNil(external.notchRect)
        let pill = external.islandRect
        XCTAssertEqual(pill.width, 126)
        XCTAssertEqual(pill.height, 30)
        XCTAssertEqual(pill.midX, external.frame.midX, accuracy: 0.001)
        XCTAssertEqual(pill.maxY, external.frame.maxY, accuracy: 0.001)
        // The simulated pill is always at least 48×16 even on very small screens.
        let tiny = ScreenInfo(id: 3, name: "Tiny", frame: CGRect(x: 0, y: 0, width: 40, height: 20), visibleFrame: CGRect(x: 0, y: 0, width: 40, height: 20))
        XCTAssertEqual(tiny.islandRect.size, CGSize(width: 48, height: 16))
    }

    // MARK: - Display selection

    @Test
    func testDisplaySelectorHonoursConnectedPreference() {
        let screens = [external, builtIn]
        XCTAssertEqual(DisplaySelector.resolve(screens: screens, preferredID: 2), external)
        XCTAssertEqual(DisplaySelector.resolve(screens: screens, preferredID: 1), builtIn)
        XCTAssertTrue(DisplaySelector.isConnected(1, screens: screens))
        XCTAssertFalse(DisplaySelector.isConnected(99, screens: screens))
        XCTAssertTrue(DisplaySelector.isConnected(nil, screens: screens))
    }

    @Test
    func testDisplaySelectorFallsBackToBuiltInNotchedThenMainThenFirst() {
        let plainBuiltIn = ScreenInfo(
            id: 5, name: "Old Built-in", frame: CGRect(x: 0, y: 0, width: 1440, height: 900),
            visibleFrame: CGRect(x: 0, y: 0, width: 1440, height: 875), isBuiltIn: true, isMain: false
        )
        let mainExternal = ScreenInfo(
            id: 6, name: "Main External", frame: CGRect(x: 1440, y: 0, width: 1920, height: 1080),
            visibleFrame: CGRect(x: 1440, y: 0, width: 1920, height: 1080), isMain: true
        )
        let sideExternal = ScreenInfo(
            id: 7, name: "Side", frame: CGRect(x: -1000, y: 0, width: 1000, height: 800),
            visibleFrame: CGRect(x: -1000, y: 0, width: 1000, height: 800)
        )

        // A disconnected preference behaves like automatic: built-in notched beats a main display.
        XCTAssertEqual(DisplaySelector.resolve(screens: [external, mainExternal, builtIn], preferredID: 99), builtIn)
        // Without any notched built-in, the main display wins over another built-in.
        XCTAssertEqual(DisplaySelector.resolve(screens: [plainBuiltIn, mainExternal, sideExternal], preferredID: 99), mainExternal)
        // Without main, the first connected display is used.
        XCTAssertEqual(DisplaySelector.resolve(screens: [sideExternal, plainBuiltIn], preferredID: 99), sideExternal)
        XCTAssertNil(DisplaySelector.resolve(screens: [], preferredID: nil))
        XCTAssertNil(DisplaySelector.resolve(screens: [], preferredID: 1))
    }

    // MARK: - Placement

    @Test
    func testNotchedIslandPerchesTuckAgainstNotchEdges() throws {
        let leading = ScenePlanner.plan(screen: builtIn, perch: .islandLeading, petSize: 96)
        XCTAssertEqual(leading.petFrame, CGRect(x: 669, y: 1011, width: 96, height: 96))
        XCTAssertNil(leading.islandFrame, "A real notch needs no simulated pill")
        XCTAssertEqual(leading.origin, CGPoint(x: 669, y: 1011))
        XCTAssertEqual(leading.screenID, 1)
        XCTAssertEqual(leading.perch, .islandLeading)
        XCTAssertEqual(leading.topEdgeY, 1011)
        XCTAssertEqual(leading.screenFrame, builtIn.frame)
        let notch = try XCTUnwrap(builtIn.notchRect)
        XCTAssertEqual(leading.petFrame.maxX, notch.minX + ScenePlanner.islandTuck, accuracy: 0.001)
        XCTAssertEqual(leading.petFrame.maxY, notch.maxY, accuracy: 0.001)

        let trailing = ScenePlanner.plan(screen: builtIn, perch: .islandTrailing, petSize: 96)
        XCTAssertEqual(trailing.petFrame, CGRect(x: 946, y: 1011, width: 96, height: 96))
        XCTAssertNil(trailing.islandFrame)
        XCTAssertEqual(trailing.petFrame.minX, notch.maxX - ScenePlanner.islandTuck, accuracy: 0.001)
        XCTAssertEqual(trailing.petFrame.maxY, notch.maxY, accuracy: 0.001)
    }

    @Test
    func testCornerPerchesStayInsideVisibleFrameWithMargins() {
        let leading = ScenePlanner.plan(screen: builtIn, perch: .cornerLeading, petSize: 96)
        XCTAssertEqual(leading.petFrame, CGRect(x: 18, y: 14, width: 96, height: 96))
        XCTAssertNil(leading.islandFrame)

        let trailing = ScenePlanner.plan(screen: builtIn, perch: .cornerTrailing, petSize: 96)
        XCTAssertEqual(trailing.petFrame, CGRect(x: 1596, y: 14, width: 96, height: 96))
        XCTAssertNil(trailing.islandFrame)

        // Corners avoid the Dock/menu bar because they are anchored to visibleFrame, not frame.
        XCTAssertTrue(builtIn.visibleFrame.contains(leading.petFrame))
        XCTAssertTrue(builtIn.visibleFrame.contains(trailing.petFrame))
        XCTAssertEqual(leading.petFrame.minX - builtIn.visibleFrame.minX, ScenePlanner.edgeMargin, accuracy: 0.001)
        XCTAssertEqual(builtIn.visibleFrame.maxX - trailing.petFrame.maxX, ScenePlanner.edgeMargin, accuracy: 0.001)
        XCTAssertEqual(leading.petFrame.minY - builtIn.visibleFrame.minY, ScenePlanner.bottomMargin, accuracy: 0.001)
    }

    @Test
    func testNonNotchedDisplayShowsSimulatedPillAboveIslandPerches() {
        let pill = external.islandRect
        let leading = ScenePlanner.plan(screen: external, perch: .islandLeading, petSize: 96)
        XCTAssertEqual(leading.islandFrame, pill)
        XCTAssertEqual(leading.petFrame, CGRect(x: 670, y: 2451, width: 96, height: 96))
        XCTAssertEqual(leading.petFrame.maxY, external.frame.maxY, accuracy: 0.001)
        XCTAssertEqual(leading.petFrame.maxX, pill.minX + ScenePlanner.islandTuck, accuracy: 0.001)

        let trailing = ScenePlanner.plan(screen: external, perch: .islandTrailing, petSize: 96)
        XCTAssertEqual(trailing.islandFrame, pill)
        XCTAssertEqual(trailing.petFrame, CGRect(x: 888, y: 2451, width: 96, height: 96))
        XCTAssertEqual(trailing.petFrame.minX, pill.maxX - ScenePlanner.islandTuck, accuracy: 0.001)

        // The simulated pill overlaps the top of the pet window so it reads as hanging from it.
        XCTAssertTrue(leading.petFrame.intersects(pill))
        XCTAssertEqual(leading.petFrame.maxY, pill.maxY, accuracy: 0.001)
    }

    @Test
    func testExternalCornerPerchesUseThatScreensVisibleFrame() {
        let leading = ScenePlanner.plan(screen: external, perch: .cornerLeading, petSize: 96)
        XCTAssertEqual(leading.petFrame, CGRect(x: -875, y: 1121, width: 96, height: 96))
        XCTAssertNil(leading.islandFrame)

        let trailing = ScenePlanner.plan(screen: external, perch: .cornerTrailing, petSize: 48)
        XCTAssertEqual(trailing.petFrame, CGRect(x: 2481, y: 1121, width: 48, height: 48))
        XCTAssertTrue(external.visibleFrame.contains(trailing.petFrame))
    }

    @Test
    func testPetSizesFromSettingsProduceSquareFrames() {
        for (size, points) in [(PetSize.small, CGFloat(48)), (.medium, 72), (.large, 96)] {
            for perch in Perch.allCases {
                let placement = ScenePlanner.plan(screen: builtIn, perch: perch, petSize: size.points)
                XCTAssertEqual(placement.petFrame.width, points)
                XCTAssertEqual(placement.petFrame.height, points)
                XCTAssertGreaterThanOrEqual(placement.petFrame.minX, builtIn.frame.minX)
                XCTAssertLessThanOrEqual(placement.petFrame.maxX, builtIn.frame.maxX)
            }
        }
    }

    @Test
    func testIslandPerchXIsClampedToScreenBoundsOnNarrowDisplays() {
        let narrow = ScreenInfo(
            id: 8, name: "Narrow", frame: CGRect(x: 0, y: 0, width: 400, height: 300),
            visibleFrame: CGRect(x: 0, y: 0, width: 400, height: 280),
            safeAreaTop: 20,
            auxiliaryTopLeft: CGRect(x: 0, y: 280, width: 10, height: 20),
            auxiliaryTopRight: CGRect(x: 20, y: 280, width: 380, height: 20),
            isBuiltIn: true
        )
        let leading = ScenePlanner.plan(screen: narrow, perch: .islandLeading, petSize: 48)
        XCTAssertEqual(leading.petFrame.minX, 0)
        let trailing = ScenePlanner.plan(screen: narrow, perch: .islandTrailing, petSize: 48)
        XCTAssertEqual(trailing.petFrame.minX, 18)
        // A pet larger than the screen degenerates safely to the frame origin.
        let huge = ScenePlanner.plan(screen: narrow, perch: .cornerTrailing, petSize: 600)
        XCTAssertEqual(huge.petFrame.minX, 0)
        XCTAssertEqual(huge.petFrame.minY, 0)
    }

    // MARK: - Travel

    @Test
    func testCornerToIslandRouteGoesUpThePerimeterThenAcrossTheTop() throws {
        let start = ScenePlanner.plan(screen: builtIn, perch: .cornerLeading, petSize: 96).origin
        let destination = ScenePlanner.plan(screen: builtIn, perch: .islandTrailing, petSize: 96)
        let plan = try XCTUnwrap(TravelPlan(from: start, to: destination))
        XCTAssertEqual(plan.waypoints, [CGPoint(x: 18, y: 14), CGPoint(x: 18, y: 1011), CGPoint(x: 946, y: 1011)])
        XCTAssertEqual(Double(plan.totalDistance), 997 + 928, accuracy: 0.001)
        XCTAssertEqual(plan.duration, (997 + 928) / ScenePlanner.travelSpeed, accuracy: 0.0001)
    }

    @Test
    func testIslandToCornerRouteCrossesTheTopThenGoesDownTheSide() throws {
        let start = ScenePlanner.plan(screen: builtIn, perch: .islandLeading, petSize: 96).origin
        let destination = ScenePlanner.plan(screen: builtIn, perch: .cornerLeading, petSize: 96)
        let plan = try XCTUnwrap(TravelPlan(from: start, to: destination))
        XCTAssertEqual(plan.waypoints, [CGPoint(x: 669, y: 1011), CGPoint(x: 18, y: 1011), CGPoint(x: 18, y: 14)])
        XCTAssertEqual(Double(plan.totalDistance), 651 + 997, accuracy: 0.001)
        XCTAssertEqual(plan.duration, (651 + 997) / 650, accuracy: 0.0001)
    }

    @Test
    func testTravelBetweenIslandPerchesPassesBehindTheNotch() throws {
        let start = ScenePlanner.plan(screen: builtIn, perch: .islandLeading, petSize: 96).origin
        let destination = ScenePlanner.plan(screen: builtIn, perch: .islandTrailing, petSize: 96)
        let plan = try XCTUnwrap(TravelPlan(from: start, to: destination))
        XCTAssertEqual(plan.waypoints, [CGPoint(x: 669, y: 1011), CGPoint(x: 946, y: 1011)])
        XCTAssertEqual(Double(plan.totalDistance), 277, accuracy: 0.001)
        XCTAssertEqual(plan.duration, 0.65, accuracy: 0.0001, "Short trips have a minimum duration")

        let notch = try XCTUnwrap(builtIn.notchRect)
        let midpoint = plan.origin(at: 0.5)
        XCTAssertEqual(Double(midpoint.x), 807.5, accuracy: 0.001)
        XCTAssertEqual(Double(midpoint.y), 1011, accuracy: 0.001)
        let petAtMidpoint = CGRect(origin: midpoint, size: CGSize(width: 96, height: 96))
        XCTAssertTrue(petAtMidpoint.intersects(notch), "En route the pet window must overlap the notch")
    }

    @Test
    func testTravelPassesBehindTheSimulatedPillOnNonNotchedDisplays() throws {
        let start = ScenePlanner.plan(screen: external, perch: .islandLeading, petSize: 96).origin
        let destination = ScenePlanner.plan(screen: external, perch: .islandTrailing, petSize: 96)
        let plan = try XCTUnwrap(TravelPlan(from: start, to: destination))
        XCTAssertEqual(plan.waypoints.count, 2)
        XCTAssertEqual(Double(plan.waypoints[0].y), 2451, accuracy: 0.001)
        let pill = try XCTUnwrap(destination.islandFrame)
        let midpoint = plan.origin(at: 0.5)
        let petAtMidpoint = CGRect(origin: midpoint, size: CGSize(width: 96, height: 96))
        XCTAssertTrue(petAtMidpoint.intersects(pill))
        XCTAssertEqual(petAtMidpoint.maxY, pill.maxY, accuracy: 0.001)
    }

    @Test
    func testTravelFromCornerToCornerStaysOnPerimeter() throws {
        let start = ScenePlanner.plan(screen: builtIn, perch: .cornerLeading, petSize: 96).origin
        let destination = ScenePlanner.plan(screen: builtIn, perch: .cornerTrailing, petSize: 96)
        let plan = try XCTUnwrap(TravelPlan(from: start, to: destination))
        XCTAssertEqual(plan.waypoints, [
            CGPoint(x: 18, y: 14), CGPoint(x: 18, y: 1011), CGPoint(x: 1596, y: 1011), CGPoint(x: 1596, y: 14),
        ])
        XCTAssertEqual(Double(plan.totalDistance), 997 + 1578 + 997, accuracy: 0.001)
        XCTAssertEqual(plan.duration, 3.8, accuracy: 0.0001, "Long trips are capped at 3.8 s")
    }

    @Test
    func testTravelOriginFollowsEasedDistanceAlongPolyline() throws {
        let start = CGPoint(x: 100, y: 0)
        let destination = ScenePlanner.plan(screen: builtIn, perch: .islandLeading, petSize: 96)
        let plan = try XCTUnwrap(TravelPlan(from: start, to: destination))
        // Vertical up to the top strip (y 1011), then across to x 669.
        XCTAssertEqual(plan.waypoints.first, CGPoint(x: 100, y: 0))
        XCTAssertEqual(plan.waypoints.last, CGPoint(x: 669, y: 1011))
        XCTAssertEqual(plan.origin(at: 0), plan.waypoints.first)
        XCTAssertEqual(plan.origin(at: 1), plan.waypoints.last)
        XCTAssertEqual(plan.origin(at: -3), plan.waypoints.first)
        XCTAssertEqual(plan.origin(at: 4), plan.waypoints.last)

        // At 25% time the sine easing has covered ~14.6% of the total distance.
        let total = Double(plan.totalDistance)
        let expectedDistance = TravelPlan.easeInOutSine(0.25) * total
        let quarter = plan.origin(at: 0.25)
        let travelled = Double(quarter.y - start.y) + Double(quarter.x - start.x)
        XCTAssertEqual(travelled, expectedDistance, accuracy: 0.001)
        // At 50% it is still climbing the side, while by 80% it has reached the top strip.
        XCTAssertEqual(Double(plan.origin(at: 0.5).y), TravelPlan.easeInOutSine(0.5) * total, accuracy: 0.001)
        XCTAssertEqual(Double(plan.origin(at: 0.8).y), 1011, accuracy: 0.001)
    }

    @Test
    func testTravelPlanHasZeroDistanceWhenAlreadyAtDestination() throws {
        let destination = ScenePlanner.plan(screen: builtIn, perch: .islandLeading, petSize: 96)
        let plan = try XCTUnwrap(TravelPlan(from: destination.origin, to: destination))
        XCTAssertEqual(plan.waypoints, [destination.origin])
        XCTAssertEqual(plan.totalDistance, 0)
        XCTAssertEqual(plan.duration, 0.65, accuracy: 0.0001)
        XCTAssertEqual(plan.origin(at: 0.5), destination.origin)
    }

    @Test
    func testTravelPlanTurnsTheRunnerToFaceEachVerticalScreenEdge() throws {
        let leftPerch = ScenePlanner.plan(screen: builtIn, perch: .cornerLeading, petSize: 72)
        let rightPerch = ScenePlanner.plan(screen: builtIn, perch: .cornerTrailing, petSize: 72)
        let plan = try XCTUnwrap(TravelPlan(from: rightPerch.origin, to: leftPerch))
        // Up the right edge, across to the left, then down the left edge.
        XCTAssertEqual(plan.orientation(at: 0.25), .up(onRightEdge: true), "Climbing the right edge faces up")
        XCTAssertEqual(plan.orientation(at: 0.5), .left, "Across the top strip faces left")
        XCTAssertEqual(plan.orientation(at: 0.75), .down(onRightEdge: false), "Dropping down the left edge faces down")

        let reverse = try XCTUnwrap(TravelPlan(from: leftPerch.origin, to: rightPerch))
        XCTAssertEqual(reverse.orientation(at: 0.25), .up(onRightEdge: false), "Climbing the left edge faces up")
        XCTAssertEqual(reverse.orientation(at: 0.5), .right, "Across the top strip faces right")
        XCTAssertEqual(reverse.orientation(at: 0.75), .down(onRightEdge: true), "Dropping down the right edge faces down")
        XCTAssertEqual(reverse.orientation(at: 0), .up(onRightEdge: false), "A route starting upward already faces up")

        let island = ScenePlanner.plan(screen: builtIn, perch: .islandLeading, petSize: 72)
        let stationary = try XCTUnwrap(TravelPlan(from: island.origin, to: island))
        XCTAssertEqual(stationary.orientation(at: 0.5), .right)

        let straightUp = try XCTUnwrap(TravelPlan(from: CGPoint(x: leftPerch.origin.x, y: 0), to: leftPerch))
        XCTAssertTrue(straightUp.waypoints.allSatisfy { $0.x == leftPerch.origin.x })
        XCTAssertEqual(straightUp.orientation(at: 0.5), .up(onRightEdge: false), "A vertical climb on the left faces up")

        let straightDown = try XCTUnwrap(TravelPlan(
            from: CGPoint(x: rightPerch.origin.x, y: builtIn.frame.maxY), to: rightPerch
        ))
        XCTAssertTrue(straightDown.waypoints.allSatisfy { $0.x == rightPerch.origin.x })
        XCTAssertEqual(straightDown.orientation(at: 0.5), .down(onRightEdge: true), "A vertical drop on the right faces down")
    }

    @Test
    func testEasingIsClampedSymmetricAndMonotonic() {
        XCTAssertEqual(TravelPlan.easeInOutSine(-1), 0, accuracy: 0.0001)
        XCTAssertEqual(TravelPlan.easeInOutSine(0), 0, accuracy: 0.0001)
        XCTAssertEqual(TravelPlan.easeInOutSine(0.25), 0.5 - 0.5 * cos(.pi * 0.25), accuracy: 0.0000001)
        XCTAssertEqual(TravelPlan.easeInOutSine(0.5), 0.5, accuracy: 0.0000001)
        XCTAssertEqual(TravelPlan.easeInOutSine(0.75) + TravelPlan.easeInOutSine(0.25), 1, accuracy: 0.0000001)
        XCTAssertEqual(TravelPlan.easeInOutSine(1), 1, accuracy: 0.0001)
        XCTAssertEqual(TravelPlan.easeInOutSine(2), 1, accuracy: 0.0001)
        var previous = -1.0
        for step in 0...50 {
            let value = TravelPlan.easeInOutSine(Double(step) / 50.0)
            XCTAssertGreaterThanOrEqual(value, previous)
            previous = value
        }
    }

    // MARK: - Roaming

    @Test
    func testRoamSchedulerFiresOnIntervalOnlyWhenEnabledAwakeAndNotTravelling() {
        var scheduler = RoamScheduler()
        XCTAssertNil(scheduler.nextRoamAt)
        scheduler.reset(at: 0, interval: 90)
        XCTAssertEqual(scheduler.nextRoamAt, 90)
        XCTAssertFalse(scheduler.shouldRoam(at: 89.9, isEnabled: true, interval: 90, isSleeping: false, isTravelling: false))
        XCTAssertTrue(scheduler.shouldRoam(at: 90, isEnabled: true, interval: 90, isSleeping: false, isTravelling: false))
        XCTAssertEqual(scheduler.nextRoamAt, 180)
        XCTAssertFalse(scheduler.shouldRoam(at: 180, isEnabled: true, interval: 90, isSleeping: true, isTravelling: false))
        XCTAssertEqual(scheduler.nextRoamAt, 270, "A missed roam while asleep is deferred, not queued twice")
        XCTAssertFalse(scheduler.shouldRoam(at: 270, isEnabled: true, interval: 90, isSleeping: false, isTravelling: true))
        XCTAssertEqual(scheduler.nextRoamAt, 360)
        XCTAssertTrue(scheduler.shouldRoam(at: 365, isEnabled: true, interval: 90, isSleeping: false, isTravelling: false))
        XCTAssertEqual(scheduler.nextRoamAt, 455, "The next roam counts from the actual departure time")
    }

    @Test
    func testRoamSchedulerResetsWhenIntervalChangesOrIsDisabled() {
        var scheduler = RoamScheduler(interval: 90)
        XCTAssertFalse(scheduler.shouldRoam(at: 0, isEnabled: true, interval: 90, isSleeping: false, isTravelling: false))
        XCTAssertEqual(scheduler.nextRoamAt, 90)
        // Changing the interval restarts the countdown.
        XCTAssertFalse(scheduler.shouldRoam(at: 50, isEnabled: true, interval: 30, isSleeping: false, isTravelling: false))
        XCTAssertEqual(scheduler.nextRoamAt, 80)
        XCTAssertTrue(scheduler.shouldRoam(at: 80, isEnabled: true, interval: 30, isSleeping: false, isTravelling: false))
        XCTAssertEqual(scheduler.nextRoamAt, 110)
        // Disabling clears the schedule.
        XCTAssertFalse(scheduler.shouldRoam(at: 90, isEnabled: false, interval: 30, isSleeping: false, isTravelling: false))
        XCTAssertNil(scheduler.nextRoamAt)
        // Re-enabling starts a fresh interval from now.
        XCTAssertFalse(scheduler.shouldRoam(at: 200, isEnabled: true, interval: 30, isSleeping: false, isTravelling: false))
        XCTAssertEqual(scheduler.nextRoamAt, 230)
        XCTAssertFalse(scheduler.shouldRoam(at: 230, isEnabled: true, interval: 0, isSleeping: false, isTravelling: false))
        XCTAssertNil(scheduler.nextRoamAt)
        scheduler.disable()
        XCTAssertNil(scheduler.nextRoamAt)
    }

    @Test
    func testZeroIntervalDisablesRoamingFromTheStart() {
        var scheduler = RoamScheduler(interval: 0)
        XCTAssertFalse(scheduler.shouldRoam(at: 10_000, isEnabled: true, interval: 0, isSleeping: false, isTravelling: false))
        XCTAssertNil(scheduler.nextRoamAt)
        scheduler.reset(at: 10, interval: 0)
        XCTAssertNil(scheduler.nextRoamAt)
        scheduler.reset(at: 20, interval: 15)
        XCTAssertEqual(scheduler.nextRoamAt, 35)
    }
}
