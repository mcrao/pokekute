import CoreGraphics
import Foundation

public enum DisplaySelector {
    /// Explicit preference when still connected; otherwise a built-in notched display, then main, then first.
    public static func resolve(screens: [ScreenInfo], preferredID: UInt32?) -> ScreenInfo? {
        if let preferredID, let match = screens.first(where: { $0.id == preferredID }) {
            return match
        }
        return screens.first(where: { $0.isBuiltIn && $0.hasNotch })
            ?? screens.first(where: { $0.isMain })
            ?? screens.first
    }

    public static func isConnected(_ preferredID: UInt32?, screens: [ScreenInfo]) -> Bool {
        guard let preferredID else { return true }
        return screens.contains(where: { $0.id == preferredID })
    }
}
