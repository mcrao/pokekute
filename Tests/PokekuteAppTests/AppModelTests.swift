import AppKit
import CoreGraphics
import Foundation
import ImageIO
import PokekuteCore
import Testing
import UniformTypeIdentifiers
@testable import Pokekute

@MainActor
@Suite struct AppModelTests {
    private struct Harness {
        let store: InMemoryKeyValueStore
        let settingsStore: SettingsStore
        let probe: FakeActivityProbe
        let login: FakeLoginItemController
        let sound: FakeSoundPlayer
        let screens: ScreenBox
        let model: AppModel
    }

    private final class ScreenBox {
        var value: [ScreenInfo]
        init(_ value: [ScreenInfo]) { self.value = value }
    }

    private func makeHarness(
        saved: PokekuteSettings = PokekuteSettings(),
        screens: [ScreenInfo] = [TestScreens.notchedBuiltIn()],
        customDirectory: URL? = nil,
        overlay: OverlayController? = nil,
        sound: FakeSoundPlayer? = nil
    ) -> Harness {
        let sound = sound ?? FakeSoundPlayer()
        let store = InMemoryKeyValueStore()
        let settingsStore = SettingsStore(store: store)
        settingsStore.save(saved)
        let probe = FakeActivityProbe()
        let login = FakeLoginItemController()
        let screenBox = ScreenBox(screens)
        let library = CharacterLibrary(customDirectory: customDirectory)
        let model = AppModel(
            settingsStore: settingsStore,
            characterLibrary: library,
            activityProbe: probe,
            loginItemController: login,
            soundPlayer: sound,
            overlay: overlay,
            screensProvider: { screenBox.value }
        )
        return Harness(store: store, settingsStore: settingsStore, probe: probe, login: login, sound: sound, screens: screenBox, model: model)
    }

