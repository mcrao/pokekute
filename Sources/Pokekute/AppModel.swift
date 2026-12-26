import AppKit
import Combine
import CoreGraphics
import Foundation
import PokekuteCore

/// The app's main-actor coordinator: owns persisted settings, the pet brain, travel state, and
/// pushes frames/geometry to the overlay adapter. All behaviour rules live in `PokekuteCore`.
@MainActor
final class AppModel: NSObject, ObservableObject {
    private struct TravelState {
        let plan: TravelPlan
        let startedAt: TimeInterval
        let destination: Placement
        let screen: ScreenInfo
    }

    @Published private(set) var settings: PokekuteSettings
    @Published private(set) var characters: [Character]
    @Published private(set) var loadIssues: [CharacterLoadIssue]
    @Published private(set) var screens: [ScreenInfo] = []
    @Published private(set) var petState: PetRenderState
    @Published private(set) var isPetVisible = true
    @Published private(set) var loginItemError: String?

    private let settingsStore: SettingsStore
    private let characterLibrary: CharacterLibrary
    private let activityProbe: ActivityProbing
    private let loginItemController: LoginItemControlling
    private let overlay: OverlayController?
    private let screensProvider: () -> [ScreenInfo]

    private var librarySnapshot: CharacterLibrarySnapshot
    private var currentCharacter: Character
    private var brain: PetBrain
    private var activityDetector = ActivityDetector()
    private var roamScheduler = RoamScheduler()
    private var currentPlacement: Placement?
    private var travel: TravelState?
    private var activeScreen: ScreenInfo?
    private var imageCache: [String: [Int: CGImage]] = [:]
    private var timer: Timer?
    private var isStarted = false

    init(
        settingsStore: SettingsStore,
        characterLibrary: CharacterLibrary,
        activityProbe: ActivityProbing,
        loginItemController: LoginItemControlling,
        overlay: OverlayController?,
        screensProvider: @escaping () -> [ScreenInfo]
    ) {
        self.settingsStore = settingsStore
        self.characterLibrary = characterLibrary
        self.activityProbe = activityProbe
        self.loginItemController = loginItemController
        self.overlay = overlay
        self.screensProvider = screensProvider

        var loadedSettings = settingsStore.load()
        let snapshot = characterLibrary.load()
        let resolvedCharacter = Self.resolveCharacter(id: loadedSettings.characterID, in: snapshot)
        if resolvedCharacter.id != loadedSettings.characterID {
            loadedSettings.characterID = resolvedCharacter.id
            settingsStore.save(loadedSettings)
        }
        librarySnapshot = snapshot
        settings = loadedSettings
        characters = snapshot.characters
        loadIssues = snapshot.issues
        currentCharacter = resolvedCharacter
        brain = PetBrain(character: resolvedCharacter, config: loadedSettings.behaviorConfig)
        petState = PetRenderState(
            clip: .idle,
            frameIndex: 0,
            isSleeping: false,
            isFrenzied: false,
            isTyping: false,
            isOneShot: false
        )
        super.init()
    }

    var currentCharacterName: String { currentCharacter.name }

    var charactersDirectoryPath: String {
        characterLibrary.customDirectory?.path ?? ""
    }

    // MARK: - Lifecycle

    func start() {
        guard !isStarted else { return }
        isStarted = true
        overlay?.setCollectionBehavior(showsOverFullScreen: settings.showOverFullScreen)
        screens = screensProvider()
        if !DisplaySelector.isConnected(settings.displayID, screens: screens) {
            settings.displayID = nil
            settingsStore.save(settings)
        }
        activeScreen = DisplaySelector.resolve(screens: screens, preferredID: settings.displayID)
        syncLaunchItemOnLaunch()

        let now = ProcessInfo.processInfo.systemUptime
        currentPlacement = activeScreen.map {
            ScenePlanner.plan(screen: $0, perch: settings.perch, petSize: settings.size.points)
        }
        travel = nil

        let timer = Timer(
            timeInterval: 1.0 / 30.0,
            target: self,
            selector: #selector(handleTick(_:)),
            userInfo: nil,
            repeats: true
        )
        timer.tolerance = 0.004
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        tick(at: now)
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        overlay?.hideAll()
    }

    @objc private func handleTick(_ timer: Timer) {
        tick(at: ProcessInfo.processInfo.systemUptime)
    }

    // MARK: - Tick

    private func tick(at now: TimeInterval) {
        let activity: PetActivity
        if settings.reactToActivity {
            let delta = activityDetector.ingest(activityProbe.sample(), at: now)
            activity = PetActivity(keyPresses: delta.keyPresses, mouseClicks: delta.mouseClicks)
        } else {
            activityDetector.reset()
            activity = .none
        }

        petState = brain.advance(to: now, activity: activity)

        let shouldRoam = roamScheduler.shouldRoam(
            at: now,
            isEnabled: settings.roamEnabled,
            interval: settings.roamInterval.seconds,
            isSleeping: petState.isSleeping,
            isTravelling: travel != nil
        )
        if shouldRoam {
            moveToNextPerch(at: now)
        }

        advanceTravel(at: now)
        render(at: now)
    }

