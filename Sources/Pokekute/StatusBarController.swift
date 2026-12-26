import AppKit
import PokekuteCore

/// Owns the menu-bar status item and rebuilds its menu from current model state each time it opens.
@MainActor
final class StatusBarController: NSObject, NSMenuDelegate {
    private let model: AppModel
    private let onOpenSettings: () -> Void
    private let onOpenAbout: () -> Void
    let statusItem: NSStatusItem
    private let menu = NSMenu()

    init(model: AppModel, onOpenSettings: @escaping () -> Void, onOpenAbout: @escaping () -> Void) {
        self.model = model
        self.onOpenSettings = onOpenSettings
        self.onOpenAbout = onOpenAbout
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        super.init()

        if let button = statusItem.button {
            button.image = StatusIconFactory.image()
            button.imagePosition = .imageOnly
            button.toolTip = "Pokekute"
            button.setAccessibilityLabel("Pokekute")
        }
        menu.delegate = self
        menu.autoenablesItems = false
        statusItem.menu = menu
        rebuildMenu()
    }

    // MARK: - NSMenuDelegate

    func menuNeedsUpdate(_ menu: NSMenu) {
        rebuildMenu()
    }

    // MARK: - Menu construction

    private func rebuildMenu() {
        menu.removeAllItems()
        let settings = model.settings

        menu.addItem(actionItem("Cheer!", action: #selector(cheer)))
        menu.addItem(actionItem("Wink", action: #selector(wink)))
        menu.addItem(actionItem(model.petState.isSleeping ? "Wake Up" : "Take a Nap", action: #selector(toggleNap)))
        menu.addItem(actionItem("Move to Next Perch", action: #selector(moveToNextPerch)))
        menu.addItem(.separator())

        menu.addItem(perchMenu(current: settings.perch))
        menu.addItem(characterMenu(currentID: settings.characterID))
        menu.addItem(breakReminderMenu(selected: settings.breakReminderInterval, status: model.breakReminder))
        menu.addItem(.separator())

        menu.addItem(actionItem(model.isPetVisible ? "Hide Pokekute" : "Show Pokekute", action: #selector(toggleVisibility)))
        let settingsItem = actionItem("Settings…", action: #selector(openSettings))
        settingsItem.keyEquivalent = ","
        menu.addItem(settingsItem)
        let loginItem = actionItem("Launch at Login", action: #selector(toggleLaunchAtLogin))
        loginItem.state = settings.launchAtLogin ? .on : .off
        menu.addItem(loginItem)

        menu.addItem(.separator())
        menu.addItem(actionItem("About Pokekute", action: #selector(openAbout)))
        let quitItem = actionItem("Quit Pokekute", action: #selector(quit))
        quitItem.keyEquivalent = "q"
        menu.addItem(quitItem)
    }

    private func perchMenu(current: Perch) -> NSMenuItem {
        let root = NSMenuItem(title: "Perch", action: nil, keyEquivalent: "")
        let submenu = NSMenu(title: "Perch")
        for perch in Perch.allCases {
            let item = actionItem(perch.title, action: #selector(selectPerch(_:)))
            item.representedObject = perch.rawValue
            item.state = current == perch ? .on : .off
            submenu.addItem(item)
        }
        root.submenu = submenu
        return root
    }

    private func characterMenu(currentID: String) -> NSMenuItem {
        let root = NSMenuItem(title: "Character", action: nil, keyEquivalent: "")
        let submenu = NSMenu(title: "Character")
        for character in model.characters {
            let item = actionItem(character.name, action: #selector(selectCharacter(_:)))
            item.representedObject = character.id
            item.state = currentID == character.id ? .on : .off
            submenu.addItem(item)
        }
        submenu.addItem(.separator())
        submenu.addItem(actionItem("Add Character from Image…", action: #selector(addCharacterFromImage)))
        submenu.addItem(actionItem("How to Add Characters…", action: #selector(showCharacterHelp)))
        submenu.addItem(.separator())
        submenu.addItem(actionItem("Reveal Characters Folder…", action: #selector(revealCharactersFolder)))
        submenu.addItem(actionItem("Reload Characters", action: #selector(reloadCharacters)))
        root.submenu = submenu
        return root
    }

    private func breakReminderMenu(selected: BreakReminderInterval, status: BreakReminderStatus) -> NSMenuItem {
        let root = NSMenuItem(title: "Break Reminder", action: nil, keyEquivalent: "")
        let submenu = NSMenu(title: "Break Reminder")
        if status.isRunning {
            let countdown = NSMenuItem(title: "Next break in \(status.remainingText)", action: nil, keyEquivalent: "")
            countdown.isEnabled = false
            submenu.addItem(countdown)
            submenu.addItem(.separator())
        } else if status.isFinished {
            let finished = NSMenuItem(title: "Time for a Break!", action: nil, keyEquivalent: "")
            finished.isEnabled = false
            submenu.addItem(finished)
            submenu.addItem(.separator())
        }
        for interval in BreakReminderInterval.allCases {
            let item = actionItem("Start \(interval.minutes)-Minute Reminder", action: #selector(startBreakReminder(_:)))
            item.representedObject = interval.rawValue
            item.state = selected == interval ? .on : .off
            submenu.addItem(item)
        }
        submenu.addItem(.separator())
        if status.isActive {
            submenu.addItem(actionItem(
                status.isFinished ? "Dismiss Break Reminder" : "Stop Break Reminder",
                action: #selector(stopBreakReminder)
            ))
        }
        submenu.addItem(actionItem("Test Pikachu Sound", action: #selector(playBreakReminderSound)))
        root.submenu = submenu
        return root
    }

    private func actionItem(_ title: String, action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        item.isEnabled = true
        return item
    }

    // MARK: - Actions

    @objc private func cheer() {
        model.cheer()
    }

    @objc private func wink() {
        model.wink()
    }

    @objc private func toggleNap() {
        model.toggleNap()
    }

    @objc private func moveToNextPerch() {
        model.moveToNextPerch()
    }

    @objc private func startBreakReminder(_ sender: NSMenuItem) {
        guard let minutes = sender.representedObject as? Int,
              let interval = BreakReminderInterval(rawValue: minutes) else { return }
        model.startBreakReminder(interval: interval)
    }

    @objc private func stopBreakReminder() {
        model.stopBreakReminder()
    }

    @objc private func playBreakReminderSound() {
        model.playBreakReminderSound()
    }

    @objc private func selectPerch(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let perch = Perch(rawValue: raw) else { return }
        model.selectPerch(perch)
    }

    @objc private func selectCharacter(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        model.selectCharacter(id)
    }

    @objc private func addCharacterFromImage() {
        model.addCharacterFromImage()
    }

    @objc private func showCharacterHelp() {
        model.showCharacterHelp()
    }

    @objc private func revealCharactersFolder() {
        model.revealCharactersFolder()
    }

    @objc private func reloadCharacters() {
        model.reloadCharacters()
    }

    @objc private func toggleVisibility() {
        model.toggleVisibility()
    }

    @objc private func openSettings() {
        onOpenSettings()
    }

    @objc private func toggleLaunchAtLogin() {
        let desired = !model.settings.launchAtLogin
        model.updateSettings { $0.launchAtLogin = desired }
        if let message = model.loginItemError {
            let alert = NSAlert()
            alert.alertStyle = .warning
            alert.messageText = "Launch at Login"
            alert.informativeText = message
            alert.addButton(withTitle: "OK")
            NSApp.activate(ignoringOtherApps: true)
            alert.runModal()
        }
    }

    @objc private func openAbout() {
        onOpenAbout()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
