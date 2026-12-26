import CoreGraphics
import ImageIO
import Testing
import Foundation
@testable import PokekuteCore

@Suite struct PixelRendererTests {
    private let palette = PixelPalette(colors: [.clear, PixelColor(hex: "#FF8040")!, PixelColor(hex: "#203040")!])

    @Test
    func testRGBAExpansionIsPremultipliedAndRowMajor() throws {
        let frame = try SpriteFrame(width: 2, height: 2, pixels: [0, 1, 2, 0])
        let bytes = PixelRenderer.rgbaBytes(for: frame, palette: palette)
        XCTAssertEqual(bytes.count, 16)
        XCTAssertEqual(Array(bytes[0..<4]), [0, 0, 0, 0])
        XCTAssertEqual(Array(bytes[4..<8]), [0xFF, 0x80, 0x40, 0xFF])
        XCTAssertEqual(Array(bytes[8..<12]), [0x20, 0x30, 0x40, 0xFF])
        XCTAssertEqual(Array(bytes[12..<16]), [0, 0, 0, 0])
    }

    @Test
    func testMirroredRenderingFlipsPixelsLeftToRight() throws {
        let frame = try SpriteFrame(width: 3, height: 1, pixels: [1, 2, 0])
        let bytes = PixelRenderer.rgbaBytes(for: frame, palette: palette, orientation: .left)
        XCTAssertEqual(Array(bytes[0..<4]), [0, 0, 0, 0])
        XCTAssertEqual(Array(bytes[4..<8]), [0x20, 0x30, 0x40, 0xFF])
        XCTAssertEqual(Array(bytes[8..<12]), [0xFF, 0x80, 0x40, 0xFF])
    }

    @Test
    func testVerticalOrientationsTurnQuarterTurnsAndDifferByScreenEdge() throws {
        // Top row orange, blue; bottom row transparent, blue.
        let frame = try SpriteFrame(width: 2, height: 2, pixels: [1, 2, 0, 2])
        let colors: [(UInt8, UInt8, UInt8, UInt8)] = [
            (0, 0, 0, 0),
            (0xFF, 0x80, 0x40, 0xFF),
            (0x20, 0x30, 0x40, 0xFF),
        ]
        func layout(_ orientation: SpriteOrientation) -> [UInt8] {
            let bytes = PixelRenderer.rgbaBytes(for: frame, palette: palette, orientation: orientation)
            return stride(from: 0, to: bytes.count, by: 4).map { offset in
                let pixel = Array(bytes[offset..<offset + 4])
                return UInt8(colors.firstIndex { pixel == [$0.0, $0.1, $0.2, $0.3] } ?? 0)
            }
        }

        XCTAssertEqual(layout(.right), [1, 2, 0, 2])
        XCTAssertEqual(layout(.left), [2, 1, 2, 0])
        XCTAssertEqual(layout(.down(onRightEdge: true)), [0, 1, 2, 2], "Right-facing art turns clockwise to go down")
        XCTAssertEqual(layout(.down(onRightEdge: false)), [1, 0, 2, 2], "Left-facing art turns counterclockwise to go down")
        XCTAssertEqual(layout(.up(onRightEdge: true)), [2, 2, 1, 0], "Right-facing art turns counterclockwise to go up")
        XCTAssertEqual(layout(.up(onRightEdge: false)), [2, 2, 0, 1], "Left-facing art turns clockwise to go up")

        let rotated = try XCTUnwrap(PixelRenderer.cgImage(for: frame, palette: palette, orientation: .down(onRightEdge: true)))
        XCTAssertEqual(rotated.width, 2)
        XCTAssertEqual(rotated.height, 2)
    }

    @Test
    func testRotatingANonSquareFrameSwapsItsDimensions() throws {
        let frame = try SpriteFrame(width: 3, height: 1, pixels: [1, 2, 0])
        let image = try XCTUnwrap(PixelRenderer.cgImage(for: frame, palette: palette, orientation: .down(onRightEdge: true)))
        XCTAssertEqual(image.width, 1)
        XCTAssertEqual(image.height, 3)
        let up = PixelRenderer.rgbaBytes(for: frame, palette: palette, orientation: .up(onRightEdge: false))
        XCTAssertEqual(up.count, 1 * 3 * 4, "A rotated 3×1 frame occupies a 1×3 output buffer")
        // Clockwise turn of the horizontal bar [orange, blue, clear] gives a top-to-bottom column.
        let down = PixelRenderer.rgbaBytes(for: frame, palette: palette, orientation: .down(onRightEdge: true))
        XCTAssertEqual(Array(down[0..<4]), [0xFF, 0x80, 0x40, 0xFF])
        XCTAssertEqual(Array(down[4..<8]), [0x20, 0x30, 0x40, 0xFF])
        XCTAssertEqual(Array(down[8..<12]), [0, 0, 0, 0])
    }