    private func examplesCharactersDirectory() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Examples/Characters", isDirectory: true)
    }

    private func makeTemporaryDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("pokekute-tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func writeOpaquePNG(
        to url: URL,
        width: Int,
        height: Int,
        pixel: (Int, Int) -> (UInt8, UInt8, UInt8, UInt8)
    ) throws {
        var bytes: [UInt8] = []
        bytes.reserveCapacity(width * height * 4)
        for y in 0..<height {
            for x in 0..<width {
                let (r, g, b, a) = pixel(x, y)
                bytes.append(contentsOf: [r, g, b, a])
            }
        }
        guard let provider = CGDataProvider(data: Data(bytes) as CFData),
              let image = CGImage(
                width: width,
                height: height,
                bitsPerComponent: 8,
                bitsPerPixel: 32,
                bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                provider: provider,
                decode: nil,
                shouldInterpolate: false,
                intent: .defaultIntent
              ),
              let destination = CGImageDestinationCreateWithURL(
                url as CFURL, UTType.png.identifier as CFString, 1, nil
              ) else {
            throw NSError(domain: "AppModelTests", code: 1)
        }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else {
            throw NSError(domain: "AppModelTests", code: 2)
        }
    }

    // MARK: - Startup

    @Test
    func testStartFallsBackToPikachuWhenSavedCharacterIsMissingAndPersists() {
        var saved = PokekuteSettings()
        saved.characterID = "missing-pet"
        let harness = makeHarness(saved: saved)
        harness.model.start()
        defer { harness.model.stop() }

        XCTAssertEqual(harness.model.settings.characterID, "pikachu")
        XCTAssertEqual(harness.model.activeCharacterID, "pikachu")
        XCTAssertEqual(harness.settingsStore.load().characterID, "pikachu")
        XCTAssertEqual(harness.model.activeScreenID, 1)
    }

    @Test
    func testStartSyncsLaunchAtLoginWithTheActualSystemState() {
        var saved = PokekuteSettings()
        saved.launchAtLogin = true
        let harness = makeHarness(saved: saved)
        harness.login.isEnabled = false
        harness.model.start()
        defer { harness.model.stop() }

        XCTAssertFalse(harness.model.settings.launchAtLogin)
        XCTAssertFalse(harness.settingsStore.load().launchAtLogin)
        XCTAssertNil(harness.model.loginItemError)
    }

    // MARK: - Settings

    @Test
    func testEverySettingsFieldRoundTripsThroughPersistence() {
        let harness = makeHarness(screens: [TestScreens.notchedBuiltIn(), TestScreens.externalPlain()])
        harness.model.start()
        defer { harness.model.stop() }

        harness.model.updateSettings { settings in
            settings.displayID = 2
            settings.perch = .cornerTrailing
            settings.size = .large
            settings.reactToActivity = false
            settings.sensitivity = .energetic
            settings.napTimeout = .oneMinute
            settings.idleFlourishes = false
            settings.roamEnabled = true
            settings.roamInterval = .thirtySeconds
            settings.showOverFullScreen = true
            settings.breakReminderInterval = .fortyFiveMinutes
        }

        let persisted = harness.settingsStore.load()
        XCTAssertEqual(persisted, harness.model.settings)
        XCTAssertEqual(persisted.displayID, 2)
        XCTAssertEqual(persisted.perch, .cornerTrailing)
        XCTAssertEqual(persisted.size, .large)
        XCTAssertFalse(persisted.reactToActivity)
        XCTAssertEqual(persisted.sensitivity, .energetic)
        XCTAssertEqual(persisted.napTimeout, .oneMinute)
        XCTAssertFalse(persisted.idleFlourishes)
        XCTAssertTrue(persisted.roamEnabled)
        XCTAssertEqual(persisted.roamInterval, .thirtySeconds)
        XCTAssertTrue(persisted.showOverFullScreen)
        XCTAssertEqual(persisted.breakReminderInterval, .fortyFiveMinutes)
        XCTAssertEqual(harness.model.activeScreenID, 2)
    }

    @Test
    func testSelectingPerchTravelsThenSnapsToTheDestinationWithOverlay() {
        let overlay = OverlayController()
        let screen = TestScreens.externalPlain()
        let harness = makeHarness(saved: {
            var settings = PokekuteSettings()
            settings.perch = .islandLeading
            settings.displayID = screen.id
            return settings
        }(), screens: [screen], overlay: overlay)
        harness.model.start()
        defer { harness.model.stop() }

        let startOrigin = ScenePlanner.plan(screen: screen, perch: .islandLeading, petSize: PetSize.medium.points).petFrame.origin
        XCTAssertEqual(overlay.petPanel.frame.origin, startOrigin)
        XCTAssertTrue(overlay.pillPanel.isVisible, "Simulated island pill appears on a display without a notch")

        harness.model.selectPerch(.cornerTrailing)
        XCTAssertTrue(harness.model.isTravelling)
        XCTAssertEqual(harness.model.settings.perch, .cornerTrailing)
        XCTAssertEqual(harness.settingsStore.load().perch, .cornerTrailing)

        harness.model.tick(at: ProcessInfo.processInfo.systemUptime + 10)
        let destination = ScenePlanner.plan(screen: screen, perch: .cornerTrailing, petSize: PetSize.medium.points).petFrame.origin
        XCTAssertFalse(harness.model.isTravelling)
        XCTAssertEqual(overlay.petPanel.frame.origin, destination)
    }

    @Test
    func testChangingSizeSnapsWithoutTravel() {
        let overlay = OverlayController()
        let screen = TestScreens.notchedBuiltIn()
        let harness = makeHarness(screens: [screen], overlay: overlay)
        harness.model.start()
        defer { harness.model.stop() }

        harness.model.updateSettings { $0.size = .large }
        XCTAssertFalse(harness.model.isTravelling)
        let expected = ScenePlanner.plan(screen: screen, perch: .islandLeading, petSize: PetSize.large.points).petFrame
        XCTAssertEqual(overlay.petPanel.frame, expected)
        XCTAssertTrue(overlay.petPanel.isVisible)
        XCTAssertFalse(overlay.pillPanel.isVisible, "A hardware notch needs no simulated pill")
    }

    // MARK: - Break reminder

    @Test
    func testStartingBreakReminderPersistsDurationAndChimesOnceWithCheerWhenTimeIsUp() {
        let harness = makeHarness()
        harness.model.start()
        defer { harness.model.stop() }
        let startedAt = ProcessInfo.processInfo.systemUptime

        harness.model.startBreakReminder(interval: .fifteenMinutes)
        XCTAssertTrue(harness.model.breakReminder.isRunning)
        XCTAssertEqual(harness.model.breakReminder.phase, .running)
        XCTAssertEqual(harness.model.breakReminder.interval, .fifteenMinutes)
        XCTAssertEqual(harness.model.settings.breakReminderInterval, .fifteenMinutes)
        XCTAssertEqual(harness.settingsStore.load().breakReminderInterval, .fifteenMinutes)
        XCTAssertGreaterThan(harness.model.breakReminder.remainingSeconds, 895)
        XCTAssertLessThanOrEqual(harness.model.breakReminder.remainingSeconds, 900)
        XCTAssertEqual(harness.sound.breakReminderPlayCount, 0)

        harness.model.tick(at: startedAt + 899)
        XCTAssertTrue(harness.model.breakReminder.isRunning)
        XCTAssertEqual(harness.sound.breakReminderPlayCount, 0)
        XCTAssertNotEqual(harness.model.petState.clip, .cheer)

        harness.model.tick(at: startedAt + 901)
        XCTAssertEqual(harness.model.breakReminder.phase, .finished)
        XCTAssertEqual(harness.model.breakReminder.remainingSeconds, 0)
        XCTAssertEqual(harness.model.breakReminder.remainingText, "0:00")
        XCTAssertEqual(harness.sound.breakReminderPlayCount, 1)
        XCTAssertEqual(harness.model.petState.clip, .cheer, "Pikachu should cheer alongside the chime")

        harness.model.tick(at: startedAt + 902)
        XCTAssertEqual(harness.sound.breakReminderPlayCount, 1, "The reminder chimes exactly once")
        XCTAssertEqual(harness.model.breakReminder.phase, .finished)

        harness.model.stopBreakReminder()
        XCTAssertEqual(harness.model.breakReminder, .idle)
        XCTAssertFalse(harness.model.breakReminder.isActive)
    }

    @Test
    func testBreakReminderUsesSavedDurationAndResetRestoresDefaults() {
        var saved = PokekuteSettings()
        saved.breakReminderInterval = .sixtyMinutes
        let harness = makeHarness(saved: saved)
        harness.model.start()
        defer { harness.model.stop() }

        harness.model.startBreakReminder()
        XCTAssertTrue(harness.model.breakReminder.isRunning)
        XCTAssertEqual(harness.model.breakReminder.interval, .sixtyMinutes)
        XCTAssertGreaterThan(harness.model.breakReminder.remainingSeconds, 3595)
        XCTAssertLessThanOrEqual(harness.model.breakReminder.remainingSeconds, 3600)

        harness.model.playBreakReminderSound()
        XCTAssertEqual(harness.sound.breakReminderPlayCount, 1, "Test Sound plays the chime immediately")

        harness.model.resetSettings()
        XCTAssertEqual(harness.model.breakReminder, .idle)
        XCTAssertEqual(harness.model.settings.breakReminderInterval, .thirtyMinutes)
        XCTAssertEqual(harness.settingsStore.load(), PokekuteSettings())
    }

    @Test
    func testBundledPikachuSoundResourcesAreValidPlayableWAVs() throws {
        let reminder = try #require(PikachuSoundAssets.breakReminder, "pikachu.wav should ship in the resource bundle")
        let click = try #require(PikachuSoundAssets.petClick, "pika.wav should ship in the resource bundle")
        func tag(_ data: Data, _ range: Range<Int>) -> String {
            String(data: data.subdata(in: range), encoding: .ascii) ?? ""
        }
        func uint32(_ data: Data, at offset: Int) -> UInt32 {
            data[offset..<offset + 4].reversed().reduce(UInt32(0)) { ($0 << 8) | UInt32($1) }
        }
        _ = NSApplication.shared
        for (name, data) in [("pikachu.wav", reminder), ("pika.wav", click)] {
            XCTAssertEqual(tag(data, 0..<4), "RIFF", name)
            XCTAssertEqual(tag(data, 8..<12), "WAVE", name)
            XCTAssertEqual(tag(data, 12..<16), "fmt ", name)
            XCTAssertEqual(uint32(data, at: 24), 44_100, "\(name) sample rate")
            XCTAssertNotNil(NSSound(data: data), "\(name) should be playable by AppKit")
        }
        XCTAssertGreaterThan(reminder.count, click.count, "The reminder clip is longer than the click clip")
    }

    @Test
    func testClickingThePetPlaysTheClickSoundWithoutDisturbingTheBreakSound() {
        let overlay = OverlayController()
        let harness = makeHarness(overlay: overlay)
        harness.model.start()
        defer { harness.model.stop() }

        overlay.petView.onClick?()
        XCTAssertEqual(harness.sound.petClickPlayCount, 1)
        XCTAssertEqual(harness.sound.breakReminderPlayCount, 0)

        harness.model.playBreakReminderSound()
        XCTAssertEqual(harness.sound.breakReminderPlayCount, 1)
        XCTAssertEqual(harness.sound.petClickPlayCount, 1)
    }

    // MARK: - Activity and behaviour

    @Test
    func testForcedNapStaysAsleepThroughMenuClickActivityUntilWakeUp() {
        let harness = makeHarness()
        harness.model.start()
        defer { harness.model.stop() }
        let base = ProcessInfo.processInfo.systemUptime + 0.5

        harness.probe.sampleValue = ActivitySample(keyboardAge: 3.0, mouseClickAge: 8.0)
        harness.model.tick(at: base)
        harness.model.toggleNap()
        harness.model.tick(at: base + 0.033)
        XCTAssertTrue(harness.model.petState.isSleeping)
        XCTAssertEqual(harness.model.petState.clip, .sleep)

        // Opening the menu bar icon is a real mouse click, reported by the activity probe.
        harness.probe.sampleValue = ActivitySample(keyboardAge: 3.033, mouseClickAge: 0.02)
        harness.model.tick(at: base + 0.066)
        XCTAssertTrue(harness.model.petState.isSleeping, "Clicking the menu bar icon must not wake a manual nap")
        XCTAssertEqual(harness.model.petState.clip, .sleep)
        XCTAssertFalse(harness.model.petState.isOneShot)

        harness.probe.sampleValue = ActivitySample(keyboardAge: 0.02, mouseClickAge: 0.053)
        harness.model.tick(at: base + 0.099)
        XCTAssertTrue(harness.model.petState.isSleeping, "Typing must not wake a manual nap either")

        harness.probe.sampleValue = ActivitySample(keyboardAge: 0.053, mouseClickAge: 0.086)
        harness.model.toggleNap()
        harness.model.tick(at: base + 0.132)
        XCTAssertFalse(harness.model.petState.isSleeping, "Wake Up explicitly ends the manual nap")
        XCTAssertEqual(harness.model.petState.clip, .idle)
    }

    @Test
    func testBreakReminderWakesForcedNapWithCheerAndSoundWhenTimeIsUp() {
        let harness = makeHarness()
        harness.model.start()
        defer { harness.model.stop() }
        let startedAt = ProcessInfo.processInfo.systemUptime

        harness.model.toggleNap()
        harness.model.tick(at: startedAt + 0.1)
        XCTAssertTrue(harness.model.petState.isSleeping)

        harness.model.startBreakReminder(interval: .fifteenMinutes)
        harness.model.tick(at: startedAt + 60)
        XCTAssertTrue(harness.model.petState.isSleeping, "The nap continues until the reminder deadline")
        XCTAssertEqual(harness.sound.breakReminderPlayCount, 0)

        harness.model.tick(at: startedAt + 15 * 60 + 2)
        XCTAssertFalse(harness.model.petState.isSleeping, "The break reminder wakes Pikachu automatically")
        XCTAssertEqual(harness.model.petState.clip, .cheer)
        XCTAssertEqual(harness.sound.breakReminderPlayCount, 1)
    }

    @Test
    func testTypingAndClicksDriveAnimationsThroughTheTickLoop() {
        let harness = makeHarness()
        harness.model.start()
        defer { harness.model.stop() }
        let base = ProcessInfo.processInfo.systemUptime + 0.5

        harness.probe.sampleValue = ActivitySample(keyboardAge: 3.0, mouseClickAge: 8.0)
        harness.model.tick(at: base)
        XCTAssertEqual(harness.model.petState.clip, .idle)

        // One fresh keystroke between polls: keyboard age drops instead of growing by the elapsed time.
        harness.probe.sampleValue = ActivitySample(keyboardAge: 0.02, mouseClickAge: 8.033)
        harness.model.tick(at: base + 0.033)
        XCTAssertEqual(harness.model.petState.clip, .typing)
        XCTAssertTrue(harness.model.petState.isTyping)

        // A click somewhere else and a quiet keyboard: cheer one-shot.
        harness.probe.sampleValue = ActivitySample(keyboardAge: 0.5, mouseClickAge: 0.01)
        harness.model.tick(at: base + 0.066)
        XCTAssertEqual(harness.model.petState.clip, .cheer)
        XCTAssertTrue(harness.model.petState.isOneShot)
    }

    @Test
    func testReactionsOffStaysIdleWhileInputKeepsTheNapTimerFresh() {
        let harness = makeHarness(saved: {
            var settings = PokekuteSettings()
            settings.napTimeout = .oneMinute
            settings.idleFlourishes = false
            return settings
        }())
        harness.model.start()
        defer { harness.model.stop() }
        let base = ProcessInfo.processInfo.systemUptime + 0.5

        harness.model.updateSettings { $0.reactToActivity = false }
        harness.probe.sampleValue = ActivitySample(keyboardAge: 3.0, mouseClickAge: nil)
        harness.model.tick(at: base)
        // Typing at base + 45s. The nap timer must count from this input, not from launch.
        harness.probe.sampleValue = ActivitySample(keyboardAge: 0.02, mouseClickAge: nil)
        harness.model.tick(at: base + 45)
        XCTAssertEqual(harness.model.petState.clip, .idle)
        XCTAssertFalse(harness.model.petState.isTyping, "Reactions are off, so typing must not animate")
        XCTAssertFalse(harness.model.petState.isSleeping)

        harness.probe.sampleValue = ActivitySample(keyboardAge: 30.5, mouseClickAge: nil)
        harness.model.tick(at: base + 75)
        XCTAssertFalse(harness.model.petState.isSleeping, "30s after the latest input is inside a 60s nap timeout")

        harness.probe.sampleValue = ActivitySample(keyboardAge: 62.0, mouseClickAge: nil)
        harness.model.tick(at: base + 106)
        XCTAssertTrue(harness.model.petState.isSleeping, "61s after the latest input exceeds a 60s nap timeout")
    }

    @Test
    func testHiddenPetDoesNotRoam() {
        let harness = makeHarness(saved: {
            var settings = PokekuteSettings()
            settings.roamEnabled = true
            settings.roamInterval = .thirtySeconds
            settings.idleFlourishes = false
            return settings
        }(), screens: [TestScreens.notchedBuiltIn(), TestScreens.externalPlain()])
        harness.model.start()
        defer { harness.model.stop() }
        let base = ProcessInfo.processInfo.systemUptime + 0.5
        harness.model.toggleVisibility()
        XCTAssertFalse(harness.model.isPetVisible)

        harness.model.tick(at: base + 120)
        XCTAssertFalse(harness.model.isTravelling)
        XCTAssertEqual(harness.model.settings.perch, .islandLeading)
    }

    @Test
    func testRoamingMovesToTheNextPerchWhenVisibleAndAwake() {
        let harness = makeHarness(saved: {
            var settings = PokekuteSettings()
            settings.roamEnabled = true
            settings.roamInterval = .thirtySeconds
            settings.idleFlourishes = false
            settings.napTimeout = .never
            return settings
        }())
        harness.model.start()
        defer { harness.model.stop() }
        let base = ProcessInfo.processInfo.systemUptime + 0.5
        harness.model.tick(at: base + 120)
        XCTAssertEqual(harness.model.settings.perch, .islandLeading.next)
        XCTAssertTrue(harness.model.isTravelling)
    }

    @Test
    func testTravelDownTheRightEdgeShowsTheRunnerTurnedDownward() throws {
        let overlay = OverlayController()
        let screen = TestScreens.notchedBuiltIn()
        let harness = makeHarness(saved: {
            var settings = PokekuteSettings()
            settings.displayID = screen.id
            return settings
        }(), screens: [screen], overlay: overlay)
        harness.model.start()
        defer { harness.model.stop() }
        let size = PetSize.medium.points
        let start = ScenePlanner.plan(screen: screen, perch: .islandLeading, petSize: size).petFrame.origin
        let destination = ScenePlanner.plan(screen: screen, perch: .cornerTrailing, petSize: size)
        let plan = try #require(TravelPlan(from: start, to: destination))

        let startedAt = ProcessInfo.processInfo.systemUptime
        harness.model.selectPerch(.cornerTrailing)
        harness.model.tick(at: startedAt + plan.duration * 0.95)
        XCTAssertTrue(harness.model.isTravelling)

        let image = try #require(overlay.petView.image)
        let bytes = Array((try #require(image.dataProvider?.data)) as Data)
        let character = PikachuArt.character
        let walk = character.resolvedClip(for: .walk)
        let turnedDown = walk.frameIndices.map {
            PixelRenderer.rgbaBytes(for: character.frames[$0], palette: character.palette, orientation: .down(onRightEdge: true))
        }
        XCTAssertTrue(turnedDown.contains(bytes), "Down the right edge should show a clockwise-turned walk frame")
        let upright = walk.frameIndices.map {
            PixelRenderer.rgbaBytes(for: character.frames[$0], palette: character.palette)
        }
        XCTAssertFalse(upright.contains(bytes), "The runner must not stay upright while descending")
    }

    // MARK: - Free drag

    @Test
    func testDraggingCancelsTravelPinsThePetAndHidesTheSimulatedPill() {
        let overlay = OverlayController()
        let screen = TestScreens.externalPlain()
        let harness = makeHarness(saved: {
            var settings = PokekuteSettings()
            settings.displayID = screen.id
            return settings
        }(), screens: [screen], overlay: overlay)
        harness.model.start()
        defer { harness.model.stop() }

        let size = PetSize.medium.points
        let startOrigin = ScenePlanner.plan(screen: screen, perch: .islandLeading, petSize: size).petFrame.origin
        XCTAssertTrue(overlay.pillPanel.isVisible, "Simulated island pill appears on a plain display")

        // A click that never moves keeps the pet attached to its perch.
        overlay.petView.onDragBegan?()
        XCTAssertTrue(harness.model.isPetDragging)
        XCTAssertFalse(harness.model.isPetAtFreePosition)
        overlay.petView.onDragEnded?()
        XCTAssertFalse(harness.model.isPetDragging)
        XCTAssertFalse(harness.model.isPetAtFreePosition)
        XCTAssertEqual(overlay.petPanel.frame.origin, startOrigin)

        harness.model.selectPerch(.cornerTrailing)
        XCTAssertTrue(harness.model.isTravelling)
        XCTAssertTrue(overlay.pillPanel.isVisible, "Travel shows the pill so the pet can pass behind it")

        overlay.petView.onDragBegan?()
        XCTAssertFalse(harness.model.isTravelling, "Grabbing a travelling pet stops it")
        XCTAssertTrue(harness.model.isPetDragging)
        XCTAssertTrue(harness.model.isPetAtFreePosition)
        XCTAssertFalse(overlay.pillPanel.isVisible, "A freely dragged pet leaves the simulated island")

        let target = CGPoint(x: screen.frame.midX - size / 2, y: screen.frame.midY - size / 2)
        overlay.petView.onDragMoved?(target)
        XCTAssertEqual(overlay.petPanel.frame, CGRect(origin: target, size: CGSize(width: size, height: size)))
        overlay.petView.onDragEnded?()
        XCTAssertFalse(harness.model.isPetDragging)
        XCTAssertTrue(harness.model.isPetAtFreePosition)

        harness.model.tick(at: ProcessInfo.processInfo.systemUptime + 0.2)
        XCTAssertFalse(harness.model.isTravelling)
        XCTAssertEqual(overlay.petPanel.frame.origin, target, "The pet stays where it was dropped")
    }

    @Test
    func testDraggingClampsToTheScreenAndCanCrossDisplays() {
        let overlay = OverlayController()
        let primary = TestScreens.notchedBuiltIn()
        let external = TestScreens.externalPlain()
        let harness = makeHarness(saved: {
            var settings = PokekuteSettings()
            settings.displayID = primary.id
            return settings
        }(), screens: [primary, external], overlay: overlay)
        harness.model.start()
        defer { harness.model.stop() }

        let size = PetSize.medium.points
        harness.model.beginPetDrag()
        harness.model.dragPet(to: CGPoint(x: -10_000, y: -10_000))
        XCTAssertEqual(overlay.petPanel.frame.origin, CGPoint(x: primary.frame.minX, y: primary.frame.minY))
        harness.model.dragPet(to: CGPoint(x: 10_000, y: 10_000))
        XCTAssertEqual(
            overlay.petPanel.frame.origin,
            CGPoint(x: primary.frame.maxX - size, y: primary.frame.maxY - size)
        )

        let externalOrigin = CGPoint(x: external.frame.midX - size / 2, y: external.frame.midY - size / 2)
        harness.model.dragPet(to: externalOrigin)
        XCTAssertEqual(harness.model.activeScreenID, external.id, "Dragging onto another display follows the pet")
        XCTAssertEqual(overlay.petPanel.frame.origin, externalOrigin)

        // Clamping now uses the display under the pet, not the original one.
        harness.model.dragPet(to: CGPoint(x: external.frame.minX - 500, y: external.frame.midY))
        XCTAssertEqual(harness.model.activeScreenID, external.id)
        XCTAssertEqual(overlay.petPanel.frame.origin.x, external.frame.minX)
        harness.model.endPetDrag()
    }

    @Test
    func testNextMoveRunsFromTheFreePositionAndRoamingWaitsForTheDragToEnd() {
        let overlay = OverlayController()
        let screen = TestScreens.notchedBuiltIn()
        let harness = makeHarness(saved: {
            var settings = PokekuteSettings()
            settings.roamEnabled = true
            settings.roamInterval = .thirtySeconds
            settings.idleFlourishes = false
            settings.napTimeout = .never
            return settings
        }(), screens: [screen], overlay: overlay)
        harness.model.start()
        defer { harness.model.stop() }
        let base = ProcessInfo.processInfo.systemUptime + 0.5
        harness.model.tick(at: base)

        harness.model.beginPetDrag()
        let free = CGPoint(x: 300, y: 400)
        harness.model.dragPet(to: free)
        harness.model.endPetDrag()
        XCTAssertEqual(overlay.petPanel.frame.origin, free)

        // Roaming is disabled while a drag is active, however overdue the timer is.
        harness.model.beginPetDrag()
        harness.model.tick(at: base + 120)
        XCTAssertFalse(harness.model.isTravelling)
        XCTAssertEqual(overlay.petPanel.frame.origin, free)
        harness.model.endPetDrag()

        // The roam countdown restarts after the drag, then travels from the free spot.
        harness.model.tick(at: base + 121)
        XCTAssertFalse(harness.model.isTravelling)
        harness.model.tick(at: base + 152)
        XCTAssertTrue(harness.model.isTravelling)
        XCTAssertFalse(harness.model.isPetAtFreePosition)
        XCTAssertEqual(harness.model.settings.perch, Perch.islandLeading.next)
        XCTAssertEqual(overlay.petPanel.frame.origin, free, "Travel starts at the dropped position")

        harness.model.tick(at: base + 200)
        XCTAssertFalse(harness.model.isTravelling)
        let destination = ScenePlanner.plan(
            screen: screen, perch: .islandTrailing, petSize: PetSize.medium.points
        ).petFrame.origin
        XCTAssertEqual(overlay.petPanel.frame.origin, destination)
    }

    @Test
    func testSimulatedPillReturnsDuringTravelAfterAFreeDrag() {
        let overlay = OverlayController()
        let screen = TestScreens.externalPlain()
        let harness = makeHarness(saved: {
            var settings = PokekuteSettings()
            settings.displayID = screen.id
            return settings
        }(), screens: [screen], overlay: overlay)
        harness.model.start()
        defer { harness.model.stop() }

        let size = PetSize.medium.points
        harness.model.beginPetDrag()
        harness.model.dragPet(to: CGPoint(x: screen.frame.midX, y: screen.frame.midY))
        harness.model.endPetDrag()
        XCTAssertFalse(harness.model.isTravelling)
        XCTAssertTrue(harness.model.isPetAtFreePosition)
        XCTAssertFalse(overlay.pillPanel.isVisible)

        harness.model.selectPerch(.cornerTrailing)
        XCTAssertTrue(harness.model.isTravelling)
        XCTAssertFalse(harness.model.isPetAtFreePosition)
        XCTAssertTrue(overlay.pillPanel.isVisible, "The simulated pill returns while running to the next perch")

        harness.model.tick(at: ProcessInfo.processInfo.systemUptime + 10)
        XCTAssertFalse(harness.model.isTravelling)
        XCTAssertFalse(overlay.pillPanel.isVisible, "Corner perches do not show the simulated island")
        let destination = ScenePlanner.plan(screen: screen, perch: .cornerTrailing, petSize: size).petFrame
        XCTAssertEqual(overlay.petPanel.frame, destination)
    }

    @Test
    func testSizeAndScreenChangesClearTheFreePositionAndSnap() {
        let overlay = OverlayController()
        let screen = TestScreens.notchedBuiltIn()
        let external = TestScreens.externalPlain()
        let harness = makeHarness(screens: [screen], overlay: overlay)
        harness.model.start()
        defer { harness.model.stop() }

        harness.model.beginPetDrag()
        harness.model.dragPet(to: CGPoint(x: 123, y: 234))
        harness.model.endPetDrag()
        XCTAssertTrue(harness.model.isPetAtFreePosition)

        harness.model.updateSettings { $0.size = .large }
        XCTAssertFalse(harness.model.isPetAtFreePosition)
        XCTAssertFalse(harness.model.isTravelling)
        let resized = ScenePlanner.plan(screen: screen, perch: .islandLeading, petSize: PetSize.large.points).petFrame
        XCTAssertEqual(overlay.petPanel.frame, resized)

        harness.model.beginPetDrag()
        harness.model.dragPet(to: CGPoint(x: 50, y: 50))
        harness.model.endPetDrag()
        XCTAssertTrue(harness.model.isPetAtFreePosition)

        harness.screens.value = [external]
        harness.model.handleScreensChanged()
        XCTAssertFalse(harness.model.isPetAtFreePosition)
        XCTAssertEqual(harness.model.activeScreenID, external.id)
        let replanned = ScenePlanner.plan(screen: external, perch: .islandLeading, petSize: PetSize.large.points).petFrame
        XCTAssertEqual(overlay.petPanel.frame, replanned)
    }

    // MARK: - Displays

    @Test
    func testDisconnectingPreferredDisplayFallsBackToAutomaticAndReplans() {
        var saved = PokekuteSettings()
        saved.displayID = 2
        let overlay = OverlayController()
        let harness = makeHarness(saved: saved, screens: [TestScreens.notchedBuiltIn(), TestScreens.externalPlain()], overlay: overlay)
        harness.model.start()
        defer { harness.model.stop() }

        XCTAssertEqual(harness.model.activeScreenID, 2)
        XCTAssertTrue(overlay.pillPanel.isVisible)
        XCTAssertTrue(overlay.petPanel.isVisible)

        harness.screens.value = [TestScreens.notchedBuiltIn()]
        harness.model.handleScreensChanged()

        XCTAssertNil(harness.model.settings.displayID)
        XCTAssertNil(harness.settingsStore.load().displayID)
        XCTAssertEqual(harness.model.activeScreenID, 1)
        let expected = ScenePlanner.plan(screen: TestScreens.notchedBuiltIn(), perch: .islandLeading, petSize: PetSize.medium.points).petFrame
        XCTAssertEqual(overlay.petPanel.frame, expected)
        XCTAssertFalse(overlay.pillPanel.isVisible)
    }

    // MARK: - Image import

    @Test
    func testImportingImageWritesSelectableBundlesWithoutOverwriting() throws {
        let root = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let charactersDirectory = root.appendingPathComponent("Characters", isDirectory: true)
        let imageURL = root.appendingPathComponent("Spark Fox.png")
        try writeOpaquePNG(to: imageURL, width: 16, height: 12) { x, y in
            if (4..<12).contains(x) && (2..<10).contains(y) { return (230, 120, 30, 255) }
            return (150, 220, 160, 255)
        }
        let harness = makeHarness(customDirectory: charactersDirectory)
        harness.model.start()
        defer { harness.model.stop() }

        let imported = try #require(harness.model.importCharacter(fromImageAt: imageURL))
        XCTAssertNil(harness.model.characterImportError)
        XCTAssertEqual(imported.id, "spark-fox")
        XCTAssertEqual(imported.name, "Spark Fox")
        XCTAssertEqual(imported.width, 48)
        XCTAssertEqual(imported.palette.count, 2, "The plain green border background is removed")
        XCTAssertEqual(imported.palette[1], PixelColor(r: 230, g: 120, b: 30))
        XCTAssertEqual(imported.clips[.idle]?.frameIndices.count, 2)

        XCTAssertEqual(harness.model.activeCharacterID, "spark-fox")
        XCTAssertEqual(harness.model.settings.characterID, "spark-fox")
        XCTAssertEqual(harness.settingsStore.load().characterID, "spark-fox")
        XCTAssertEqual(harness.model.characters.map(\.id), ["pikachu", "spark-fox"])

        let manifestURL = charactersDirectory.appendingPathComponent("spark-fox.pokechar/character.json")
        let stored = try CharacterJSONLoader.load(from: manifestURL)
        XCTAssertEqual(stored.id, imported.id)
        XCTAssertEqual(stored.name, imported.name)
        XCTAssertEqual(stored.palette, imported.palette)
        XCTAssertEqual(stored.frames, imported.frames)
        XCTAssertEqual(stored.clips, imported.clips)

        let second = try #require(harness.model.importCharacter(fromImageAt: imageURL))
        XCTAssertEqual(second.id, "spark-fox-2", "Importing the same file again must not overwrite the first")
        XCTAssertEqual(Set(harness.model.characters.map(\.id)), ["pikachu", "spark-fox", "spark-fox-2"])
        XCTAssertEqual(harness.model.activeCharacterID, "spark-fox-2")
        let firstAfterSecondImport = try CharacterJSONLoader.load(from: manifestURL)
        XCTAssertEqual(firstAfterSecondImport.id, "spark-fox", "The first bundle is untouched by the second import")
        let secondManifestURL = charactersDirectory.appendingPathComponent("spark-fox-2.pokechar/character.json")
        let storedSecond = try CharacterJSONLoader.load(from: secondManifestURL)
        XCTAssertEqual(storedSecond.id, "spark-fox-2")
        XCTAssertEqual(storedSecond.name, "Spark Fox")
        XCTAssertEqual(storedSecond.palette, imported.palette)
        XCTAssertEqual(storedSecond.frames, imported.frames)
        XCTAssertEqual(storedSecond.clips, imported.clips)
    }

    @Test
    func testImportingImageKeepsTopAndBottomOrientation() throws {
        let root = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let imageURL = root.appendingPathComponent("Split.png")
        // Top half red, bottom half blue, sides transparent. The importer must not flip it.
        try writeOpaquePNG(to: imageURL, width: 10, height: 10) { x, y in
            guard (2..<8).contains(x) else { return (0, 0, 0, 0) }
            return y < 5 ? (220, 40, 30, 255) : (30, 60, 220, 255)
        }
        let harness = makeHarness(customDirectory: root.appendingPathComponent("Characters", isDirectory: true))
        harness.model.start()
        defer { harness.model.stop() }

        let imported = try #require(harness.model.importCharacter(fromImageAt: imageURL))
        let frame = imported.frames[0]
        let topColor = imported.palette[Int(frame.index(x: 24, y: 5))]
        let bottomColor = imported.palette[Int(frame.index(x: 24, y: 42))]
        XCTAssertGreaterThan(Int(topColor.r), Int(topColor.b), "Red pixels belong at the top, got \(topColor)")
        XCTAssertGreaterThan(Int(bottomColor.b), Int(bottomColor.r), "Blue pixels belong at the bottom, got \(bottomColor)")
        XCTAssertEqual(topColor, PixelColor(r: 220, g: 40, b: 30))
        XCTAssertEqual(bottomColor, PixelColor(r: 30, g: 60, b: 220))
    }

    @Test
    func testImportingAnUnreadableImageLeavesTheLibraryAlone() throws {
        let root = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let charactersDirectory = root.appendingPathComponent("Characters", isDirectory: true)
        let bogusURL = root.appendingPathComponent("not-an-image.png")
        try Data("definitely not a PNG".utf8).write(to: bogusURL)
        let harness = makeHarness(customDirectory: charactersDirectory)
        harness.model.start()
        defer { harness.model.stop() }

        XCTAssertNil(harness.model.importCharacter(fromImageAt: bogusURL))
        XCTAssertNotNil(harness.model.characterImportError)
        XCTAssertEqual(harness.model.activeCharacterID, "pikachu")
        XCTAssertEqual(harness.model.characters.map(\.id), ["pikachu"])
        let entries = (try? FileManager.default.contentsOfDirectory(atPath: charactersDirectory.path)) ?? []
        XCTAssertTrue(entries.isEmpty, "A failed import must not leave a partial .pokechar bundle")
    }

    @Test
    func testImportingWithoutACustomCharactersFolderReportsAnError() throws {
        let root = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let imageURL = root.appendingPathComponent("Pet.png")
        try writeOpaquePNG(to: imageURL, width: 8, height: 8) { _, _ in (200, 60, 80, 255) }
        let harness = makeHarness(customDirectory: nil)

        XCTAssertNil(harness.model.importCharacter(fromImageAt: imageURL))
        XCTAssertEqual(
            harness.model.characterImportError,
            CharacterImageFileError.unavailableCharactersFolder.errorDescription
        )
        XCTAssertEqual(harness.model.activeCharacterID, "pikachu")
    }

    // MARK: - Characters and launch at login

    @Test
    func testSelectingCustomCharacterPersistsAndKeepsNapState() throws {
        let harness = makeHarness(customDirectory: examplesCharactersDirectory())
        harness.model.start()
        defer { harness.model.stop() }
        let base = ProcessInfo.processInfo.systemUptime + 0.5

        XCTAssertEqual(harness.model.characters.map(\.id), ["pikachu", "ember"])
        harness.model.selectCharacter("ember")
        XCTAssertEqual(harness.model.activeCharacterID, "ember")
        XCTAssertEqual(harness.settingsStore.load().characterID, "ember")

        harness.model.toggleNap()
        harness.model.tick(at: base)
        XCTAssertTrue(harness.model.petState.isSleeping)

        harness.model.selectCharacter("pikachu")
        XCTAssertEqual(harness.model.activeCharacterID, "pikachu")
        harness.model.tick(at: base + 0.033)
        XCTAssertTrue(harness.model.petState.isSleeping, "Switching characters should preserve a nap")
    }

    @Test
    func testSelectingUnknownCharacterFallsBackToPikachu() {
        let harness = makeHarness()
        harness.model.start()
        defer { harness.model.stop() }
        harness.model.selectCharacter("does-not-exist")
        XCTAssertEqual(harness.model.activeCharacterID, "pikachu")
        XCTAssertEqual(harness.settingsStore.load().characterID, "pikachu")
    }

    @Test
    func testLaunchAtLoginFailureRevertsPreferenceAndReportsTheError() {
        let harness = makeHarness()
        harness.model.start()
        defer { harness.model.stop() }
        harness.login.failure = LoginItemError.registrationFailed("not allowed")

        harness.model.updateSettings { $0.launchAtLogin = true }

        XCTAssertFalse(harness.model.settings.launchAtLogin)
        XCTAssertFalse(harness.settingsStore.load().launchAtLogin)
        XCTAssertEqual(harness.model.loginItemError, LoginItemError.registrationFailed("not allowed").errorDescription)
        XCTAssertEqual(harness.login.requests, [true])
    }

    @Test
    func testLaunchAtLoginThatDoesNotTakeEffectIsReverted() {
        let harness = makeHarness()
        harness.model.start()
        defer { harness.model.stop() }
        harness.login.ignoresEnableRequest = true

        harness.model.updateSettings { $0.launchAtLogin = true }

        XCTAssertFalse(harness.model.settings.launchAtLogin)
        XCTAssertFalse(harness.settingsStore.load().launchAtLogin)
        XCTAssertEqual(harness.model.loginItemError, LoginItemError.notRegistered.errorDescription)
    }

    @Test
    func testLaunchAtLoginSuccessPersistsAndClearsErrors() {
        let harness = makeHarness()
        harness.model.start()
        defer { harness.model.stop() }
        harness.model.updateSettings { $0.launchAtLogin = true }

        XCTAssertTrue(harness.model.settings.launchAtLogin)
        XCTAssertTrue(harness.settingsStore.load().launchAtLogin)
        XCTAssertTrue(harness.login.isEnabled)
        XCTAssertNil(harness.model.loginItemError)

        harness.model.updateSettings { $0.launchAtLogin = false }
        XCTAssertFalse(harness.model.settings.launchAtLogin)
        XCTAssertFalse(harness.login.isEnabled)
        XCTAssertEqual(harness.login.requests, [true, false])
    }
}
