import AppKit
import PokekuteCore

/// Generates repository previews and app icons from the same pixel art the app displays.
enum ArtExporter {
    private static let clipOrder: [ClipKind] = [
        .idle, .blink, .ears, .wink, .tailWag, .cheer, .typing, .frenzy, .sleep, .walk,
    ]

    private static func clipTitle(_ kind: ClipKind) -> String {
        switch kind {
        case .idle: return "idle"
        case .blink: return "blink"
        case .ears: return "ears"
        case .wink: return "wink"
        case .tailWag: return "tail wag"
        case .cheer: return "cheer"
        case .typing: return "typing"
        case .frenzy: return "frenzy"
        case .sleep: return "sleep"
        case .walk: return "walk"
        }
    }

    /// Writes a labelled contact sheet of every clip and frame.
    static func exportPreview(to url: URL, character: Character = PikachuArt.character) throws {
        let pixelScale = 2
        let frameSide = CGFloat(character.width * pixelScale)
        let gap: CGFloat = 10
        let margin: CGFloat = 24
        let labelWidth: CGFloat = 126
        let headerHeight: CGFloat = 88
        let rowHeight = frameSide + 28
        let maxColumns = clipOrder.map { character.resolvedClip(for: $0).frameIndices.count }.max() ?? 1
        let contentWidth = margin * 2 + labelWidth + CGFloat(maxColumns) * (frameSide + gap) - gap
        let width = Int(max(contentWidth, 420))
        let height = Int(headerHeight + CGFloat(clipOrder.count) * rowHeight + margin)

        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: width,
            pixelsHigh: height,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else {
            throw ExportError.bitmapCreationFailed
        }
        rep.size = NSSize(width: width, height: height)
        guard let context = NSGraphicsContext(bitmapImageRep: rep) else {
            throw ExportError.bitmapCreationFailed
        }

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        let cg = context.cgContext
        cg.interpolationQuality = .none
        drawBackground(in: cg, width: CGFloat(width), height: CGFloat(height))
        drawHeader(width: CGFloat(width), height: CGFloat(height), character: character)

        for (row, kind) in clipOrder.enumerated() {
            let top = CGFloat(height) - headerHeight - CGFloat(row) * rowHeight
            let card = CGRect(x: margin - 10, y: top - rowHeight + 12, width: CGFloat(width) - (margin - 10) * 2, height: rowHeight - 10)
            cg.setFillColor(NSColor(calibratedWhite: 1, alpha: 0.055).cgColor)
            cg.addPath(CGPath(roundedRect: card, cornerWidth: 12, cornerHeight: 12, transform: nil))
            cg.fillPath()

            let loopTag = kind.isLooping ? "loop" : "once"
            let label = "\(clipTitle(kind))\n\(loopTag)"
            let paragraph = NSMutableParagraphStyle()
            paragraph.lineSpacing = 2
            let labelAttributes: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 14, weight: .semibold),
                .foregroundColor: NSColor(calibratedRed: 0.97, green: 0.98, blue: 1, alpha: 1),
                .paragraphStyle: paragraph,
            ]
            let labelRect = CGRect(x: margin, y: top - rowHeight + 48, width: labelWidth - 8, height: 42)
            (label as NSString).draw(in: labelRect, withAttributes: labelAttributes)

