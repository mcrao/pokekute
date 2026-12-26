/// How a right-facing, upright sprite is flipped and turned to face its direction of travel.
///
/// Horizontal travel mirrors the sprite, so the original right-facing art also works going left.
/// Vertical travel turns the appropriate side-facing sprite a quarter turn so the runner points
/// down or up the edge of the screen instead of sliding sideways.
public enum SpriteOrientation: Equatable, Hashable, Sendable {
    /// Upright, facing right.
    case right
    /// Upright, mirrored to face left.
    case left
    /// Turned to point down the screen; on the right edge the right-facing art turns clockwise,
    /// on the left edge the mirrored art turns counterclockwise.
    case down(onRightEdge: Bool)
    /// Turned to point up the screen; on the right edge the right-facing art turns counterclockwise,
    /// on the left edge the mirrored art turns clockwise.
    case up(onRightEdge: Bool)

    /// True when the base art is flipped left-to-right before rotation.
    public var isMirrored: Bool {
        switch self {
        case .right, .down(onRightEdge: true), .up(onRightEdge: true):
            return false
        case .left, .down(onRightEdge: false), .up(onRightEdge: false):
            return true
        }
    }

    /// Clockwise quarter turns applied after mirroring: 0, 1 (90°), 2 (180°), or 3 (270°).
    public var quarterTurnsClockwise: Int {
        switch self {
        case .right, .left:
            return 0
        case .down(onRightEdge: true), .up(onRightEdge: false):
            return 1
        case .down(onRightEdge: false), .up(onRightEdge: true):
            return 3
        }
    }
}
