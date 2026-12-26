import AppKit
import Combine
import CoreGraphics
import Foundation
import PokekuteCore
import UniformTypeIdentifiers

/// Cache key for a rendered frame: orientation changes swap the cached image at corners.
private struct ImageCacheKey: Hashable {
    let characterID: String
    let frameIndex: Int
    let orientation: SpriteOrientation
}

/// The app's main-actor coordinator: owns persisted settings, the pet brain, travel state, and
/// pushes frames/geometry to the overlay adapter. All behaviour rules live in `PokekuteCore`.
@MainActor
final class AppModel: NSObject, ObservableObject {
    private struct TravelState {
        let plan: TravelPlan
        let startedAt: TimeInterval
        let destination: Placement
    }

    @Published private(set) var settings: PokekuteSettings
    @Published private(set) var characters: [Character]
    @Published private(set) var loadIssues: [CharacterLoadIssue]
    @Published private(set) var screens: [ScreenInfo] = []
    @Published private(set) var petState: PetRenderState
    @Published private(set) var isPetVisible = true
    @Published private(set) var loginItemError: String?
    @Published private(set) var characterImportError: String?
    @Published private(set) var breakReminder: BreakReminderStatus = .idle

    private let settingsStore: SettingsStore
    private let characterLibrary: CharacterLibrary
    private let activityProbe: ActivityProbing
    private let loginItemController: LoginItemControlling
    private let soundPlayer: SoundPlaying
    private let overlay: OverlayController?
    private let screensProvider: () -> [ScreenInfo]

    private var librarySnapshot: CharacterLibrarySnapshot
    private var currentCharacter: Character
    private var brain: PetBrain
    private var activityDetector = ActivityDetector()
    private var roamScheduler = RoamScheduler()
    private var breakTimer = BreakTimer()
    private var currentPlacement: Placement?
    private var travel: TravelState?
    private var activeScreen: ScreenInfo?
    /// Non-nil while the pet sits at a spot the user dragged it to; cleared by the next travel.
    private var freeOrigin: CGPoint?
    private var isDraggingPet = false
    private var imageCache: [ImageCacheKey: CGImage] = [:]
    private var timer: Timer?
    private var isStarted = false

