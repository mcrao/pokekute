import Foundation

/// Turns a regular image into a validated `.pokechar` character document.
///
/// The input is unpremultiplied RGBA with top-left origin. Transparent pixels are kept as-is; for
/// fully opaque images the uniform border background is flood-filled away. The visible sprite is
/// trimmed, fitted into a 48×48 canvas, reduced to at most 31 colours, and given a two-frame idle
/// bob so even a still image feels alive. The output is ordinary `character.json` data.
public enum ImageCharacterImporter {
    public static let maximumSourceDimension = 2048
    public static let canvasSide = 48
    public static let contentSide = 44
    public static let maximumImportedColors = 31
    private static let backgroundTolerance = 32

    private struct Sample {
        let r: UInt8
        let g: UInt8
        let b: UInt8
        let count: Int
    }

    private struct RGBA {
        let r: UInt8
        let g: UInt8
        let b: UInt8
        let a: UInt8

        var isOpaque: Bool { a >= 128 }

        func isSimilar(to other: RGBA) -> Bool {
            let dr = abs(Int(r) - Int(other.r))
            let dg = abs(Int(g) - Int(other.g))
            let db = abs(Int(b) - Int(other.b))
            return max(dr, max(dg, db)) <= ImageCharacterImporter.backgroundTolerance
        }
    }

    public static func characterJSON(
        rgba: [UInt8],
        width: Int,
        height: Int,
        id: String,
        name: String,
        author: String = "",
        summary: String = ""
    ) throws -> Data {
        guard width > 0, height > 0 else {
            throw CharacterImageImportError.invalidDimensions(width: width, height: height)
        }
        guard width <= maximumSourceDimension, height <= maximumSourceDimension else {
            throw CharacterImageImportError.imageTooLarge(width: width, height: height)
        }
        guard rgba.count == width * height * 4 else {
            throw CharacterImageImportError.pixelCountMismatch(expected: width * height * 4, actual: rgba.count)
        }
        guard Character.isValidID(id) else { throw CharacterImageImportError.invalidID(id) }
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { throw CharacterImageImportError.invalidName }

        var pixels = decodePixels(rgba, width: width, height: height)
        let hasTransparency = pixels.contains { $0.a < 128 }
        if !hasTransparency {
            pixels = removeBorderBackground(pixels, width: width, height: height)
        }

        let grid = try makeCanvas(from: pixels, width: width, height: height)
        let opaquePixels: [RGBA] = grid.flatMap { row in row.compactMap { $0 } }
        let palette = quantize(opaquePixels)
        let indexed = grid.map { row in row.map { pixel -> UInt8 in
            guard let pixel else { return 0 }
            return palette.index(of: pixel)
        } }
        let json = try makeJSON(indexed: indexed, colors: palette.colors, id: id, name: trimmedName,
                                author: author, summary: summary)
        return json
    }

    /// Builds a valid id from a file name such as "My Pet!.png" → "my-pet".
    public static func suggestedID(fromFileName fileName: String) -> String {
        let stem = (fileName as NSString).deletingPathExtension
        var slug = ""
        var lastWasHyphen = false
        for scalar in stem.lowercased().unicodeScalars {
            let isLetter = (scalar.value >= 97 && scalar.value <= 122) || (scalar.value >= 48 && scalar.value <= 57)
            if isLetter {
                slug.unicodeScalars.append(scalar)
                lastWasHyphen = false
            } else if !lastWasHyphen && !slug.isEmpty {
                slug.append("-")
                lastWasHyphen = true
            }
        }
        while slug.hasSuffix("-") { slug.removeLast() }
        if slug.count > 32 { slug = String(slug.prefix(32)) }
        while slug.hasSuffix("-") { slug.removeLast() }
        if slug.count < 2 || !Character.isValidID(slug) {
            slug = "custom-pet"
        }
        return slug
    }

