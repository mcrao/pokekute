import CoreGraphics
import Foundation

/// A perimeter-hugging route between two window origins: up to the top strip, across, then down.
public struct TravelPlan: Equatable, Sendable {
    public let waypoints: [CGPoint]
    public let totalDistance: CGFloat
    /// Splits the destination display into its leading and trailing halves for vertical travel.
    private let screenMidX: CGFloat

    public init?(from start: CGPoint, to placement: Placement) {
        let topY = placement.topEdgeY
        self.screenMidX = placement.screenFrame.midX
        let end = placement.petFrame.origin
        var raw: [CGPoint] = [start]
        if abs(start.y - topY) > 0.5 {
            raw.append(CGPoint(x: start.x, y: topY))
        }
        raw.append(CGPoint(x: end.x, y: topY))
        if abs(end.y - topY) > 0.5 {
            raw.append(end)
        }
        var deduped: [CGPoint] = []
        for point in raw {
            if let last = deduped.last, hypot(point.x - last.x, point.y - last.y) < 0.01 {
                continue
            }
            deduped.append(point)
        }
        guard !deduped.isEmpty else { return nil }
        self.waypoints = deduped
        var distance: CGFloat = 0
        for index in 0..<max(0, deduped.count - 1) {
            distance += hypot(deduped[index + 1].x - deduped[index].x, deduped[index + 1].y - deduped[index].y)
        }
        self.totalDistance = distance
    }

    public var duration: TimeInterval {
        min(3.8, max(0.65, Double(totalDistance) / ScenePlanner.travelSpeed))
    }

    /// Position along the route at eased progress `0...1`.
    public func origin(at progress: Double) -> CGPoint {
        sample(at: progress).origin
    }

    /// Orientation for the runner at `progress`: horizontal segments mirror left/right, while
    /// vertical segments turn a quarter turn so the runner points down or up the screen edge it is on.
    public func orientation(at progress: Double) -> SpriteOrientation {
        let sampled = sample(at: min(1, max(0, progress)))
        guard waypoints.count > 1, totalDistance > 0,
              waypoints.indices.contains(sampled.segmentIndex),
              waypoints.indices.contains(sampled.segmentIndex + 1) else {
            return .right
        }
        let start = waypoints[sampled.segmentIndex]
        let end = waypoints[sampled.segmentIndex + 1]
        let dx = end.x - start.x
        let dy = end.y - start.y
        if abs(dx) > 0.01 {
            return dx < 0 ? .left : .right
        }
        guard abs(dy) > 0.01 else { return .right }
        let onRightEdge = start.x >= screenMidX
        return dy < 0 ? .down(onRightEdge: onRightEdge) : .up(onRightEdge: onRightEdge)
    }

    private func sample(at progress: Double) -> (origin: CGPoint, segmentIndex: Int) {
        guard let first = waypoints.first, let last = waypoints.last else { return (.zero, 0) }
        guard waypoints.count > 1, totalDistance > 0 else { return (first, 0) }
        let clamped = min(1, max(0, progress))
        let eased = Self.easeInOutSine(clamped)
        var remaining = CGFloat(eased) * totalDistance
        for index in 0..<(waypoints.count - 1) {
            let start = waypoints[index]
            let end = waypoints[index + 1]
            let segment = hypot(end.x - start.x, end.y - start.y)
            if remaining <= segment || index == waypoints.count - 2 {
                let fraction = segment > 0 ? min(1, max(0, remaining / segment)) : 1
                let point = CGPoint(x: start.x + (end.x - start.x) * fraction, y: start.y + (end.y - start.y) * fraction)
                return (point, index)
            }
            remaining -= segment
        }
        return (last, max(0, waypoints.count - 2))
    }

    public static func easeInOutSine(_ value: Double) -> Double {
        let clamped = min(1, max(0, value))
        return 0.5 - 0.5 * cos(clamped * .pi)
    }
}
