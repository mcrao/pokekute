import CoreGraphics
import Foundation
import ImageIO
import PokekuteCore

/// Loads a user-chosen image file into the unpremultiplied RGBA buffer the core importer expects.
enum CharacterImageLoader {
    struct LoadedImage {
        let width: Int
        let height: Int
        let rgba: [UInt8]
    }

    static func loadRGBA(from url: URL) throws -> LoadedImage {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else {
            throw CharacterImageFileError.unreadableImage("the file is not a supported image")
        }
        // Ask ImageIO for an orientation-corrected thumbnail bounded to the importer's limit.
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: ImageCharacterImporter.maximumSourceDimension,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            throw CharacterImageFileError.unreadableImage("the image data could not be decoded")
        }
        let width = image.width
        let height = image.height
        guard width > 0, height > 0 else {
            throw CharacterImageImportError.invalidDimensions(width: width, height: height)
        }
        guard width <= ImageCharacterImporter.maximumSourceDimension,
              height <= ImageCharacterImporter.maximumSourceDimension else {
            throw CharacterImageImportError.imageTooLarge(width: width, height: height)
        }

        var premultiplied = [UInt8](repeating: 0, count: width * height * 4)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        let rect = CGRect(x: 0, y: 0, width: width, height: height)
        let drawn: Bool = premultiplied.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(
                data: buffer.baseAddress,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width * 4,
                space: colorSpace,
                bitmapInfo: bitmapInfo
            ) else { return false }
            context.clear(rect)
            context.interpolationQuality = .none
            context.draw(image, in: rect)
            return true
        }
        guard drawn else {
            throw CharacterImageFileError.unreadableImage("the image could not be drawn into a pixel buffer")
        }
        return LoadedImage(width: width, height: height, rgba: unpremultiply(premultiplied, width: width, height: height))
    }

    /// Core Graphics can return premultiplied alpha; the importer works with straight RGBA.
    private static func unpremultiply(_ bytes: [UInt8], width: Int, height: Int) -> [UInt8] {
        var output = bytes
        for index in 0..<(width * height) {
            let offset = index * 4
            let alpha = Int(output[offset + 3])
            guard alpha > 0, alpha < 255 else {
                if alpha == 0 {
                    output[offset] = 0
                    output[offset + 1] = 0
                    output[offset + 2] = 0
                }
                continue
            }
            output[offset] = UInt8(min(255, (Int(output[offset]) * 255 + alpha / 2) / alpha))
            output[offset + 1] = UInt8(min(255, (Int(output[offset + 1]) * 255 + alpha / 2) / alpha))
            output[offset + 2] = UInt8(min(255, (Int(output[offset + 2]) * 255 + alpha / 2) / alpha))
        }
        return output
    }
}