    private func advanceTravel(at now: TimeInterval) {
        guard let active = travel else { return }
        let progress = active.plan.duration > 0 ? (now - active.startedAt) / active.plan.duration : 1
        if progress >= 1 {
            currentPlacement = active.destination
            travel = nil
        }
    }

    private func render(at now: TimeInterval) {
        guard let screen = activeScreen else {
            overlay?.hideAll()
            return
        }

        let frameIndex: Int
        let frame: CGRect
        if let active = travel {
            let elapsed = max(0, now - active.startedAt)
            let resolved = currentCharacter.resolvedClip(for: .walk)
            frameIndex = resolved.frameIndex(at: elapsed).frameIndex
            let progress = active.plan.duration > 0 ? elapsed / active.plan.duration : 1
            let origin = active.plan.origin(at: progress)
            frame = CGRect(origin: origin, size: active.destination.petFrame.size)
        } else {
            frameIndex = petState.frameIndex
            guard let placement = currentPlacement else { return }
            frame = placement.petFrame
        }

        let safeIndex = currentCharacter.frames.indices.contains(frameIndex) ? frameIndex : 0
        overlay?.showPet(frame: frame, image: image(for: currentCharacter, frameIndex: safeIndex))
        let showsPill = travel != nil || settings.perch.isIsland
        overlay?.syncPill(screen: screen, visible: showsPill)
    }

    private func image(for character: Character, frameIndex: Int) -> CGImage? {
        if let cached = imageCache[character.id]?[frameIndex] {
            return cached
        }
        guard character.frames.indices.contains(frameIndex),
              let rendered = PixelRenderer.cgImage(for: character.frames[frameIndex], palette: character.palette) else {
            return nil
        }
        imageCache[character.id, default: [:]][frameIndex] = rendered
        return rendered
    }

    // MARK: - Menu and settings actions

    func cheer() {
        brain.queue(.cheer)
    }

    func wink() {
        brain.queue(.wink)
    }

    func toggleNap() {
        brain.queue(.toggleNap)
    }

    func moveToNextPerch() {
        moveToNextPerch(at: ProcessInfo.processInfo.systemUptime)
    }

    func selectPerch(_ perch: Perch) {
        updateSettings { $0.perch = perch }
    }

    func selectCharacter(_ characterID: String) {
        updateSettings { $0.characterID = characterID }
    }

    func selectDisplay(_ displayID: UInt32?) {
        updateSettings { $0.displayID = displayID }
    }

    func toggleVisibility() {
        isPetVisible.toggle()
        overlay?.setVisible(isPetVisible)
        if isPetVisible {
            render(at: ProcessInfo.processInfo.systemUptime)
        }
    }

    func resetSettings() {
        updateSettings { $0 = PokekuteSettings() }
    }

