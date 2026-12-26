import CoreGraphics
import Foundation

/// A perimeter-hugging route between two window origins: up to the top strip, across, then down.
public struct TravelPlan: Equatable, Sendable {
    public let waypoints: [CGPoint]
    public let totalDistance: CGFloat

    public init?(from start: CGPoint, to placement: Placement) {
        let topY = placement.topEdgeY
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

    /// True while the runner is heading left on the current or most recent horizontal segment.
    /// Vertical segments inherit the heading that led onto them so the sprite does not spin on corners.
    public func isFacingLeft(at progress: Double) -> Bool {
        let sampled = sample(at: min(1, max(0, progress)))
        let horizontal = (0..<max(0, waypoints.count - 1)).map { index in
            waypoints[index + 1].x - waypoints[index].x
        }
        guard horizontal.indices.contains(sampled.segmentIndex) else { return false }
        if abs(horizontal[sampled.segmentIndex]) > 0.01 {
            return horizontal[sampled.segmentIndex] < 0
        }
        for index in stride(from: sampled.segmentIndex - 1, through: 0, by: -1)
        where horizontal.indices.contains(index) && abs(horizontal[index]) > 0.01 {
            return horizontal[index] < 0
        }
        return false
    }

    private func sample(at progress: Double) -> (origin: CGPoint, dx: CGFloat, segmentIndex: Int) {
        guard let first = waypoints.first, let last = waypoints.last else { return (.zero, 0, 0) }
        guard waypoints.count > 1, totalDistance > 0 else { return (first, 0, 0) }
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
                return (point, end.x - start.x, index)
            }
            remaining -= segment
        }
        return (last, 0, max(0, waypoints.count - 2))
    }

    public static func easeInOutSine(_ value: Double) -> Double {
        let clamped = min(1, max(0, value))
        return 0.5 - 0.5 * cos(clamped * .pi)
    }
}
