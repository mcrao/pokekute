import Foundation
import Testing
@testable import PokekuteCore

@Suite struct SettingsTests {
    private func decode(_ object: [String: Any]) throws -> PokekuteSettings {
        try JSONDecoder().decode(PokekuteSettings.self, from: try Fixtures.jsonData(object))
    }

    // MARK: - Defaults

    @Test
    func testDefaultsMatchTheDocumentedProductDefaults() {
        let settings = PokekuteSettings()
        XCTAssertEqual(settings.characterID, "pikachu")
        XCTAssertEqual(settings.perch, .islandLeading)
        XCTAssertNil(settings.displayID)
        XCTAssertEqual(settings.size, .medium)
        XCTAssertTrue(settings.reactToActivity)
        XCTAssertEqual(settings.sensitivity, .balanced)
        XCTAssertEqual(settings.napTimeout, .threeMinutes)
        XCTAssertEqual(settings.napTimeout.seconds, 180)
        XCTAssertTrue(settings.idleFlourishes)
        XCTAssertTrue(settings.roamEnabled)
        XCTAssertEqual(settings.roamInterval, .ninetySeconds)
        XCTAssertEqual(settings.roamInterval.seconds, 90)
        XCTAssertFalse(settings.showOverFullScreen)
        XCTAssertFalse(settings.launchAtLogin)
        XCTAssertEqual(settings.breakReminderInterval, .thirtyMinutes)
    }

    @Test
    func testBehaviorConfigFollowsSettings() {
        let settings = PokekuteSettings(
            sensitivity: .energetic, napTimeout: .fiveMinutes, idleFlourishes: false
        )
        let config = settings.behaviorConfig
        XCTAssertEqual(config.sensitivity, .energetic)
        XCTAssertEqual(config.napAfter, 300)
        XCTAssertFalse(config.idleFlourishes)
        XCTAssertEqual(config.frenzyThreshold, 5)
        XCTAssertEqual(config.calmThreshold, 3)

        let never = PokekuteSettings(napTimeout: .never).behaviorConfig
        XCTAssertEqual(never.napAfter, 0)
        XCTAssertEqual(never.frenzyThreshold, 8)
        XCTAssertEqual(never.calmThreshold, 4)
    }

    @Test
    func testPetSizePointsAndSettingTitlesArePopulated() {
        XCTAssertEqual(PetSize.small.points, 48)
        XCTAssertEqual(PetSize.medium.points, 72)
        XCTAssertEqual(PetSize.large.points, 96)
        XCTAssertTrue(PetSize.allCases.allSatisfy { !$0.title.isEmpty })
        XCTAssertTrue(NapTimeout.allCases.allSatisfy { !$0.title.isEmpty })
        XCTAssertTrue(RoamInterval.allCases.allSatisfy { !$0.title.isEmpty })
        XCTAssertTrue(BreakReminderInterval.allCases.allSatisfy { !$0.title.isEmpty })
    }

    @Test
    func testSettingEnumsHaveUniqueRawValues() {
        XCTAssertEqual(Set(NapTimeout.allCases.map(\.rawValue)).count, NapTimeout.allCases.count)
        XCTAssertEqual(Set(RoamInterval.allCases.map(\.rawValue)).count, RoamInterval.allCases.count)
        XCTAssertEqual(Set(BreakReminderInterval.allCases.map(\.rawValue)).count, BreakReminderInterval.allCases.count)
        XCTAssertEqual(ReactionSensitivity.allCases.count, 3)
    }

    // MARK: - Codable

    @Test
    func testRoundTripPreservesEveryField() throws {
        let custom = PokekuteSettings(
            characterID: "ember",
            perch: .cornerTrailing,
            displayID: 2,
            size: .large,
            reactToActivity: false,
            sensitivity: .energetic,
            napTimeout: .fiveMinutes,
            idleFlourishes: false,
            roamEnabled: false,
            roamInterval: .threeMinutes,
            showOverFullScreen: true,
            launchAtLogin: true,
            breakReminderInterval: .fortyFiveMinutes
        )
        let data = try JSONEncoder().encode(custom)
        let decoded = try JSONDecoder().decode(PokekuteSettings.self, from: data)
        XCTAssertEqual(decoded, custom)
        XCTAssertEqual(decoded.breakReminderInterval, .fortyFiveMinutes)
    }