    init(
        settingsStore: SettingsStore,
        characterLibrary: CharacterLibrary,
        activityProbe: ActivityProbing,
        loginItemController: LoginItemControlling,
        soundPlayer: SoundPlaying,
        overlay: OverlayController?,
        screensProvider: @escaping () -> [ScreenInfo]
    ) {
        self.settingsStore = settingsStore
        self.characterLibrary = characterLibrary
        self.activityProbe = activityProbe
        self.loginItemController = loginItemController
        self.soundPlayer = soundPlayer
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
        overlay?.onDragBegan = { [weak self] in self?.beginPetDrag() }
        overlay?.onDragMoved = { [weak self] origin in self?.dragPet(to: origin) }
        overlay?.onDragEnded = { [weak self] in self?.endPetDrag() }
        overlay?.onClick = { [weak self] in self?.playPetClickSound() }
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

    /// Read-only state exposed to the app test target; production code reads these internally.
    var activeScreenID: UInt32? { activeScreen?.id }
    var activeCharacterID: String { currentCharacter.id }
    var isTravelling: Bool { travel != nil }
    var isPetDragging: Bool { isDraggingPet }
    var isPetAtFreePosition: Bool { freeOrigin != nil }

    /// Advances the whole app one step. Internal rather than private so tests can drive time directly.
    func tick(at now: TimeInterval) {
        let delta = activityDetector.ingest(activityProbe.sample(), at: now)
        let inputObserved = delta.keyPresses > 0 || delta.mouseClicks > 0
        let activity = settings.reactToActivity
            ? PetActivity(keyPresses: delta.keyPresses, mouseClicks: delta.mouseClicks)
            : PetActivity(inputObserved: inputObserved)

        if breakTimer.advance(to: now) {
            brain.queue(.cheer)
            soundPlayer.playBreakReminderSound()
        }
        syncBreakReminder(at: now)
        petState = brain.advance(to: now, activity: activity)

        let shouldRoam = roamScheduler.shouldRoam(
            at: now,
            isEnabled: settings.roamEnabled && isPetVisible && !isDraggingPet,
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
        let orientation: SpriteOrientation
        if let active = travel {
            let elapsed = max(0, now - active.startedAt)
            let resolved = currentCharacter.resolvedClip(for: .walk)
            frameIndex = resolved.frameIndex(at: elapsed).frameIndex
            let progress = active.plan.duration > 0 ? elapsed / active.plan.duration : 1
            let origin = active.plan.origin(at: progress)
            frame = CGRect(origin: origin, size: active.destination.petFrame.size)
            orientation = active.plan.orientation(at: progress)
        } else {
            frameIndex = petState.frameIndex
            guard let placement = currentPlacement else { return }
            if let freeOrigin {
                let size = settings.size.points
                frame = CGRect(x: freeOrigin.x, y: freeOrigin.y, width: size, height: size)
            } else {
                frame = placement.petFrame
            }
            orientation = .right
        }

        let safeIndex = currentCharacter.frames.indices.contains(frameIndex) ? frameIndex : 0
        let image = image(for: currentCharacter, frameIndex: safeIndex, orientation: orientation)
        overlay?.showPet(frame: frame, image: image)
        let showsPill = travel != nil || (freeOrigin == nil && settings.perch.isIsland)
        overlay?.syncPill(screen: screen, visible: showsPill)
    }

    private func image(for character: Character, frameIndex: Int, orientation: SpriteOrientation) -> CGImage? {
        let key = ImageCacheKey(characterID: character.id, frameIndex: frameIndex, orientation: orientation)
        if let cached = imageCache[key] { return cached }
        guard character.frames.indices.contains(frameIndex),
              let rendered = PixelRenderer.cgImage(
                for: character.frames[frameIndex], palette: character.palette, orientation: orientation
              ) else {
            return nil
        }
        imageCache[key] = rendered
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

    // MARK: - Break reminder

    /// Starts (or restarts) the countdown for `interval`, remembering it as the preferred duration.
    func startBreakReminder(interval: BreakReminderInterval? = nil) {
        let chosen = interval ?? settings.breakReminderInterval
        if settings.breakReminderInterval != chosen {
            updateSettings { $0.breakReminderInterval = chosen }
        }
        let now = ProcessInfo.processInfo.systemUptime
        breakTimer.start(interval: chosen, at: now)
        syncBreakReminder(at: now)
    }

    func stopBreakReminder() {
        breakTimer.stop()
        syncBreakReminder(at: ProcessInfo.processInfo.systemUptime)
    }

    func playBreakReminderSound() {
        soundPlayer.playBreakReminderSound()
    }

    /// Plays `pika.wav` when the pet is clicked without being dragged.
    func playPetClickSound() {
        soundPlayer.playPetClickSound()
    }

    private func syncBreakReminder(at now: TimeInterval) {
        let status = breakTimer.status(at: now)
        if breakReminder != status {
            breakReminder = status
        }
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

    // MARK: - Free drag

    /// Grabbing the pet cancels any travel in progress and pins it where it was caught.
    func beginPetDrag() {
        let now = ProcessInfo.processInfo.systemUptime
        isDraggingPet = true
        if travel != nil, let origin = currentOrigin(at: now) {
            freeOrigin = origin
            travel = nil
        }
        render(at: now)
    }

    /// Moves the dragged pet, clamped to the display under its centre (which may be another display).
    func dragPet(to proposedOrigin: CGPoint) {
        let now = ProcessInfo.processInfo.systemUptime
        guard let currentScreen = activeScreen else { return }
        let size = settings.size.points
        let center = CGPoint(x: proposedOrigin.x + size / 2, y: proposedOrigin.y + size / 2)
        let targetScreen = screens.first(where: { $0.frame.contains(center) }) ?? currentScreen
        if targetScreen.id != currentScreen.id {
            activeScreen = targetScreen
            currentPlacement = ScenePlanner.plan(screen: targetScreen, perch: settings.perch, petSize: size)
        }
        travel = nil
        freeOrigin = clampedOrigin(proposedOrigin, size: size, in: targetScreen.frame)
        render(at: now)
    }

    func endPetDrag() {
        isDraggingPet = false
        render(at: ProcessInfo.processInfo.systemUptime)
    }

    private func clampedOrigin(_ origin: CGPoint, size: CGFloat, in frame: CGRect) -> CGPoint {
        let maxX = max(frame.minX, frame.maxX - size)
        let maxY = max(frame.minY, frame.maxY - size)
        return CGPoint(
            x: min(max(origin.x, frame.minX), maxX),
            y: min(max(origin.y, frame.minY), maxY)
        )
    }

    func resetSettings() {
        stopBreakReminder()
        updateSettings { $0 = PokekuteSettings() }
    }

    func revealCharactersFolder() {
        guard let url = try? characterLibrary.ensureCustomDirectory() else { return }
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    /// Converts an image file into a `.pokechar` bundle, reloads the library, and selects it.
    /// Returns nil and records `characterImportError` when the image or bundle is unusable.
    @discardableResult
    func importCharacter(fromImageAt url: URL) -> Character? {
        characterImportError = nil
        do {
            let loaded = try CharacterImageLoader.loadRGBA(from: url)
            guard let directory = try characterLibrary.ensureCustomDirectory() else {
                throw CharacterImageFileError.unavailableCharactersFolder
            }
            let fileName = url.lastPathComponent
            let baseID = ImageCharacterImporter.suggestedID(fromFileName: fileName)
            var id = ImageCharacterImporter.uniqueID(base: baseID, existing: Set(characters.map(\.id)))
            var taken = Set(characters.map(\.id))
            while FileManager.default.fileExists(atPath: directory.appendingPathComponent("\(id).pokechar").path) {
                taken.insert(id)
                id = ImageCharacterImporter.uniqueID(base: baseID, existing: taken)
            }
            let name = ImageCharacterImporter.displayName(fromFileName: fileName)
            let data = try ImageCharacterImporter.characterJSON(
                rgba: loaded.rgba,
                width: loaded.width,
                height: loaded.height,
                id: id,
                name: name,
                summary: "Imported from \(fileName)."
            )
            let folder = directory.appendingPathComponent("\(id).pokechar", isDirectory: true)
            let manifest = folder.appendingPathComponent(CharacterLibrary.manifestName)
            do {
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                try data.write(to: manifest, options: .atomic)
            } catch {
                try? FileManager.default.removeItem(at: folder)
                throw CharacterImageFileError.writeFailed(error.localizedDescription)
            }
            reloadCharacters()
            guard let imported = characters.first(where: { $0.id == id }) else {
                throw CharacterImageFileError.characterDidNotLoad(id)
            }
            selectCharacter(id)
            characterImportError = nil
            return imported
        } catch {
            characterImportError = error.localizedDescription
            return nil
        }
    }

    /// Presents the image picker, imports the chosen image, and explains the outcome.
    func addCharacterFromImage() {
        let panel = NSOpenPanel()
        panel.title = "Add Character from Image"
        panel.message = "Choose a PNG, JPEG, HEIC, TIFF, or GIF image of your character."
        panel.prompt = "Add Character"
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return }
        if let character = importCharacter(fromImageAt: url) {
            let alert = NSAlert()
            alert.messageText = "Added \(character.name)"
            alert.informativeText = "Saved as \(character.id).pokechar and selected as your companion. "
                + "Choose How to Add Characters… to learn how to add animations or drop in your own bundles."
            alert.addButton(withTitle: "OK")
            alert.runModal()
        } else {
            showCharacterImportError()
        }
    }

    /// Plain-language instructions for every way to add a character, with a shortcut to the folder.
    func showCharacterHelp() {
        let folder = characterLibrary.customDirectory?.path ?? CharacterLibrary.defaultCustomDirectory().path
        let alert = NSAlert()
        alert.messageText = "Add Your Own Character"
        alert.informativeText = """
        Three ways to add a Pokémon or any other character:

        1. Add Character from Image… (easiest)
        Pick a PNG, JPEG, HEIC, TIFF, or GIF. Pokekute removes a plain border background, trims the sprite, \
        converts it into a 48×48 pixel-art character with its own palette, saves a .pokechar bundle, and selects it.

        2. Drop in a .pokechar folder
        Put a folder named Name.pokechar containing character.json into the Characters folder, then choose \
        Reload Characters. Only idle is required; blink, walk, and other clips are optional.

        3. Author or tweak a bundle
        If you have the Pokekute source project, Examples/Characters has a runnable example and \
        docs/CHARACTERS.md has the full format guide.

        Characters folder:
        \(folder)
        """
        alert.addButton(withTitle: "Open Characters Folder")
        alert.addButton(withTitle: "Close")
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertFirstButtonReturn {
            revealCharactersFolder()
        }
    }

    private func showCharacterImportError() {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Could Not Add Character"
        alert.informativeText = characterImportError ?? "The image could not be converted into a character."
        alert.addButton(withTitle: "OK")
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }

    func reloadCharacters() {
        characterImportError = nil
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

        applyCharacterChange(from: old)
        applyBehaviorChange(from: old)
        applyOverlayChange(from: old)
        applyLoginItemChange(from: old)
        applyPlacementChange(from: old, at: now)

        settingsStore.save(settings)
        render(at: now)
    }

    private func applyCharacterChange(from old: PokekuteSettings) {
        guard settings.characterID != old.characterID else { return }
        let resolved = Self.resolveCharacter(id: settings.characterID, in: librarySnapshot)
        if resolved.id != settings.characterID {
            settings.characterID = resolved.id
        }
        if resolved.id != currentCharacter.id {
            switchCharacter(to: resolved)
        }
    }

    private func applyBehaviorChange(from old: PokekuteSettings) {
        if settings.sensitivity != old.sensitivity
            || settings.napTimeout != old.napTimeout
            || settings.idleFlourishes != old.idleFlourishes {
            brain.updateConfig(settings.behaviorConfig)
        }
        if old.reactToActivity && !settings.reactToActivity {
            activityDetector.reset()
        }
    }

    private func applyOverlayChange(from old: PokekuteSettings) {
        guard settings.showOverFullScreen != old.showOverFullScreen else { return }
        overlay?.setCollectionBehavior(showsOverFullScreen: settings.showOverFullScreen)
    }

    private func applyLoginItemChange(from old: PokekuteSettings) {
        guard settings.launchAtLogin != old.launchAtLogin else { return }
        applyLaunchAtLoginChange(desired: settings.launchAtLogin, previous: old.launchAtLogin)
    }

    private func applyPlacementChange(from old: PokekuteSettings, at now: TimeInterval) {
        let oldScreenID = activeScreen?.id
        if settings.displayID != old.displayID {
            activeScreen = DisplaySelector.resolve(screens: screens, preferredID: settings.displayID)
        }
        let screenChanged = activeScreen?.id != oldScreenID
        let sizeChanged = settings.size != old.size
        let perchChanged = settings.perch != old.perch

        if screenChanged || sizeChanged {
            travel = nil
            freeOrigin = nil
            isDraggingPet = false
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
        freeOrigin = nil
        isDraggingPet = false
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
        return freeOrigin ?? currentPlacement?.petFrame.origin
    }

    private func startTravel(from origin: CGPoint?, to destination: Placement, screen: ScreenInfo, at now: TimeInterval) {
        travel = nil
        freeOrigin = nil
        isDraggingPet = false
        currentPlacement = destination
        guard let origin,
              origin != destination.petFrame.origin,
              let plan = TravelPlan(from: origin, to: destination),
              plan.totalDistance > 0.01 else {
            render(at: now)
            return
        }
        travel = TravelState(plan: plan, startedAt: now, destination: destination)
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
