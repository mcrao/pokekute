import AppKit
import CoreGraphics
import PokekuteCore

/// Maps public `NSScreen` properties into the platform-neutral `ScreenInfo` geometry.
enum ScreenMapper {
    static func screenInfo(for screen: NSScreen, isMain: Bool) -> ScreenInfo? {
        let numberKey = NSDeviceDescriptionKey("NSScreenNumber")
        guard let number = screen.deviceDescription[numberKey] as? NSNumber else { return nil }
        let displayID = number.uint32Value
        return ScreenInfo(
            id: displayID,
            name: screen.localizedName,
            frame: screen.frame,
            visibleFrame: screen.visibleFrame,
            safeAreaTop: screen.safeAreaInsets.top,
            auxiliaryTopLeft: screen.auxiliaryTopLeftArea,
            auxiliaryTopRight: screen.auxiliaryTopRightArea,
            isBuiltIn: CGDisplayIsBuiltin(displayID) != 0,
            isMain: isMain
        )
    }

    /// The first screen in `NSScreen.screens` is the display that owns the menu bar, which keeps
    /// automatic display selection stable even when a settings window takes key focus elsewhere.
    static func allScreens() -> [ScreenInfo] {
        NSScreen.screens.enumerated().compactMap { index, screen in
            screenInfo(for: screen, isMain: index == 0)
        }
    }
}