    func revealCharactersFolder() {
        guard let url = try? characterLibrary.ensureCustomDirectory() else { return }
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    func reloadCharacters() {
        let now = ProcessInfo.processInfo.systemUptime
        librarySnapshot = characterLibrary.load()
        characters = librarySnapshot.characters
        loadIssues = librarySnapshot.issues
        let resolved = Self.resolveCharacter(id: settings.characterID, in: librarySnapshot)
        if resolved.id != settings.characterID {
            settings.characterID = resolved.id
        }
        if resolved.id != currentCharacter.id {
            switchCharacter(to: resolved)
        }
        settingsStore.save(settings)
        render(at: now)
    }

    func updateSettings(_ mutate: (inout PokekuteSettings) -> Void) {
        let now = ProcessInfo.processInfo.systemUptime
        let old = settings
        var new = old
        mutate(&new)
        guard new != old else { return }
        settings = new

        if settings.characterID != old.characterID {
            let resolved = Self.resolveCharacter(id: settings.characterID, in: librarySnapshot)
            if resolved.id != settings.characterID {
                settings.characterID = resolved.id
            }
            if resolved.id != currentCharacter.id {
                switchCharacter(to: resolved)
            }
        }

        if settings.sensitivity != old.sensitivity
            || settings.napTimeout != old.napTimeout
            || settings.idleFlourishes != old.idleFlourishes {
            brain.updateConfig(settings.behaviorConfig)
        }
        if old.reactToActivity && !settings.reactToActivity {
            activityDetector.reset()
        }
        if settings.launchAtLogin != old.launchAtLogin {
            applyLaunchAtLoginChange(desired: settings.launchAtLogin, previous: old.launchAtLogin)
        }
        if settings.showOverFullScreen != old.showOverFullScreen {
            overlay?.setCollectionBehavior(showsOverFullScreen: settings.showOverFullScreen)
        }

        let oldScreenID = activeScreen?.id
        if settings.displayID != old.displayID {
            activeScreen = DisplaySelector.resolve(screens: screens, preferredID: settings.displayID)
        }
        let screenChanged = activeScreen?.id != oldScreenID
        let sizeChanged = settings.size != old.size
        let perchChanged = settings.perch != old.perch

        if screenChanged || sizeChanged {
            travel = nil
            currentPlacement = activeScreen.map {
                ScenePlanner.plan(screen: $0, perch: settings.perch, petSize: settings.size.points)
            }
            if activeScreen == nil {
                overlay?.hideAll()
            }
        } else if perchChanged, let screen = activeScreen {
            let destination = ScenePlanner.plan(screen: screen, perch: settings.perch, petSize: settings.size.points)
            startTravel(from: currentOrigin(at: now), to: destination, screen: screen, at: now)
        }

        settingsStore.save(settings)
        render(at: now)
    }

    // MARK: - Display and travel

    func handleScreensChanged() {
        let oldScreen = activeScreen
        screens = screensProvider()
        if !DisplaySelector.isConnected(settings.displayID, screens: screens) {
            settings.displayID = nil
            settingsStore.save(settings)
        }
        let newScreen = DisplaySelector.resolve(screens: screens, preferredID: settings.displayID)
        let geometryChanged = oldScreen?.id != newScreen?.id
            || oldScreen?.frame != newScreen?.frame
            || oldScreen?.visibleFrame != newScreen?.visibleFrame
            || oldScreen?.safeAreaTop != newScreen?.safeAreaTop
            || oldScreen?.notchRect != newScreen?.notchRect
            || oldScreen?.islandRect != newScreen?.islandRect
        activeScreen = newScreen
        guard geometryChanged else { return }
        travel = nil
        let now = ProcessInfo.processInfo.systemUptime
        currentPlacement = newScreen.map {
            ScenePlanner.plan(screen: $0, perch: settings.perch, petSize: settings.size.points)
        }
        if newScreen == nil {
            overlay?.hideAll()
        } else {
            render(at: now)
        }
    }

    func handleSystemWake() {
        activityDetector.reset()
        handleScreensChanged()
    }

    private func moveToNextPerch(at now: TimeInterval) {
        guard let screen = activeScreen else { return }
        let next = settings.perch.next
        let destination = ScenePlanner.plan(screen: screen, perch: next, petSize: settings.size.points)
        if next != settings.perch {
            settings.perch = next
            settingsStore.save(settings)
        }
        startTravel(from: currentOrigin(at: now), to: destination, screen: screen, at: now)
    }

    private func currentOrigin(at now: TimeInterval) -> CGPoint? {
        if let active = travel {
            let progress = active.plan.duration > 0 ? (now - active.startedAt) / active.plan.duration : 1
            return active.plan.origin(at: progress)
        }
        return currentPlacement?.petFrame.origin
    }

    private func startTravel(from origin: CGPoint?, to destination: Placement, screen: ScreenInfo, at now: TimeInterval) {
        travel = nil
        currentPlacement = destination
        guard let origin,
              origin != destination.petFrame.origin,
              let plan = TravelPlan(from: origin, to: destination),
              plan.totalDistance > 0.01 else {
            render(at: now)
            return
        }
        travel = TravelState(plan: plan, startedAt: now, destination: destination, screen: screen)
        render(at: now)
    }

    // MARK: - Character and login helpers

    private func switchCharacter(to character: Character) {
        let wasSleeping = petState.isSleeping
        currentCharacter = character
        imageCache.removeAll(keepingCapacity: true)
        brain = PetBrain(character: character, config: settings.behaviorConfig)
        if wasSleeping {
            brain.queue(.toggleNap)
        }
    }

    private static func resolveCharacter(id: String, in snapshot: CharacterLibrarySnapshot) -> Character {
        if let match = snapshot.characters.first(where: { $0.id == id }) {
            return match
        }
        return snapshot.characters.first(where: { $0.id == CharacterLibrary.builtInID })
            ?? snapshot.characters.first
            ?? PikachuArt.character
    }

    private func syncLaunchItemOnLaunch() {
        let actual = loginItemController.isEnabled
        if settings.launchAtLogin != actual {
            settings.launchAtLogin = actual
            settingsStore.save(settings)
        }
        loginItemError = nil
    }

    private func applyLaunchAtLoginChange(desired: Bool, previous: Bool) {
        do {
            try loginItemController.setEnabled(desired)
            let actual = loginItemController.isEnabled
            if actual == desired {
                loginItemError = nil
            } else {
                settings.launchAtLogin = previous
                loginItemError = LoginItemError.notRegistered.errorDescription
            }
        } catch {
            settings.launchAtLogin = previous
            loginItemError = error.localizedDescription
        }
    }
}