    /// Appends "-2", "-3", … until the id does not collide with an existing character.
    public static func uniqueID(base: String, existing: Set<String>) -> String {
        guard existing.contains(base) else { return base }
        var suffix = 2
        while true {
            let tail = "-\(suffix)"
            let room = max(2, 32 - tail.count)
            var stem = String(base.prefix(room))
            while stem.hasSuffix("-") { stem.removeLast() }
            let candidate = stem + tail
            if !existing.contains(candidate) { return candidate }
            suffix += 1
        }
    }

    /// Readable display name from a file name: "my_pet.png" → "My pet".
    public static func displayName(fromFileName fileName: String) -> String {
        let stem = (fileName as NSString).deletingPathExtension
        let spaced = stem.replacingOccurrences(of: "_", with: " ").replacingOccurrences(of: "-", with: " ")
        let trimmed = spaced.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Custom Character" : trimmed
    }

    // MARK: - Source pixels

    private static func decodePixels(_ rgba: [UInt8], width: Int, height: Int) -> [RGBA] {
        var pixels: [RGBA] = []
        pixels.reserveCapacity(width * height)
        for index in 0..<(width * height) {
            let offset = index * 4
            let alpha = rgba[offset + 3]
            pixels.append(RGBA(r: rgba[offset], g: rgba[offset + 1], b: rgba[offset + 2], a: alpha))
        }
        return pixels
    }

    /// Flood-fills the border background on fully opaque images, leaving the subject opaque.
    /// The background must also wrap the corners; images without a plain backdrop are kept intact
    /// rather than having pieces of the subject erased. If removal would empty the image (for
    /// example a solid square), the original pixels are kept.
    private static func removeBorderBackground(_ source: [RGBA], width: Int, height: Int) -> [RGBA] {
        guard let background = dominantBorderColor(source, width: width, height: height) else { return source }
        let cornerIndices = [0, width - 1, (height - 1) * width, width * height - 1]
        let agreeingCorners = cornerIndices.filter { source[$0].isSimilar(to: background) }.count
        guard agreeingCorners >= 3 else { return source }

        var pixels = source.map { RGBA(r: $0.r, g: $0.g, b: $0.b, a: $0.a < 128 ? $0.a : 255) }
        var visited = [Bool](repeating: false, count: pixels.count)
        var stack: [Int] = []
        stack.reserveCapacity(width * height / 4)

        func visit(_ index: Int) {
            guard !visited[index] else { return }
            visited[index] = true
            guard pixels[index].isSimilar(to: background) else { return }
            pixels[index] = RGBA(r: 0, g: 0, b: 0, a: 0)
            stack.append(index)
        }
        for x in 0..<width {
            visit(x)
            visit((height - 1) * width + x)
        }
        for y in 0..<height {
            visit(y * width)
            visit(y * width + width - 1)
        }
        while let index = stack.popLast() {
            let x = index % width
            let y = index / width
            if x > 0 { visit(index - 1) }
            if x + 1 < width { visit(index + 1) }
            if y > 0 { visit(index - width) }
            if y + 1 < height { visit(index + width) }
        }
        guard pixels.contains(where: \.isOpaque) else { return source }
        return pixels
    }

    private static func dominantBorderColor(_ pixels: [RGBA], width: Int, height: Int) -> RGBA? {
        var counts: [UInt32: (count: Int, pixel: RGBA)] = [:]
        func record(_ index: Int) {
            let pixel = pixels[index]
            let key = UInt32(pixel.r) << 16 | UInt32(pixel.g) << 8 | UInt32(pixel.b)
            let existing = counts[key]
            counts[key] = ((existing?.count ?? 0) + 1, existing?.pixel ?? pixel)
        }
        for x in 0..<width {
            record(x)
            record((height - 1) * width + x)
        }
        for y in 0..<height {
            record(y * width)
            record(y * width + width - 1)
        }
        let best = counts.max { lhs, rhs in
            lhs.value.count == rhs.value.count ? lhs.key > rhs.key : lhs.value.count < rhs.value.count
        }
        return best?.value.pixel
    }

    // MARK: - Fit to canvas

