import CoreGraphics
import Foundation

/// A platform-neutral description of a display, mapped from `NSScreen` by the app adapter.
public struct ScreenInfo: Equatable, Sendable {
    public static let simulatedIslandSize = CGSize(width: 126, height: 30)

    public let id: UInt32
    public let name: String
    public let frame: CGRect
    public let visibleFrame: CGRect
    public let safeAreaTop: CGFloat
    public let auxiliaryTopLeft: CGRect?
    public let auxiliaryTopRight: CGRect?
    public let isBuiltIn: Bool
    public let isMain: Bool

    public init(
        id: UInt32,
        name: String,
        frame: CGRect,
        visibleFrame: CGRect,
        safeAreaTop: CGFloat = 0,
        auxiliaryTopLeft: CGRect? = nil,
        auxiliaryTopRight: CGRect? = nil,
        isBuiltIn: Bool = false,
        isMain: Bool = false
    ) {
        self.id = id
        self.name = name
        self.frame = frame
        self.visibleFrame = visibleFrame
        self.safeAreaTop = safeAreaTop
        self.auxiliaryTopLeft = auxiliaryTopLeft
        self.auxiliaryTopRight = auxiliaryTopRight
        self.isBuiltIn = isBuiltIn
        self.isMain = isMain
    }

    /// True when public `NSScreen` safe-area data describes a real camera notch.
    public var hasNotch: Bool {
        guard safeAreaTop > 0, let left = auxiliaryTopLeft, let right = auxiliaryTopRight else { return false }
        return left.width > 0 && right.width > 0 && right.minX > left.maxX
    }

    /// The real notch rectangle in screen coordinates, if this display has one.
    public var notchRect: CGRect? {
        guard hasNotch, let left = auxiliaryTopLeft, let right = auxiliaryTopRight else { return nil }
        return CGRect(
            x: left.maxX,
            y: frame.maxY - safeAreaTop,
            width: right.minX - left.maxX,
            height: safeAreaTop
        )
    }

    /// The real notch, or the simulated island pill used on displays without a notch.
    public var islandRect: CGRect {
        if let notch = notchRect { return notch }
        let width = min(Self.simulatedIslandSize.width, max(48, frame.width * 0.3))
        let height = min(Self.simulatedIslandSize.height, max(16, frame.height * 0.2))
        return CGRect(x: frame.midX - width / 2, y: frame.maxY - height, width: width, height: height)
    }
}
