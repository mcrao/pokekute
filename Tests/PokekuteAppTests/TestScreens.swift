import CoreGraphics
import Foundation
import PokekuteCore

/// Screen fixtures matching the two-display layout the app is verified against.
enum TestScreens {
    static let notchedFrame = CGRect(x: 0, y: 0, width: 1710, height: 1107)
    static let externalFrame = CGRect(x: -893, y: 1107, width: 3440, height: 1440)

    static func notchedBuiltIn() -> ScreenInfo {
        ScreenInfo(
            id: 1,
            name: "Built-in Retina Display",
            frame: notchedFrame,
            visibleFrame: CGRect(x: 0, y: 0, width: 1710, height: 1073),
            safeAreaTop: 37,
            auxiliaryTopLeft: CGRect(x: 0, y: 1070, width: 763, height: 37),
            auxiliaryTopRight: CGRect(x: 948, y: 1070, width: 762, height: 37),
            isBuiltIn: true,
            isMain: true
        )
    }

    static func externalPlain() -> ScreenInfo {
        ScreenInfo(
            id: 2,
            name: "External Display",
            frame: externalFrame,
            visibleFrame: externalFrame,
            isBuiltIn: false,
            isMain: false
        )
    }
}
