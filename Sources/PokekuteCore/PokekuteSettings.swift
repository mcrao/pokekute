import Foundation

/// Every user-facing preference. Decoding is deliberately lossy per field so a stale or corrupt
/// value can never stop the app from launching.
public struct PokekuteSettings: Codable, Equatable, Sendable {
    public var characterID: String
    public var perch: Perch
    /// `nil` means automatic display selection.
    public var displayID: UInt32?
    public var size: PetSize
    public var reactToActivity: Bool
    public var sensitivity: ReactionSensitivity
    public var napTimeout: NapTimeout
    public var idleFlourishes: Bool
    public var roamEnabled: Bool
    public var roamInterval: RoamInterval
    public var showOverFullScreen: Bool
    public var launchAtLogin: Bool
    /// Preferred stretch for the break reminder; starting a timer uses this unless another is chosen.
    public var breakReminderInterval: BreakReminderInterval

    public init(
        characterID: String = CharacterLibrary.builtInID,
        perch: Perch = .islandLeading,
        displayID: UInt32? = nil,
        size: PetSize = .medium,
        reactToActivity: Bool = true,
        sensitivity: ReactionSensitivity = .balanced,
        napTimeout: NapTimeout = .threeMinutes,
        idleFlourishes: Bool = true,
        roamEnabled: Bool = true,
        roamInterval: RoamInterval = .ninetySeconds,
        showOverFullScreen: Bool = false,
        launchAtLogin: Bool = false,
        breakReminderInterval: BreakReminderInterval = .thirtyMinutes
    ) {
        self.characterID = characterID
        self.perch = perch
        self.displayID = displayID
        self.size = size
        self.reactToActivity = reactToActivity
        self.sensitivity = sensitivity
        self.napTimeout = napTimeout
        self.idleFlourishes = idleFlourishes
        self.roamEnabled = roamEnabled
        self.roamInterval = roamInterval
        self.showOverFullScreen = showOverFullScreen
        self.launchAtLogin = launchAtLogin
        self.breakReminderInterval = breakReminderInterval
    }

    private enum CodingKeys: String, CodingKey {
        case characterID, perch, displayID, size, reactToActivity, sensitivity
        case napTimeout, idleFlourishes, roamEnabled, roamInterval, showOverFullScreen, launchAtLogin
        case breakReminderInterval
    }

    public init(from decoder: Decoder) throws {
        let defaults = PokekuteSettings()
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let storedCharacterID: String? = (try? container.decodeIfPresent(String.self, forKey: .characterID)) ?? nil
        if let storedCharacterID, Character.isValidID(storedCharacterID) {
            characterID = storedCharacterID
        } else {
            characterID = defaults.characterID
        }
        perch = (try? container.decodeIfPresent(Perch.self, forKey: .perch)) ?? defaults.perch
        displayID = (try? container.decodeIfPresent(UInt32.self, forKey: .displayID)) ?? nil
        size = (try? container.decodeIfPresent(PetSize.self, forKey: .size)) ?? defaults.size
        reactToActivity = (try? container.decodeIfPresent(Bool.self, forKey: .reactToActivity)) ?? defaults.reactToActivity
        sensitivity = (try? container.decodeIfPresent(ReactionSensitivity.self, forKey: .sensitivity)) ?? defaults.sensitivity
        let storedNapTimeout: Int? = (try? container.decodeIfPresent(Int.self, forKey: .napTimeout)) ?? nil
        napTimeout = storedNapTimeout.map { NapTimeout.clamped(seconds: $0) } ?? defaults.napTimeout
        idleFlourishes = (try? container.decodeIfPresent(Bool.self, forKey: .idleFlourishes)) ?? defaults.idleFlourishes
        roamEnabled = (try? container.decodeIfPresent(Bool.self, forKey: .roamEnabled)) ?? defaults.roamEnabled
        let storedRoamInterval: Int? = (try? container.decodeIfPresent(Int.self, forKey: .roamInterval)) ?? nil
        roamInterval = storedRoamInterval.map { RoamInterval.clamped(seconds: $0) } ?? defaults.roamInterval
        showOverFullScreen = (try? container.decodeIfPresent(Bool.self, forKey: .showOverFullScreen)) ?? defaults.showOverFullScreen
        launchAtLogin = (try? container.decodeIfPresent(Bool.self, forKey: .launchAtLogin)) ?? defaults.launchAtLogin
        let storedBreakMinutes: Int? = (try? container.decodeIfPresent(Int.self, forKey: .breakReminderInterval)) ?? nil
        breakReminderInterval = storedBreakMinutes.map { BreakReminderInterval.clamped(minutes: $0) } ?? defaults.breakReminderInterval
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(characterID, forKey: .characterID)
        try container.encode(perch, forKey: .perch)
        try container.encodeIfPresent(displayID, forKey: .displayID)
        try container.encode(size, forKey: .size)
        try container.encode(reactToActivity, forKey: .reactToActivity)
        try container.encode(sensitivity, forKey: .sensitivity)
        try container.encode(napTimeout, forKey: .napTimeout)
        try container.encode(idleFlourishes, forKey: .idleFlourishes)
        try container.encode(roamEnabled, forKey: .roamEnabled)
        try container.encode(roamInterval, forKey: .roamInterval)
        try container.encode(showOverFullScreen, forKey: .showOverFullScreen)
        try container.encode(launchAtLogin, forKey: .launchAtLogin)
        try container.encode(breakReminderInterval, forKey: .breakReminderInterval)
    }

    public var behaviorConfig: BehaviorConfig {
        BehaviorConfig(
            sensitivity: sensitivity,
            napAfter: napTimeout.seconds,
            idleFlourishes: idleFlourishes
        )
    }
}