    @Test
    func testRGBAExpansionCompositesOverBackground() throws {
        let frame = try SpriteFrame(width: 2, height: 1, pixels: [0, 1])
        let background = PixelColor(hex: "#102030")!
        let bytes = PixelRenderer.rgbaBytes(for: frame, palette: palette, background: background)
        XCTAssertEqual(Array(bytes[0..<4]), [0x10, 0x20, 0x30, 0xFF])
        XCTAssertEqual(Array(bytes[4..<8]), [0xFF, 0x80, 0x40, 0xFF])
    }

    @Test
    func testRGBAExpansionHandlesSemiTransparentPixels() throws {
        let translucent = PixelColor(r: 200, g: 100, b: 50, a: 128)
        let localPalette = PixelPalette(colors: [.clear, translucent])
        let frame = try SpriteFrame(width: 1, height: 1, pixels: [1])

        let transparent = PixelRenderer.rgbaBytes(for: frame, palette: localPalette)
        XCTAssertEqual(Array(transparent[0..<4]), [100, 50, 25, 128], "Straight alpha is premultiplied")

        let background = PixelColor(hex: "#000000")!
        let composited = PixelRenderer.rgbaBytes(for: frame, palette: localPalette, background: background)
        XCTAssertEqual(Array(composited[0..<4]), [100, 50, 25, 255], "Opaque backgrounds are blended to a flat colour")
    }

    @Test
    func testScaledImageUsesNearestNeighbour() throws {
        let frame = try SpriteFrame(width: 2, height: 2, pixels: [1, 2, 2, 1])
        let image = try XCTUnwrap(PixelRenderer.scaledCGImage(for: frame, palette: palette, scale: 3))
        XCTAssertEqual(image.width, 6)
        XCTAssertEqual(image.height, 6)
        XCTAssertEqual(image.bitsPerPixel, 32)
        let data = try XCTUnwrap(image.dataProvider?.data) as Data
        let bytes = Array(data)
        let bytesPerRow = image.bytesPerRow
        // Every 3×3 block must be one flat colour, and no interpolated shades may appear.
        for blockY in 0..<2 {
            for blockX in 0..<2 {
                let expected: [UInt8] = (blockX == blockY)
                    ? [0xFF, 0x80, 0x40, 0xFF]
                    : [0x20, 0x30, 0x40, 0xFF]
                for y in 0..<3 {
                    for x in 0..<3 {
                        let offset = (blockY * 3 + y) * bytesPerRow + (blockX * 3 + x) * 4
                        XCTAssertEqual(Array(bytes[offset..<(offset + 4)]), expected)
                    }
                }
            }
        }
    }

    @Test
    func testCGImageIsTransparentAndNonInterpolated() throws {
        let frame = try SpriteFrame(width: 2, height: 2, pixels: [0, 1, 0, 0])
        let image = try XCTUnwrap(PixelRenderer.cgImage(for: frame, palette: palette))
        XCTAssertEqual(image.width, 2)
        XCTAssertEqual(image.height, 2)
        XCTAssertFalse(image.shouldInterpolate)
        let data = try XCTUnwrap(image.dataProvider?.data) as Data
        XCTAssertEqual(Array(data)[4..<8], [0xFF, 0x80, 0x40, 0xFF])
    }

    @Test
    func testPNGEncodingProducesPNGSignatureAndScales() throws {
        let frame = try SpriteFrame(width: 2, height: 2, pixels: [0, 1, 2, 0])
        let small = try XCTUnwrap(PixelRenderer.pngData(for: frame, palette: palette, scale: 4))
        XCTAssertEqual(Array(small.prefix(8)), [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
        let source = try XCTUnwrap(CGImageSourceCreateWithData(small as CFData, nil))
        let decoded = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
        XCTAssertEqual(decoded.width, 8)
        XCTAssertEqual(decoded.height, 8)
        // Scale is clamped to at least 1.
        let clamped = try XCTUnwrap(PixelRenderer.scaledCGImage(for: frame, palette: palette, scale: 0))
        XCTAssertEqual(clamped.width, 2)
    }

    @Test
    func testPikachuFrameRendersToPNG() throws {
        let pikachu = PikachuArt.character
        let frame = pikachu.frames[0]
        let data = try XCTUnwrap(PixelRenderer.pngData(for: frame, palette: pikachu.palette, scale: 2))
        XCTAssertGreaterThan(data.count, 100)
        let source = try XCTUnwrap(CGImageSourceCreateWithData(data as CFData, nil))
        let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
        XCTAssertEqual(image.width, 96)
        XCTAssertEqual(image.height, 96)
    }
}
