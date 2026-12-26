import AppKit
import SwiftUI

/// Hosts the SwiftUI settings form in a regular window owned by the menu-bar app.
@MainActor
final class SettingsWindowController: NSWindowController {
    private static let frameAutosaveName = "PokekuteSettingsWindow"

    init(model: AppModel) {
        let hosting = NSHostingView(rootView: SettingsView(model: model))
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 500, height: 780),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Pokekute Settings"
        window.contentView = hosting
        window.isReleasedWhenClosed = false
        window.center()
        window.setFrameAutosaveName(Self.frameAutosaveName)
        super.init(window: window)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        nil
    }

    /// Shows the settings window and brings it to the front, even though the app has no Dock icon.
    func present() {
        guard let window else { return }
        if !window.setFrameUsingName(Self.frameAutosaveName) {
            window.center()
        }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }
}
