import CoreGraphics
import Foundation

/// Ordered colour table. Index `0` is always transparent.
public struct PixelPalette: Equatable, Sendable {
    public let colors: [PixelColor]

    public init(colors: [PixelColor]) {
        var normalized = colors.isEmpty ? [PixelColor.clear] : colors
        normalized[0] = .clear
        self.colors = normalized
    }

    public subscript(index: Int) -> PixelColor {
        colors.indices.contains(index) ? colors[index] : .clear
    }

    public var count: Int { colors.count }
}
