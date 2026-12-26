import AppKit
import Foundation
import PokekuteCore
import Testing
@testable import Pokekute

@MainActor
@Suite struct AppModelTests {
    private struct Harness {
        let store: InMemoryKeyValueStore
        let settingsStore: SettingsStore
        let probe: FakeActivityProbe
        let login: FakeLoginItemController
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
        overlay: OverlayController? = nil
    ) -> Harness {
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
            overlay: overlay,
            screensProvider: { screenBox.value }
        )
        return Harness(store: store, settingsStore: settingsStore, probe: probe, login: login, screens: screenBox, model: model)
    }

    private func examplesCharactersDirectory() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Examples/Characters", isDirectory: true)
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

        let startOrigin = ScenePlanner.plan(screen: screen, perch: .islandLeading, petSize: 96).petFrame.origin
        XCTAssertEqual(overlay.petPanel.frame.origin, startOrigin)
        XCTAssertTrue(overlay.pillPanel.isVisible, "Simulated island pill appears on a display without a notch")

        harness.model.selectPerch(.cornerTrailing)
        XCTAssertTrue(harness.model.isTravelling)
        XCTAssertEqual(harness.model.settings.perch, .cornerTrailing)
        XCTAssertEqual(harness.settingsStore.load().perch, .cornerTrailing)

        harness.model.tick(at: ProcessInfo.processInfo.systemUptime + 10)
        let destination = ScenePlanner.plan(screen: screen, perch: .cornerTrailing, petSize: 96).petFrame.origin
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
        let expected = ScenePlanner.plan(screen: screen, perch: .islandLeading, petSize: 144).petFrame
        XCTAssertEqual(overlay.petPanel.frame, expected)
        XCTAssertTrue(overlay.petPanel.isVisible)
        XCTAssertFalse(overlay.pillPanel.isVisible, "A hardware notch needs no simulated pill")
    }

    // MARK: - Activity and behaviour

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
        let expected = ScenePlanner.plan(screen: TestScreens.notchedBuiltIn(), perch: .islandLeading, petSize: 96).petFrame
        XCTAssertEqual(overlay.petPanel.frame, expected)
        XCTAssertFalse(overlay.pillPanel.isVisible)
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
