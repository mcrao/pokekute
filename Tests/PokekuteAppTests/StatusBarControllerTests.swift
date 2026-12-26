import AppKit
import Foundation
import PokekuteCore
import Testing
@testable import Pokekute

@MainActor
@Suite struct StatusBarControllerTests {
    private final class StubProbe: ActivityProbing {
        func sample() -> ActivitySample { ActivitySample(keyboardAge: nil, mouseClickAge: nil) }
    }

    private final class StubLoginItem: LoginItemControlling {
        var isEnabled = false
        func setEnabled(_ enabled: Bool) throws { isEnabled = enabled }
    }

    private func makeModel(sound: FakeSoundPlayer? = nil) -> AppModel {
        let sound = sound ?? FakeSoundPlayer()
        let settingsStore = SettingsStore(store: InMemoryKeyValueStore())
        let screen = TestScreens.notchedBuiltIn()
        return AppModel(
            settingsStore: settingsStore,
            characterLibrary: CharacterLibrary(customDirectory: nil),
            activityProbe: StubProbe(),
            loginItemController: StubLoginItem(),
            soundPlayer: sound,
            overlay: nil,
            screensProvider: { [screen] }
        )
    }

    @Test
    func testMenuExposesEveryDocumentedActionAndReflectsState() throws {
        _ = NSApplication.shared
        let model = makeModel()
        let controller = StatusBarController(model: model, onOpenSettings: {}, onOpenAbout: {})
        defer { NSStatusBar.system.removeStatusItem(controller.statusItem) }
        model.start()
        defer { model.stop() }

        let menu = try #require(controller.statusItem.menu)
        let titles = menu.items.map(\.title)
        XCTAssertEqual(titles, [
            "Cheer!", "Wink", "Take a Nap", "Move to Next Perch", "",
            "Perch", "Character", "Break Reminder", "",
            "Hide Pokekute", "Settings…", "Launch at Login", "",
            "About Pokekute", "Quit Pokekute",
        ])
        XCTAssertEqual(menu.items.first { $0.title == "Settings…" }?.keyEquivalent, ",")
        XCTAssertEqual(menu.items.first { $0.title == "Quit Pokekute" }?.keyEquivalent, "q")

        let perchMenu = try #require(menu.items.first { $0.title == "Perch" }?.submenu)
        XCTAssertEqual(perchMenu.items.map(\.title), Perch.allCases.map(\.title))
        XCTAssertEqual(perchMenu.items.filter { $0.state == .on }.count, 1)
        XCTAssertEqual(perchMenu.items.first { $0.state == .on }?.title, Perch.islandLeading.title)

        let characterMenu = try #require(menu.items.first { $0.title == "Character" }?.submenu)
        XCTAssertEqual(characterMenu.items.map(\.title), [
            "Pikachu", "",
            "Add Character from Image…", "How to Add Characters…", "",
            "Reveal Characters Folder…", "Reload Characters",
        ])

        let breakMenu = try #require(menu.items.first { $0.title == "Break Reminder" }?.submenu)
        XCTAssertEqual(breakMenu.items.map(\.title), [
            "Start 15-Minute Reminder", "Start 30-Minute Reminder",
            "Start 45-Minute Reminder", "Start 60-Minute Reminder", "",
            "Test Pikachu Sound",
        ])
        XCTAssertEqual(breakMenu.items.filter { $0.state == .on }.map(\.title), ["Start 30-Minute Reminder"])

        let launchLogin = try #require(menu.items.first { $0.title == "Launch at Login" })
        XCTAssertEqual(launchLogin.state, .off)
    }

