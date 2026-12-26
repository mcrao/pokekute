import AppKit
import CoreGraphics

/// Draws the menu-bar template icon: a 16×16 Pikachu face rendered as a tintable template image.
enum StatusIconFactory {
    private static let face: [String] = [
        "................",
        "....#......#....",
        "...#.#....#.#...",
        "...#..####..#...",
        "..##........##..",
        "..#..........#..",
        ".#..##....##..#.",
        ".#..##....##..#.",
        ".#............#.",
        ".#............#.",
        ".#....#..#....#.",
        ".#............#.",
        "..#..........#..",
        "...#........#...",
        "....########....",
        "................",
    ]

    /// Returns an 18 pt template image with 1x and 2x bitmap representations.
    static func image() -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18))
        image.isTemplate = true
        for scale in [1, 2] {
            if let rep = bitmapRepresentation(scale: scale) {
                image.addRepresentation(rep)
            }
        }
        return image
    }

    private static func bitmapRepresentation(scale: Int) -> NSBitmapImageRep? {
        let side = 18 * scale
        guard let context = CGContext(
            data: nil,
            width: side,
            height: side,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }
        context.setShouldAntialias(false)
        context.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
        for (row, line) in face.enumerated() {
            for (column, character) in line.enumerated() where character == "#" {
                // Core Graphics is bottom-left origin; grid rows run top to bottom.
                let x = (column + 1) * scale
                let y = side - (row + 2) * scale
                context.fill(CGRect(x: x, y: y, width: scale, height: scale))
            }
        }
        guard let cgImage = context.makeImage() else { return nil }
        let rep = NSBitmapImageRep(cgImage: cgImage)
        rep.size = NSSize(width: 18, height: 18)
        return rep
    }
}