    @Test
    func testMissingKeysDecodeToDefaultsWhilePresentKeysAreKept() throws {
        let settings = try decode(["size": "large", "roamEnabled": false, "displayID": 7])
        let defaults = PokekuteSettings()
        XCTAssertEqual(settings.size, .large)
        XCTAssertFalse(settings.roamEnabled)
        XCTAssertEqual(settings.displayID, 7)
        XCTAssertEqual(settings.characterID, defaults.characterID)
        XCTAssertEqual(settings.perch, defaults.perch)
        XCTAssertEqual(settings.reactToActivity, defaults.reactToActivity)
        XCTAssertEqual(settings.sensitivity, defaults.sensitivity)
        XCTAssertEqual(settings.napTimeout, defaults.napTimeout)
        XCTAssertEqual(settings.idleFlourishes, defaults.idleFlourishes)
        XCTAssertEqual(settings.roamInterval, defaults.roamInterval)
        XCTAssertEqual(settings.showOverFullScreen, defaults.showOverFullScreen)
        XCTAssertEqual(settings.launchAtLogin, defaults.launchAtLogin)
        XCTAssertEqual(settings.breakReminderInterval, defaults.breakReminderInterval)
    }

    @Test
    func testEmptyAndUnknownKeysDecodeSafely() throws {
        XCTAssertEqual(try decode([:]), PokekuteSettings())
        XCTAssertEqual(try decode(["schemaVersion": 99, "futureKey": ["nested": true]]), PokekuteSettings())
    }

    @Test
    func testUnknownOrMistypedFieldsFallBackToDefaultsPerField() throws {
        let settings = try decode([
            "characterID": "Bad ID",
            "perch": "moon",
            "displayID": -4,
            "size": "giant",
            "reactToActivity": "yes",
            "sensitivity": "turbo",
            "napTimeout": "soon",
            "idleFlourishes": 1,
            "roamEnabled": "no",
            "roamInterval": ["seconds": 30],
            "showOverFullScreen": "true",
            "launchAtLogin": 0,
            "breakReminderInterval": "long",
            "size2": "large",
        ])
        XCTAssertEqual(settings, PokekuteSettings())
    }

    @Test
    func testMissingKeysInsideOneCorruptFieldDoNotAffectOtherValidFields() throws {
        let settings = try decode([
            "perch": "cornerLeading",
            "size": "giant",
            "displayID": 5_000_000_000,
            "napTimeout": 300,
            "roamInterval": "often",
            "launchAtLogin": true,
        ])
        XCTAssertEqual(settings.perch, .cornerLeading)
        XCTAssertEqual(settings.size, .medium)
        XCTAssertNil(settings.displayID)
        XCTAssertEqual(settings.napTimeout, .fiveMinutes)
        XCTAssertEqual(settings.roamInterval, .ninetySeconds)
        XCTAssertTrue(settings.launchAtLogin)
    }

    @Test
    func testCharacterIDMustBeValidAndValidCustomIDsAreKept() throws {
        XCTAssertEqual(try decode(["characterID": "pikachu"]).characterID, "pikachu")
        XCTAssertEqual(try decode(["characterID": "ember"]).characterID, "ember")
        XCTAssertEqual(try decode(["characterID": "mr-mime-2"]).characterID, "mr-mime-2")
        XCTAssertEqual(try decode(["characterID": "Bad ID"]).characterID, "pikachu")
        XCTAssertEqual(try decode(["characterID": ""]).characterID, "pikachu")
        XCTAssertEqual(try decode(["characterID": 42]).characterID, "pikachu")
    }

    @Test
    func testDisplayIDAcceptsOnlyUnsigned32BitNumbers() throws {
        XCTAssertEqual(try decode(["displayID": 0]).displayID, 0)
        XCTAssertEqual(try decode(["displayID": 4_294_967_295]).displayID, 4_294_967_295)
        XCTAssertNil(try decode(["displayID": -1]).displayID)
        XCTAssertNil(try decode(["displayID": 5_000_000_000]).displayID)
        XCTAssertNil(try decode(["displayID": "1"]).displayID)
        XCTAssertNil(try decode(["displayID": NSNull()]).displayID)
    }

    @Test
    func testBreakReminderIntervalOutOfRangeValuesAreClampedAndSnapped() {
        for (raw, expected) in [(-5, BreakReminderInterval.fifteenMinutes), (15, .fifteenMinutes), (30, .thirtyMinutes),
                                (45, .fortyFiveMinutes), (60, .sixtyMinutes), (999, .sixtyMinutes)] {
            XCTAssertEqual(try? decode(["breakReminderInterval": raw]).breakReminderInterval, expected, "decoded \(raw)")
        }
        XCTAssertEqual(try? decode(["breakReminderInterval": 30.5]).breakReminderInterval, .thirtyMinutes,
                       "non-integer numbers fall back to default")
        XCTAssertEqual(try? decode(["breakReminderInterval": "soon"]).breakReminderInterval, .thirtyMinutes)
    }

