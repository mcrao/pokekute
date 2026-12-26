import CoreGraphics
import Foundation

/// Pure placement and travel geometry. All coordinates are AppKit screen coordinates (origin bottom-left).
public enum ScenePlanner {
    public static let edgeMargin: CGFloat = 18
    public static let bottomMargin: CGFloat = 14
    /// How far the pet window tucks under the notch or simulated pill so it looks attached.
    public static let islandTuck: CGFloat = 2
    public static let travelSpeed: Double = 650

    public static func plan(screen: ScreenInfo, perch: Perch, petSize: CGFloat) -> Placement {
        let size = max(16, petSize)
        let frame = screen.frame
        let topY = frame.maxY - size
        let island = screen.islandRect

        switch perch {
        case .islandLeading:
            let rawX = island.minX - size + islandTuck
            let x = clamp(rawX, lower: frame.minX, upper: frame.maxX - size)
            return Placement(
                screenID: screen.id,
                perch: perch,
                petFrame: CGRect(x: x, y: topY, width: size, height: size),
                islandFrame: screen.hasNotch ? nil : island,
                topEdgeY: topY,
                screenFrame: frame
            )
        case .islandTrailing:
            let rawX = island.maxX - islandTuck
            let x = clamp(rawX, lower: frame.minX, upper: frame.maxX - size)
            return Placement(
                screenID: screen.id,
                perch: perch,
                petFrame: CGRect(x: x, y: topY, width: size, height: size),
                islandFrame: screen.hasNotch ? nil : island,
                topEdgeY: topY,
                screenFrame: frame
            )
        case .cornerLeading:
            let x = clamp(screen.visibleFrame.minX + edgeMargin, lower: frame.minX, upper: frame.maxX - size)
            let y = clamp(screen.visibleFrame.minY + bottomMargin, lower: frame.minY, upper: frame.maxY - size)
            return Placement(
                screenID: screen.id,
                perch: perch,
                petFrame: CGRect(x: x, y: y, width: size, height: size),
                islandFrame: nil,
                topEdgeY: topY,
                screenFrame: frame
            )
        case .cornerTrailing:
            let x = clamp(screen.visibleFrame.maxX - edgeMargin - size, lower: frame.minX, upper: frame.maxX - size)
            let y = clamp(screen.visibleFrame.minY + bottomMargin, lower: frame.minY, upper: frame.maxY - size)
            return Placement(
                screenID: screen.id,
                perch: perch,
                petFrame: CGRect(x: x, y: y, width: size, height: size),
                islandFrame: nil,
                topEdgeY: topY,
                screenFrame: frame
            )
        }
    }

    private static func clamp(_ value: CGFloat, lower: CGFloat, upper: CGFloat) -> CGFloat {
        guard upper >= lower else { return lower }
        return min(max(value, lower), upper)
    }
}
