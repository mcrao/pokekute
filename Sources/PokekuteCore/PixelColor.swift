import CoreGraphics
import Foundation

/// An 8-bit-per-channel colour used by pixel-art frames and previews.
public struct PixelColor: Equatable, Hashable, Codable, Sendable {
    public let r: UInt8
    public let g: UInt8
    public let b: UInt8
    public let a: UInt8

    public init(r: UInt8, g: UInt8, b: UInt8, a: UInt8 = 255) {
        self.r = r
        self.g = g
        self.b = b
        self.a = a
    }

    /// Parses `#RRGGBB` or `#RRGGBBAA`.
    public init?(hex: String) {
        var text = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("#") { text.removeFirst() }
        guard text.count == 6 || text.count == 8, let value = UInt32(text, radix: 16) else { return nil }
        if text.count == 6 {
            self.init(
                r: UInt8((value >> 16) & 0xFF),
                g: UInt8((value >> 8) & 0xFF),
                b: UInt8(value & 0xFF)
            )
        } else {
            self.init(
                r: UInt8((value >> 24) & 0xFF),
                g: UInt8((value >> 16) & 0xFF),
                b: UInt8((value >> 8) & 0xFF),
                a: UInt8(value & 0xFF)
            )
        }
    }

    public var hex: String {
        let rgb = String(format: "#%02X%02X%02X", Int(r), Int(g), Int(b))
        return a == 255 ? rgb : rgb + String(format: "%02X", Int(a))
    }

    public static let clear = PixelColor(r: 0, g: 0, b: 0, a: 0)
}
