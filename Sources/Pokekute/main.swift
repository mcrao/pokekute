import AppKit
import Foundation

// Command-line export modes run without starting the UI. Everything else launches the menu-bar app.
if let exitCode = CommandLineInterface.run(arguments: Array(CommandLine.arguments.dropFirst())) {
    exit(exitCode)
}

MainActor.assumeIsolated {
    let application = NSApplication.shared
    let delegate = AppDelegate()
    application.delegate = delegate
    application.setActivationPolicy(.accessory)
    // `NSApplication.delegate` is weak; keep the delegate alive for the whole run loop.
    withExtendedLifetime(delegate) {
        application.run()
    }
}