    private static func makeCanvas(from pixels: [RGBA], width: Int, height: Int) throws -> [[RGBA?]] {
        var minX = width
        var minY = height
        var maxX = -1
        var maxY = -1
        for y in 0..<height {
            for x in 0..<width where pixels[y * width + x].isOpaque {
                minX = min(minX, x)
                minY = min(minY, y)
                maxX = max(maxX, x)
                maxY = max(maxY, y)
            }
        }
        guard maxX >= minX, maxY >= minY else { throw CharacterImageImportError.noVisiblePixels }
        let sourceWidth = maxX - minX + 1
        let sourceHeight = maxY - minY + 1
        let scale = min(Double(contentSide) / Double(sourceWidth), Double(contentSide) / Double(sourceHeight))
        let targetWidth = max(1, min(contentSide, Int((Double(sourceWidth) * scale).rounded())))
        let targetHeight = max(1, min(contentSide, Int((Double(sourceHeight) * scale).rounded())))
        let offsetX = (canvasSide - targetWidth) / 2
        let offsetY = (canvasSide - targetHeight) / 2

        var canvas = [[RGBA?]](repeating: [RGBA?](repeating: nil, count: canvasSide), count: canvasSide)
        if Double(targetWidth) < Double(sourceWidth) - 0.001 || Double(targetHeight) < Double(sourceHeight) - 0.001 {
            let sampled = areaResample(pixels, width: width, box: (minX, minY, sourceWidth, sourceHeight),
                                       targetWidth: targetWidth, targetHeight: targetHeight)
            for y in 0..<targetHeight {
                for x in 0..<targetWidth where sampled[y * targetWidth + x].isOpaque {
                    canvas[offsetY + y][offsetX + x] = sampled[y * targetWidth + x]
                }
            }
        } else {
            // Upscaling or matching size: nearest-neighbour keeps original pixel-art edges crisp.
            for y in 0..<targetHeight {
                let sy = min(maxY, minY + Int((Double(y) + 0.5) * Double(sourceHeight) / Double(targetHeight)))
                for x in 0..<targetWidth {
                    let sx = min(maxX, minX + Int((Double(x) + 0.5) * Double(sourceWidth) / Double(targetWidth)))
                    let pixel = pixels[sy * width + sx]
                    if pixel.isOpaque { canvas[offsetY + y][offsetX + x] = pixel }
                }
            }
        }
        return canvas
    }

    /// Box-filter resample of the trimmed region. Pixels with little opaque coverage become transparent.
    private static func areaResample(
        _ source: [RGBA],
        width: Int,
        box: (x: Int, y: Int, width: Int, height: Int),
        targetWidth: Int,
        targetHeight: Int
    ) -> [RGBA] {
        var output: [RGBA] = []
        output.reserveCapacity(targetWidth * targetHeight)
        for targetY in 0..<targetHeight {
            let y0 = Double(box.y) + Double(targetY) * Double(box.height) / Double(targetHeight)
            let y1 = Double(box.y) + Double(targetY + 1) * Double(box.height) / Double(targetHeight)
            for targetX in 0..<targetWidth {
                let x0 = Double(box.x) + Double(targetX) * Double(box.width) / Double(targetWidth)
                let x1 = Double(box.x) + Double(targetX + 1) * Double(box.width) / Double(targetWidth)
                var red = 0.0
                var green = 0.0
                var blue = 0.0
                var coverage = 0.0
                var total = 0.0
                let firstY = max(box.y, Int(floor(y0)))
                let lastY = min(box.y + box.height - 1, Int(ceil(y1)) - 1)
                let firstX = max(box.x, Int(floor(x0)))
                let lastX = min(box.x + box.width - 1, Int(ceil(x1)) - 1)
                if firstY <= lastY && firstX <= lastX {
                    for sy in firstY...lastY {
                        let wy = min(y1, Double(sy + 1)) - max(y0, Double(sy))
                        for sx in firstX...lastX {
                            let wx = min(x1, Double(sx + 1)) - max(x0, Double(sx))
                            let weight = max(0, wx) * max(0, wy)
                            total += weight
                            let pixel = source[sy * width + sx]
                            if pixel.isOpaque {
                                coverage += weight
                                red += Double(pixel.r) * weight
                                green += Double(pixel.g) * weight
                                blue += Double(pixel.b) * weight
                            }
                        }
                    }
                }
                if total > 0, coverage / total >= 0.35 {
                    output.append(RGBA(
                        r: UInt8(min(255, max(0, Int((red / coverage).rounded())))),
                        g: UInt8(min(255, max(0, Int((green / coverage).rounded())))),
                        b: UInt8(min(255, max(0, Int((blue / coverage).rounded())))),
                        a: 255
                    ))
                } else {
                    output.append(RGBA(r: 0, g: 0, b: 0, a: 0))
                }
            }
        }
        return output
    }

