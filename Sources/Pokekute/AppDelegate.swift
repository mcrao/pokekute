import AppKit
import PokekuteCore

/// Wires platform services to the pure core and owns the app's long-lived controllers.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var model: AppModel?
    private var statusBar: StatusBarController?
    private var settingsWindow: SettingsWindowController?
    private var notificationObservers: [NSObjectProtocol] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        let library = CharacterLibrary(customDirectory: CharacterLibrary.defaultCustomDirectory())
        let store = SettingsStore(store: UserDefaultsKeyValueStore(defaults: .standard))
        let model = AppModel(
            settingsStore: store,
            characterLibrary: library,
            activityProbe: SystemActivityProbe(),
            loginItemController: LoginItemController(),
            soundPlayer: PikachuSoundPlayer(),
            overlay: OverlayController(),
            screensProvider: { ScreenMapper.allScreens() }
        )
        self.model = model
        model.start()
        statusBar = StatusBarController(
            model: model,
            onOpenSettings: { [weak self] in self?.showSettings() },
            onOpenAbout: { [weak self] in self?.showAbout() }
        )
        observeSystemChanges(for: model)
    }

    func applicationWillTerminate(_ notification: Notification) {
        model?.stop()
        let workspaceCenter = NSWorkspace.shared.notificationCenter
        for observer in notificationObservers {
            NotificationCenter.default.removeObserver(observer)
            workspaceCenter.removeObserver(observer)
        }
        notificationObservers.removeAll()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    // MARK: - System notifications

    private func observeSystemChanges(for model: AppModel) {
        let center = NotificationCenter.default
        notificationObservers.append(
            center.addObserver(
                forName: NSApplication.didChangeScreenParametersNotification,
                object: nil,
                queue: .main
            ) { _ in
                Task { @MainActor in
                    model.handleScreensChanged()
                }
            }
        )
        let workspaceCenter = NSWorkspace.shared.notificationCenter
        notificationObservers.append(
            workspaceCenter.addObserver(
                forName: NSWorkspace.didWakeNotification,
                object: nil,
                queue: .main
            ) { _ in
                Task { @MainActor in
                    model.handleSystemWake()
                }
            }
        )
    }

    // MARK: - Windows

    private func showSettings() {
        guard let model else { return }
        if settingsWindow == nil {
            settingsWindow = SettingsWindowController(model: model)
        }
        settingsWindow?.present()
    }

    private func showAbout() {
        NSApp.activate(ignoringOtherApps: true)
        let privacyNote = "Built with PokekuteCore. Activity is detected from event ages only — "
            + "no key codes, characters, or pointer coordinates are read."
        let credits = NSAttributedString(
            string: "\(AppInfo.summary)\n\n\(privacyNote)",
            attributes: [
                .font: NSFont.systemFont(ofSize: 11),
                .foregroundColor: NSColor.secondaryLabelColor,
            ]
        )
        NSApp.orderFrontStandardAboutPanel(options: [
            .applicationName: AppInfo.name,
            .applicationVersion: AppInfo.version,
            .credits: credits,
        ])
    }
}