    @Test
    func testBreakReminderMenuStartsShowsCountdownStopsAndTestsSound() throws {
        _ = NSApplication.shared
        let sound = FakeSoundPlayer()
        let model = makeModel(sound: sound)
        let controller = StatusBarController(model: model, onOpenSettings: {}, onOpenAbout: {})
        defer { NSStatusBar.system.removeStatusItem(controller.statusItem) }
        model.start()
        defer { model.stop() }

        let menu = try #require(controller.statusItem.menu)
        let idleMenu = try #require(menu.items.first { $0.title == "Break Reminder" }?.submenu)
        let start45 = try #require(idleMenu.items.first { $0.title == "Start 45-Minute Reminder" })
        _ = start45.target?.perform(start45.action, with: start45)
        XCTAssertTrue(model.breakReminder.isRunning)
        XCTAssertEqual(model.breakReminder.interval, .fortyFiveMinutes)
        XCTAssertEqual(model.settings.breakReminderInterval, .fortyFiveMinutes)
        XCTAssertEqual(sound.breakReminderPlayCount, 0)

        controller.menuNeedsUpdate(menu)
        let runningMenu = try #require(menu.items.first { $0.title == "Break Reminder" }?.submenu)
        XCTAssertTrue(runningMenu.items.first?.title.hasPrefix("Next break in 45:") ?? false)
        XCTAssertFalse(runningMenu.items.first?.isEnabled ?? true, "The countdown row is informational")
        XCTAssertEqual(runningMenu.items.filter { $0.state == .on }.map(\.title), ["Start 45-Minute Reminder"])
        let testSound = try #require(runningMenu.items.first { $0.title == "Test Pikachu Sound" })
        _ = testSound.target?.perform(testSound.action, with: testSound)
        XCTAssertEqual(sound.breakReminderPlayCount, 1)
        let stop = try #require(runningMenu.items.first { $0.title == "Stop Break Reminder" })
        _ = stop.target?.perform(stop.action, with: stop)
        XCTAssertFalse(model.breakReminder.isRunning)
        XCTAssertEqual(model.breakReminder.phase, .idle)

        controller.menuNeedsUpdate(menu)
        let stoppedMenu = try #require(menu.items.first { $0.title == "Break Reminder" }?.submenu)
        XCTAssertNil(stoppedMenu.items.first { $0.title == "Stop Break Reminder" })
        XCTAssertFalse(stoppedMenu.items.contains { $0.title.hasPrefix("Next break in ") })
    }

    @Test
    func testPerchAndVisibilityActionsUpdateTheModelAndMenu() throws {
        _ = NSApplication.shared
        let model = makeModel()
        let controller = StatusBarController(model: model, onOpenSettings: {}, onOpenAbout: {})
        defer { NSStatusBar.system.removeStatusItem(controller.statusItem) }
        model.start()
        defer { model.stop() }

        let menu = try #require(controller.statusItem.menu)
        let perchMenu = try #require(menu.items.first { $0.title == "Perch" }?.submenu)
        let corner = try #require(perchMenu.items.first { $0.title == Perch.cornerTrailing.title })
        _ = corner.target?.perform(corner.action, with: corner)
        XCTAssertEqual(model.settings.perch, .cornerTrailing)

        let hideItem = try #require(menu.items.first { $0.title == "Hide Pokekute" })
        _ = hideItem.target?.perform(hideItem.action, with: hideItem)
        XCTAssertFalse(model.isPetVisible)

        controller.menuNeedsUpdate(menu)
        XCTAssertNotNil(menu.items.first { $0.title == "Show Pokekute" })
        let rebuiltPerchMenu = try #require(menu.items.first { $0.title == "Perch" }?.submenu)
        XCTAssertEqual(rebuiltPerchMenu.items.first { $0.title == Perch.cornerTrailing.title }?.state, .on)
    }

    @Test
    func testSettingsAndAboutMenuItemsCallTheirHandlers() throws {
        _ = NSApplication.shared
        let model = makeModel()
        var openedSettings = 0
        var openedAbout = 0
        let controller = StatusBarController(
            model: model,
            onOpenSettings: { openedSettings += 1 },
            onOpenAbout: { openedAbout += 1 }
        )
        defer { NSStatusBar.system.removeStatusItem(controller.statusItem) }
        model.start()
        defer { model.stop() }

        let menu = try #require(controller.statusItem.menu)
        let settings = try #require(menu.items.first { $0.title == "Settings…" })
        _ = settings.target?.perform(settings.action, with: settings)
        let about = try #require(menu.items.first { $0.title == "About Pokekute" })
        _ = about.target?.perform(about.action, with: about)
        XCTAssertEqual(openedSettings, 1)
        XCTAssertEqual(openedAbout, 1)
    }
}