    // MARK: - Palette

    private struct QuantizedPalette {
        let colors: [RGBA]
        private let lookup: [UInt32: UInt8]

        init(colors: [RGBA]) {
            self.colors = colors
            var lookup: [UInt32: UInt8] = [:]
            for color in colors {
                let key = UInt32(color.r) << 16 | UInt32(color.g) << 8 | UInt32(color.b)
                if lookup[key] == nil {
                    // Index into the full palette including transparent slot 0.
                    lookup[key] = UInt8((colors.firstIndex { $0.r == color.r && $0.g == color.g && $0.b == color.b } ?? 0) + 1)
                }
            }
            self.lookup = lookup
        }

        func index(of pixel: RGBA) -> UInt8 {
            let key = UInt32(pixel.r) << 16 | UInt32(pixel.g) << 8 | UInt32(pixel.b)
            if let exact = lookup[key] { return exact }
            var best = 0
            var bestDistance = Int.max
            for (offset, color) in colors.enumerated() {
                let dr = Int(color.r) - Int(pixel.r)
                let dg = Int(color.g) - Int(pixel.g)
                let db = Int(color.b) - Int(pixel.b)
                let distance = dr * dr + dg * dg + db * db
                if distance < bestDistance {
                    bestDistance = distance
                    best = offset
                }
            }
            return UInt8(best + 1)
        }
    }

    private static func quantize(_ pixels: [RGBA]) -> QuantizedPalette {
        var counts: [UInt32: (r: UInt8, g: UInt8, b: UInt8, count: Int)] = [:]
        for pixel in pixels {
            let key = UInt32(pixel.r) << 16 | UInt32(pixel.g) << 8 | UInt32(pixel.b)
            let current = counts[key]
            counts[key] = (pixel.r, pixel.g, pixel.b, (current?.count ?? 0) + 1)
        }
        let entries = counts.keys.sorted().compactMap { key -> Sample? in
            guard let value = counts[key] else { return nil }
            return Sample(r: value.r, g: value.g, b: value.b, count: value.count)
        }
        guard entries.count > maximumImportedColors else {
            return QuantizedPalette(colors: entries.map { RGBA(r: $0.r, g: $0.g, b: $0.b, a: 255) })
        }

        var boxes: [[Sample]] = [entries]
        while boxes.count < maximumImportedColors {
            guard let candidate = boxes.enumerated()
                .filter({ $0.element.count > 1 })
                .max(by: { boxRange($0.element) == boxRange($1.element)
                    ? $0.offset > $1.offset
                    : boxRange($0.element) < boxRange($1.element) })
            else { break }
            guard let split = splitBox(candidate.element) else { break }
            boxes[candidate.offset] = split.0
            boxes.append(split.1)
        }
        let colors = boxes.map { box -> RGBA in
            var total = 0
            var red = 0
            var green = 0
            var blue = 0
            for sample in box {
                total += sample.count
                red += Int(sample.r) * sample.count
                green += Int(sample.g) * sample.count
                blue += Int(sample.b) * sample.count
            }
            guard total > 0 else { return RGBA(r: 0, g: 0, b: 0, a: 255) }
            return RGBA(
                r: UInt8((red + total / 2) / total),
                g: UInt8((green + total / 2) / total),
                b: UInt8((blue + total / 2) / total),
                a: 255
            )
        }
        .sorted { ($0.r, $0.g, $0.b) < ($1.r, $1.g, $1.b) }
        return QuantizedPalette(colors: colors)
    }