    @Test
    func testNapTimeoutOutOfRangeValuesAreClampedAndSnapped() {
        let cases: [(Int, NapTimeout)] = [
            (-100, .never), (0, .never), (1, .never), (29, .never), (30, .oneMinute),
            (60, .oneMinute), (100, .oneMinute), (120, .threeMinutes), (179, .threeMinutes),
            (180, .threeMinutes), (181, .threeMinutes), (240, .fiveMinutes), (300, .fiveMinutes),
            (450, .fiveMinutes), (599, .fiveMinutes), (600, .fifteenMinutes), (900, .fifteenMinutes),
            (100_000, .fifteenMinutes),
        ]
        for (raw, expected) in cases {
            XCTAssertEqual(NapTimeout.clamped(seconds: raw), expected, "napTimeout \(raw)")
        }
        // Raw values are exact seconds and round-trip through clamping unchanged.
        for timeout in NapTimeout.allCases {
            XCTAssertEqual(NapTimeout.clamped(seconds: timeout.rawValue), timeout, "\(timeout)")
        }
        // The clamping is also applied while decoding persisted settings.
        for (raw, expected) in [(-100, NapTimeout.never), (30, .oneMinute), (240, .fiveMinutes), (100_000, .fifteenMinutes)] {
            XCTAssertEqual(try? decode(["napTimeout": raw]).napTimeout, expected, "decoded napTimeout \(raw)")
        }
        XCTAssertEqual(try? decode(["napTimeout": 180.5]).napTimeout, .threeMinutes, "non-integer numbers fall back to default")
    }

    @Test
    func testRoamIntervalOutOfRangeValuesAreClampedAndSnapped() {
        let cases: [(Int, RoamInterval)] = [
            (-5, .thirtySeconds), (0, .thirtySeconds), (29, .thirtySeconds), (30, .thirtySeconds),
            (45, .thirtySeconds), (59, .thirtySeconds), (60, .ninetySeconds), (90, .ninetySeconds),
            (134, .ninetySeconds), (135, .threeMinutes), (180, .threeMinutes), (240, .fiveMinutes),
            (300, .fiveMinutes), (301, .fiveMinutes), (99_999, .fiveMinutes),
        ]
        for (raw, expected) in cases {
            XCTAssertEqual(RoamInterval.clamped(seconds: raw), expected, "roamInterval \(raw)")
        }
        for (raw, expected) in [(-5, RoamInterval.thirtySeconds), (60, .ninetySeconds), (240, .fiveMinutes), (99_999, .fiveMinutes)] {
            XCTAssertEqual(try? decode(["roamInterval": raw]).roamInterval, expected, "decoded roamInterval \(raw)")
        }
        XCTAssertEqual(try? decode(["roamInterval": 90.5]).roamInterval, .ninetySeconds, "non-integer numbers fall back to default")
    }

    // MARK: - Store

    @Test
    func testSettingsStoreReturnsDefaultsWhenEmpty() {
        let store = SettingsStore(store: InMemoryKeyValueStore())
        XCTAssertEqual(store.load(), PokekuteSettings())
    }

    @Test
    func testSettingsStorePersistsAndOverwrites() {
        let backing = InMemoryKeyValueStore()
        let store = SettingsStore(store: backing)
        XCTAssertNil(backing.data(forKey: SettingsStore.storageKey))

        let first = PokekuteSettings(characterID: "ember", perch: .cornerLeading, size: .small, roamEnabled: false)
        store.save(first)
        XCTAssertNotNil(backing.data(forKey: SettingsStore.storageKey))
        XCTAssertEqual(store.load(), first)

        let second = PokekuteSettings(displayID: 3, sensitivity: .relaxed, napTimeout: .never, showOverFullScreen: true)
        store.save(second)
        XCTAssertEqual(store.load(), second)

        store.reset()
        XCTAssertNil(backing.data(forKey: SettingsStore.storageKey))
        XCTAssertEqual(store.load(), PokekuteSettings())
    }

    @Test
    func testCorruptStoredPayloadFallsBackToDefaults() {
        let backing = InMemoryKeyValueStore()
        let store = SettingsStore(store: backing)
        for garbage in ["not json", "[]", "\"just a string\"", "42", "null", "{\"size\": 7}"] {
            backing.set(Data(garbage.utf8), forKey: SettingsStore.storageKey)
            XCTAssertEqual(store.load(), PokekuteSettings(), "payload: \(garbage)")
        }
    }

    @Test
    func testPartiallyValidStoredPayloadKeepsValidFields() throws {
        let backing = InMemoryKeyValueStore()
        let store = SettingsStore(store: backing)
        backing.set(try Fixtures.jsonData(["perch": "islandTrailing", "size": "huge", "napTimeout": 42, "launchAtLogin": true]), forKey: SettingsStore.storageKey)
        let loaded = store.load()
        XCTAssertEqual(loaded.perch, .islandTrailing)
        XCTAssertEqual(loaded.size, .medium)
        XCTAssertEqual(loaded.napTimeout, .oneMinute)
        XCTAssertTrue(loaded.launchAtLogin)
    }
}
