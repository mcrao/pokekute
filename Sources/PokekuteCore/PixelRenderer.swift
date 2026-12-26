import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Converts palette-indexed frames into images. All scaling is nearest-neighbour.
public enum PixelRenderer {
    /// Bitmap-ready RGBA bytes (premultiplied alpha, row-major, top-left origin).
    /// `orientation` mirrors and turns the frame for its direction of travel without changing it.
    public static func rgbaBytes(
        for frame: SpriteFrame,
        palette: PixelPalette,
        background: PixelColor? = nil,
        orientation: SpriteOrientation = .right
    ) -> [UInt8] {
        let turns = orientation.quarterTurnsClockwise
        let mirrored = orientation.isMirrored
        let outputWidth = turns % 2 == 0 ? frame.width : frame.height
        let outputHeight = turns % 2 == 0 ? frame.height : frame.width
        var bytes = [UInt8](repeating: 0, count: outputWidth * outputHeight * 4)
        let backgroundIsOpaque = background.map { $0.a == 255 } ?? false
        for y in 0..<outputHeight {
            for x in 0..<outputWidth {
                let source: (x: Int, y: Int)
                switch turns {
                case 1: source = (y, frame.height - 1 - x)
                case 2: source = (frame.width - 1 - x, frame.height - 1 - y)
                case 3: source = (frame.width - 1 - y, x)
                default: source = (x, y)
                }
                let sourceX = mirrored ? frame.width - 1 - source.x : source.x
                let pixelIndex = source.y * frame.width + sourceX
                let color = palette[Int(frame.pixels[pixelIndex])]
                let offset = (y * outputWidth + x) * 4
                if let background, color.a == 0 {
                    bytes[offset] = background.r
                    bytes[offset + 1] = background.g
                    bytes[offset + 2] = background.b
                    bytes[offset + 3] = background.a
                } else if backgroundIsOpaque, let background, color.a < 255 {
                    let alpha = Int(color.a)
                    let inverse = 255 - alpha
                    bytes[offset] = UInt8((Int(color.r) * alpha + Int(background.r) * inverse) / 255)
                    bytes[offset + 1] = UInt8((Int(color.g) * alpha + Int(background.g) * inverse) / 255)
                    bytes[offset + 2] = UInt8((Int(color.b) * alpha + Int(background.b) * inverse) / 255)
                    bytes[offset + 3] = 255
                } else {
                    let alpha = Int(color.a)
                    bytes[offset] = UInt8(Int(color.r) * alpha / 255)
                    bytes[offset + 1] = UInt8(Int(color.g) * alpha / 255)
                    bytes[offset + 2] = UInt8(Int(color.b) * alpha / 255)
                    bytes[offset + 3] = color.a
                }
            }
        }
        return bytes
    }

    /// Returns a transparent, nearest-neighbour (`shouldInterpolate: false`) image of one frame.
    public static func cgImage(
        for frame: SpriteFrame,
        palette: PixelPalette,
        background: PixelColor? = nil,
        orientation: SpriteOrientation = .right
    ) -> CGImage? {
        let bytes = rgbaBytes(for: frame, palette: palette, background: background, orientation: orientation)
        let turns = orientation.quarterTurnsClockwise
        let outputWidth = turns % 2 == 0 ? frame.width : frame.height
        let outputHeight = turns % 2 == 0 ? frame.height : frame.width
        guard let provider = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
        let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)
        return CGImage(
            width: outputWidth,
            height: outputHeight,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: outputWidth * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: bitmapInfo,
            provider: provider,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
        )
    }

    /// Renders a frame enlarged by an integer factor with optional background compositing.
    public static func scaledCGImage(
        for frame: SpriteFrame,
        palette: PixelPalette,
        scale: Int,
        background: PixelColor? = nil
    ) -> CGImage? {
        let factor = max(1, scale)
        let outputWidth = frame.width * factor
        let outputHeight = frame.height * factor
        var bytes = [UInt8](repeating: 0, count: outputWidth * outputHeight * 4)
        let source = rgbaBytes(for: frame, palette: palette, background: background)
        for y in 0..<outputHeight {
            let sourceRow = (y / factor) * frame.width * 4
            let destinationRow = y * outputWidth * 4
            for x in 0..<outputWidth {
                let sourceOffset = sourceRow + (x / factor) * 4
                let destinationOffset = destinationRow + x * 4
                bytes[destinationOffset] = source[sourceOffset]
                bytes[destinationOffset + 1] = source[sourceOffset + 1]
                bytes[destinationOffset + 2] = source[sourceOffset + 2]
                bytes[destinationOffset + 3] = source[sourceOffset + 3]
            }
        }
        guard let provider = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
        let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)
        return CGImage(
            width: outputWidth,
            height: outputHeight,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: outputWidth * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: bitmapInfo,
            provider: provider,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
        )
    }

    static func pngData(for frame: SpriteFrame, palette: PixelPalette, scale: Int = 1, background: PixelColor? = nil) -> Data? {
        guard let image = scaledCGImage(for: frame, palette: palette, scale: scale, background: background) else { return nil }
        return pngData(for: image)
    }

    public static func pngData(for image: CGImage) -> Data? {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else {
            return nil
        }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return data as Data
    }
}