    private static func boxRange(_ box: [Sample]) -> Int {
        var minR = 255, minG = 255, minB = 255
        var maxR = 0, maxG = 0, maxB = 0
        for sample in box {
            minR = min(minR, Int(sample.r)); maxR = max(maxR, Int(sample.r))
            minG = min(minG, Int(sample.g)); maxG = max(maxG, Int(sample.g))
            minB = min(minB, Int(sample.b)); maxB = max(maxB, Int(sample.b))
        }
        return max(maxR - minR, max(maxG - minG, maxB - minB))
    }

    private static func splitBox(_ box: [Sample]) -> ([Sample], [Sample])? {
        var minR = 255, minG = 255, minB = 255
        var maxR = 0, maxG = 0, maxB = 0
        for sample in box {
            minR = min(minR, Int(sample.r)); maxR = max(maxR, Int(sample.r))
            minG = min(minG, Int(sample.g)); maxG = max(maxG, Int(sample.g))
            minB = min(minB, Int(sample.b)); maxB = max(maxB, Int(sample.b))
        }
        let channel = max(maxR - minR, max(maxG - minG, maxB - minB)) == maxR - minR ? 0
            : (maxG - minG >= maxB - minB ? 1 : 2)
        let sorted = box.sorted { lhs, rhs in
            let left = channel == 0 ? lhs.r : (channel == 1 ? lhs.g : lhs.b)
            let right = channel == 0 ? rhs.r : (channel == 1 ? rhs.g : rhs.b)
            if left != right { return left < right }
            return (lhs.r, lhs.g, lhs.b) < (rhs.r, rhs.g, rhs.b)
        }
        let total = sorted.reduce(0) { $0 + $1.count }
        guard total > 1 else { return nil }
        var running = 0
        var splitIndex = 1
        for index in 0..<(sorted.count - 1) {
            running += sorted[index].count
            splitIndex = index + 1
            if running * 2 >= total { break }
        }
        guard splitIndex > 0, splitIndex < sorted.count else { return nil }
        return (Array(sorted[..<splitIndex]), Array(sorted[splitIndex...]))
    }

    // MARK: - JSON document

    private static func makeJSON(
        indexed: [[UInt8]],
        colors: [RGBA],
        id: String,
        name: String,
        author: String,
        summary: String
    ) throws -> Data {
        let keys: [Swift.Character] = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZabcde")
        guard colors.count <= keys.count else { throw CharacterImageImportError.noVisiblePixels }
        var palette: [String: String] = [:]
        for (offset, color) in colors.enumerated() {
            palette[String(keys[offset])] = String(format: "#%02X%02X%02X", color.r, color.g, color.b)
        }

        var lifted = indexed
        for y in 0..<(canvasSide - 1) {
            lifted[y] = indexed[y + 1]
        }
        lifted[canvasSide - 1] = [UInt8](repeating: 0, count: canvasSide)
        let frames: [[[UInt8]]] = indexed == lifted ? [indexed] : [indexed, lifted]

        func rows(_ grid: [[UInt8]]) -> [String] {
            grid.map { row in
                String(row.map { index -> Swift.Character in
                    index == 0 ? Swift.Character(".") : keys[Int(index) - 1]
                })
            }
        }
        var frameDictionary: [String: [String]] = [:]
        var frameNames: [String] = []
        for (offset, frame) in frames.enumerated() {
            let frameName = "idle-\(offset)"
            frameDictionary[frameName] = rows(frame)
            frameNames.append(frameName)
        }
        let durations = frames.count == 1 ? [500] : [560, 440]

        var document: [String: Any] = [
            "formatVersion": Character.supportedFormatVersion,
            "id": id,
            "name": name,
            "canvas": ["width": canvasSide, "height": canvasSide],
            "palette": palette,
            "frames": frameDictionary,
            "animations": [
                "idle": ["frames": frameNames, "frameDurationMs": durations],
            ],
        ]
        if !author.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { document["author"] = author }
        if !summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { document["summary"] = summary }

        let data = try JSONSerialization.data(withJSONObject: document, options: [.prettyPrinted, .sortedKeys])
        return data + Data("\n".utf8)
    }
}