            let resolved = character.resolvedClip(for: kind)
            for (column, frameIndex) in resolved.frameIndices.enumerated() {
                guard character.frames.indices.contains(frameIndex),
                      let image = PixelRenderer.scaledCGImage(
                        for: character.frames[frameIndex],
                        palette: character.palette,
                        scale: pixelScale
                      ) else { continue }
                let x = margin + labelWidth + CGFloat(column) * (frameSide + gap)
                let y = top - frameSide - 10
                cg.draw(image, in: CGRect(x: x, y: y, width: frameSide, height: frameSide))
            }
        }

        drawFooter(character: character)
        NSGraphicsContext.restoreGraphicsState()

        guard let data = rep.representation(using: .png, properties: [:]) else {
            throw ExportError.pngEncodingFailed
        }
        try data.write(to: url, options: .atomic)
    }

    /// Writes a complete macOS `.iconset` folder; convert it with `iconutil -c icns`.
    static func exportIconset(to directory: URL, character: Character = PikachuArt.character) throws {
        let entries: [(name: String, pixels: Int)] = [
            ("icon_16x16.png", 16), ("icon_16x16@2x.png", 32),
            ("icon_32x32.png", 32), ("icon_32x32@2x.png", 64),
            ("icon_128x128.png", 128), ("icon_128x128@2x.png", 256),
            ("icon_256x256.png", 256), ("icon_256x256@2x.png", 512),
            ("icon_512x512.png", 512), ("icon_512x512@2x.png", 1024),
        ]
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        for entry in entries {
            let image = try appIconImage(pixelSize: entry.pixels, character: character)
            guard let data = PixelRenderer.pngData(for: image) else {
                throw ExportError.pngEncodingFailed
            }
            let url = directory.appendingPathComponent(entry.name)
            try data.write(to: url, options: .atomic)
        }
    }

    /// Renders the rounded-square app icon with the character centred on a warm glow.
    static func appIconImage(pixelSize: Int, character: Character = PikachuArt.character) throws -> CGImage {
        let side = max(16, pixelSize)
        let size = CGFloat(side)
        guard let context = CGContext(
            data: nil,
            width: side,
            height: side,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw ExportError.bitmapCreationFailed
        }
        context.interpolationQuality = .none
        context.clear(CGRect(x: 0, y: 0, width: size, height: size))

        let inset = size * 0.065
        let tile = CGRect(x: inset, y: inset, width: size - inset * 2, height: size - inset * 2)
        let radius = tile.width * 0.225
        let tilePath = CGPath(roundedRect: tile, cornerWidth: radius, cornerHeight: radius, transform: nil)
        let space = CGColorSpaceCreateDeviceRGB()

        context.saveGState()
        context.addPath(tilePath)
        context.clip()
        let backgroundColors = [
            CGColor(red: 0.19, green: 0.21, blue: 0.47, alpha: 1),
            CGColor(red: 0.075, green: 0.075, blue: 0.21, alpha: 1),
        ] as CFArray
        if let background = CGGradient(colorsSpace: space, colors: backgroundColors, locations: [0, 1]) {
            context.drawLinearGradient(
                background,
                start: CGPoint(x: tile.midX, y: tile.maxY),
                end: CGPoint(x: tile.midX, y: tile.minY),
                options: []
            )
        }
        let center = CGPoint(x: tile.midX, y: tile.midY - tile.height * 0.02)
        let glowColors = [
            CGColor(red: 1.0, green: 0.82, blue: 0.25, alpha: 0.42),
            CGColor(red: 1.0, green: 0.55, blue: 0.15, alpha: 0.10),
            CGColor(red: 1.0, green: 0.5, blue: 0.1, alpha: 0),
        ] as CFArray
        if let glow = CGGradient(colorsSpace: space, colors: glowColors, locations: [0, 0.55, 1]) {
            context.drawRadialGradient(
                glow,
                startCenter: center,
                startRadius: 0,
                endCenter: center,
                endRadius: tile.width * 0.55,
                options: []
            )
        }
        context.restoreGState()

        context.addPath(tilePath)
        context.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.14))
        context.setLineWidth(max(1, size * 0.008))
        context.strokePath()

        if let frameIndex = character.resolvedClip(for: .idle).frameIndices.first,
           character.frames.indices.contains(frameIndex),
           let cropped = croppedFrame(from: character.frames[frameIndex], palette: character.palette),
           let image = PixelRenderer.cgImage(for: cropped, palette: character.palette) {
            let maxSide = tile.width * 0.74
            let largest = CGFloat(max(cropped.width, cropped.height))
            let integerScale = floor(maxSide / largest)
            let drawSize: CGSize
            if integerScale >= 5 {
                drawSize = CGSize(width: CGFloat(cropped.width) * integerScale, height: CGFloat(cropped.height) * integerScale)
            } else {
                let factor = maxSide / largest
                drawSize = CGSize(width: CGFloat(cropped.width) * factor, height: CGFloat(cropped.height) * factor)
            }
            let destination = CGRect(
                x: center.x - drawSize.width / 2,
                y: center.y - drawSize.height / 2,
                width: drawSize.width,
                height: drawSize.height
            )
            context.draw(image, in: destination)
        }

        guard let image = context.makeImage() else {
            throw ExportError.bitmapCreationFailed
        }
        return image
    }

    /// Trims fully transparent margins so the character fills the icon canvas.
    private static func croppedFrame(from frame: SpriteFrame, palette: PixelPalette) -> SpriteFrame? {
        var minX = frame.width
        var minY = frame.height
        var maxX = -1
        var maxY = -1
        for y in 0..<frame.height {
            for x in 0..<frame.width {
                let color = palette[Int(frame.index(x: x, y: y))]
                if color.a > 0 {
                    minX = min(minX, x)
                    maxX = max(maxX, x)
                    minY = min(minY, y)
                    maxY = max(maxY, y)
                }
            }
        }
        guard maxX >= minX, maxY >= minY else { return nil }
        let width = maxX - minX + 1
        let height = maxY - minY + 1
        var pixels = [UInt8](repeating: 0, count: width * height)
        for y in 0..<height {
            for x in 0..<width {
                pixels[y * width + x] = frame.index(x: minX + x, y: minY + y)
            }
        }
        return try? SpriteFrame(width: width, height: height, pixels: pixels)
    }

    private static func drawBackground(in cg: CGContext, width: CGFloat, height: CGFloat) {
        let colors = [
            NSColor(calibratedRed: 0.055, green: 0.075, blue: 0.15, alpha: 1).cgColor,
            NSColor(calibratedRed: 0.11, green: 0.08, blue: 0.20, alpha: 1).cgColor,
            NSColor(calibratedRed: 0.065, green: 0.11, blue: 0.19, alpha: 1).cgColor,
        ] as CFArray
        let space = CGColorSpaceCreateDeviceRGB()
        guard let gradient = CGGradient(colorsSpace: space, colors: colors, locations: [0, 0.55, 1]) else { return }
        cg.drawLinearGradient(
            gradient,
            start: CGPoint(x: 0, y: height),
            end: CGPoint(x: width, y: 0),
            options: []
        )
    }

    private static func drawHeader(width: CGFloat, height: CGFloat, character: Character) {
        let titleAttributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 28, weight: .heavy),
            .foregroundColor: NSColor(calibratedRed: 1.0, green: 0.83, blue: 0.23, alpha: 1),
        ]
        ("Pokekute" as NSString).draw(at: CGPoint(x: 24, y: height - 48), withAttributes: titleAttributes)
        let subtitleAttributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 13, weight: .medium),
            .foregroundColor: NSColor(calibratedRed: 0.80, green: 0.84, blue: 0.93, alpha: 1),
        ]
        let subtitle = "\(character.name) · \(character.width)×\(character.height) pixel art · every clip and frame"
        (subtitle as NSString).draw(at: CGPoint(x: 25, y: height - 70), withAttributes: subtitleAttributes)
    }

    private static func drawFooter(character: Character) {
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 11, weight: .medium),
            .foregroundColor: NSColor(calibratedWhite: 0.65, alpha: 1),
        ]
        let footer: String
        if character.id == CharacterLibrary.builtInID {
            footer = "Built-in character generated by PikachuArt — replaceable with a .pokechar bundle"
        } else {
            footer = "\(character.name) · custom .pokechar character rendered by Pokekute"
        }
        (footer as NSString).draw(at: CGPoint(x: 24, y: 14), withAttributes: attributes)
    }

    enum ExportError: Error, LocalizedError {
        case bitmapCreationFailed
        case pngEncodingFailed

        var errorDescription: String? {
            switch self {
            case .bitmapCreationFailed: return "Could not create a bitmap for export."
            case .pngEncodingFailed: return "Could not encode the exported PNG."
            }
        }
    }
}
