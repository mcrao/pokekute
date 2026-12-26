import Foundation

/// A small indexed-colour drawing surface used to author built-in pixel art.
public struct PixelCanvas: Equatable, Sendable {
    public let width: Int
    public let height: Int
    public private(set) var pixels: [UInt8]

    public init(width: Int, height: Int) {
        self.width = max(0, width)
        self.height = max(0, height)
        self.pixels = Array(repeating: 0, count: self.width * self.height)
    }

    public subscript(x: Int, y: Int) -> UInt8 {
        get {
            guard (0..<width).contains(x), (0..<height).contains(y) else { return 0 }
            return pixels[y * width + x]
        }
        set {
            guard (0..<width).contains(x), (0..<height).contains(y) else { return }
            pixels[y * width + x] = newValue
        }
    }

    public mutating func fillRect(x: Int, y: Int, width rectWidth: Int, height rectHeight: Int, index: UInt8) {
        guard rectWidth > 0, rectHeight > 0 else { return }
        for row in y..<(y + rectHeight) {
            for column in x..<(x + rectWidth) {
                self[column, row] = index
            }
        }
    }

    /// Fills an inclusive pixel ellipse. A radius of zero is ignored.
    public mutating func fillEllipse(cx: Int, cy: Int, rx: Int, ry: Int, index: UInt8) {
        guard rx > 0, ry > 0 else { return }
        let rxSquared = rx * rx
        let rySquared = ry * ry
        for dy in -ry...ry {
            for dx in -rx...rx {
                if dx * dx * rySquared + dy * dy * rxSquared <= rxSquared * rySquared {
                    self[cx + dx, cy + dy] = index
                }
            }
        }
    }

    /// Fills a polygon using an even-odd scanline rule at integer pixel centres.
    public mutating func fillPolygon(_ points: [(Int, Int)], index: UInt8) {
        guard points.count >= 3 else { return }
        let minY = points.map(\.1).min() ?? 0
        let maxY = points.map(\.1).max() ?? 0
        for y in minY...maxY {
            var intersections: [Double] = []
            for edgeIndex in points.indices {
                let first = points[edgeIndex]
                let second = points[(edgeIndex + 1) % points.count]
                let crosses = (first.1 <= y && second.1 > y) || (second.1 <= y && first.1 > y)
                guard crosses else { continue }
                let ratio = Double(y - first.1) / Double(second.1 - first.1)
                intersections.append(Double(first.0) + ratio * Double(second.0 - first.0))
            }
            intersections.sort()
            var pairIndex = 0
            while pairIndex + 1 < intersections.count {
                let start = Int(ceil(intersections[pairIndex]))
                let end = Int(floor(intersections[pairIndex + 1]))
                if start <= end {
                    for x in start...end {
                        self[x, y] = index
                    }
                }
                pairIndex += 2
            }
        }
    }

    /// Stamps a square brush of `brush × brush` pixels centred on (x, y).
    public mutating func stamp(brush: Int, cx: Int, cy: Int, index: UInt8) {
        guard brush > 0 else { return }
        let start = -(brush / 2)
        for dy in start..<(start + brush) {
            for dx in start..<(start + brush) {
                self[cx + dx, cy + dy] = index
            }
        }
    }

    /// Draws a connected thick stroke through `points`, stamping a square brush along each segment.
    public mutating func stroke(_ points: [(Int, Int)], brush: Int, index: UInt8) {
        guard let first = points.first else { return }
        if points.count == 1 {
            stamp(brush: brush, cx: first.0, cy: first.1, index: index)
            return
        }
        for pointIndex in 0..<(points.count - 1) {
            let start = points[pointIndex]
            let end = points[pointIndex + 1]
            let steps = max(abs(end.0 - start.0), abs(end.1 - start.1), 1)
            for step in 0...steps {
                let x = Int((Double(start.0) + Double(end.0 - start.0) * Double(step) / Double(steps)).rounded())
                let y = Int((Double(start.1) + Double(end.1 - start.1) * Double(step) / Double(steps)).rounded())
                stamp(brush: brush, cx: x, cy: y, index: index)
            }
        }
    }

    public func makeFrame() -> SpriteFrame? {
        try? SpriteFrame(width: width, height: height, pixels: pixels)
    }
}
