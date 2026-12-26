import Foundation

/// Decodes and strictly validates a `character.json` document.
public enum CharacterJSONLoader {
    public static let maximumFileBytes = 512 * 1024

    public static func load(from url: URL) throws -> Character {
        let data: Data
        do {
            let values = try url.resourceValues(forKeys: [.fileSizeKey])
            if let size = values.fileSize, size > maximumFileBytes {
                throw CharacterImportError.fileTooLarge(bytes: size, limit: maximumFileBytes)
            }
            // Map rather than read so an oversized file cannot be copied into memory before the bound check.
            data = try Data(contentsOf: url, options: .mappedIfSafe)
        } catch let error as CharacterImportError {
            throw error
        } catch {
            throw CharacterImportError.unreadableFile(error.localizedDescription)
        }
        guard data.count <= maximumFileBytes else {
            throw CharacterImportError.fileTooLarge(bytes: data.count, limit: maximumFileBytes)
        }
        return try decode(data: data)
    }

    public static func decode(data: Data) throws -> Character {
        let raw: RawCharacter
        do {
            raw = try JSONDecoder().decode(RawCharacter.self, from: data)
        } catch let error as DecodingError {
            throw CharacterImportError.invalidJSON(describe(error))
        } catch {
            throw CharacterImportError.invalidJSON(error.localizedDescription)
        }

        guard let version = raw.formatVersion else {
            throw CharacterImportError.invalidJSON("missing formatVersion (expected 1)")
        }
        guard version == Character.supportedFormatVersion else {
            throw wrap(.unsupportedFormat(version))
        }
        guard let id = raw.id else {
            throw CharacterImportError.invalidJSON("missing id")
        }
        guard let name = raw.name else {
            throw CharacterImportError.invalidJSON("missing name")
        }
        guard let canvas = raw.canvas else {
            throw CharacterImportError.invalidJSON("missing canvas { width, height }")
        }
        guard Character.dimensionRange.contains(canvas.width), Character.dimensionRange.contains(canvas.height) else {
            throw wrap(.invalidDimensions(width: canvas.width, height: canvas.height))
        }
        guard canvas.width == canvas.height else {
            throw wrap(.nonSquareCanvas(width: canvas.width, height: canvas.height))
        }

        // Palette: "." means transparency and is index 0. Other keys are sorted for deterministic colours.
        var paletteKeys: [String] = []
        var paletteColors: [PixelColor] = [.clear]
        guard let rawPalette = raw.palette, !rawPalette.isEmpty else {
            throw wrap(.emptyPalette)
        }
        let sortedKeys = rawPalette.keys.sorted()
        guard sortedKeys.count <= Character.maximumColors + 1 else {
            throw wrap(.tooManyColors(sortedKeys.count - 1))
        }
        for key in sortedKeys {
            if key == "." {
                if (rawPalette[key] ?? nil) != nil {
                    throw wrap(.reservedPaletteKey("."))
                }
                continue
            }
            guard isValidPaletteKey(key) else {
                throw wrap(.invalidPaletteKey(key))
            }
            let rawHex: String? = rawPalette[key] ?? nil
            guard let hex = rawHex, let color = PixelColor(hex: hex) else {
                throw wrap(.invalidColor(key: key, value: rawHex ?? "null"))
            }
            guard paletteColors.count <= Character.maximumColors else {
                throw wrap(.tooManyColors(paletteColors.count))
            }
            paletteKeys.append(key)
            paletteColors.append(color)
        }
        guard paletteColors.count >= 2 else {
            throw wrap(.emptyPalette)
        }
        var paletteIndex: [Swift.Character: UInt8] = [:]
        for (offset, key) in paletteKeys.enumerated() {
            guard let character = key.first, key.count == 1 else {
                throw wrap(.invalidPaletteKey(key))
            }
            paletteIndex[character] = UInt8(offset + 1)
        }
        let palette = PixelPalette(colors: paletteColors)

        // Frames.
        guard let rawFrames = raw.frames, !rawFrames.isEmpty else {
            throw CharacterImportError.invalidJSON("missing frames")
        }
        guard rawFrames.count <= Character.maximumFrames else {
            throw wrap(.tooManyFrames(rawFrames.count))
        }
        let frameNames = rawFrames.keys.sorted()
        var frames: [SpriteFrame] = []
        var frameIndexByName: [String: Int] = [:]
        for frameName in frameNames {
            guard isValidFrameName(frameName) else {
                throw wrap(.invalidFrameName(frameName))
            }
            guard let rows = rawFrames[frameName] else { continue }
            guard rows.count == canvas.height else {
                throw wrap(.rowCountMismatch(frame: frameName, expected: canvas.height, actual: rows.count))
            }
            var pixels: [UInt8] = []
            pixels.reserveCapacity(canvas.width * canvas.height)
            for (rowIndex, row) in rows.enumerated() {
                let characters = Array(row)
                guard characters.count == canvas.width else {
                    throw wrap(.rowWidthMismatch(frame: frameName, row: rowIndex, expected: canvas.width, actual: characters.count))
                }
                for character in characters {
                    if character == "." {
                        pixels.append(0)
                    } else if let index = paletteIndex[character] {
                        pixels.append(index)
                    } else {
                        throw wrap(.unknownPaletteCharacter(frame: frameName, row: rowIndex, character: String(character)))
                    }
                }
            }
            guard let frame = try? SpriteFrame(width: canvas.width, height: canvas.height, pixels: pixels) else {
                throw wrap(.invalidFrameSize(width: canvas.width, height: canvas.height, pixelCount: pixels.count))
            }
            frameIndexByName[frameName] = frames.count
            frames.append(frame)
        }

        // Animations.
        guard let rawAnimations = raw.animations else {
            throw CharacterImportError.invalidJSON("missing animations")
        }
        guard !rawAnimations.isEmpty else {
            throw wrap(.missingRequiredAnimation(ClipKind.idle.rawValue))
        }
        guard rawAnimations.count <= ClipKind.allCases.count else {
            throw wrap(.tooManyAnimations(rawAnimations.count))
        }
        var clips: [ClipKind: AnimationClip] = [:]
        for animationName in rawAnimations.keys.sorted() {
            guard let animation = rawAnimations[animationName] else { continue }
            guard let kind = ClipKind(rawValue: animationName) else {
                throw wrap(.unknownClip(animationName))
            }
            guard let frameList = animation.frames, !frameList.isEmpty else {
                throw wrap(.emptyAnimation(animationName))
            }
            guard let durationsMs = animation.frameDurationMs, durationsMs.count == frameList.count else {
                throw wrap(.durationCountMismatch(
                    animation: animationName,
                    expected: frameList.count,
                    actual: animation.frameDurationMs?.count ?? 0
                ))
            }
            var indices: [Int] = []
            var seen: Set<String> = []
            var durations: [TimeInterval] = []
            for (offset, frameName) in frameList.enumerated() {
                guard let index = frameIndexByName[frameName] else {
                    throw wrap(.invalidFrameReference(animation: animationName, frame: frameName))
                }
                guard seen.insert(frameName).inserted else {
                    throw wrap(.duplicateAnimationFrame(animation: animationName, frame: frameName))
                }
                let milliseconds = durationsMs[offset]
                guard milliseconds.isFinite, milliseconds > 0, milliseconds <= 5000 else {
                    throw wrap(.invalidDuration(animation: animationName, value: milliseconds))
                }
                indices.append(index)
                durations.append(milliseconds / 1000)
            }
            clips[kind] = AnimationClip(frameIndices: indices, frameDurations: durations)
        }

        do {
            return try Character(
                id: id,
                name: name,
                author: raw.author ?? "",
                summary: raw.summary ?? "",
                width: canvas.width,
                height: canvas.height,
                palette: palette,
                frames: frames,
                clips: clips
            )
        } catch let error as CharacterError {
            throw wrap(error)
        }
    }

    private static func isValidPaletteKey(_ key: String) -> Bool {
        guard key.count == 1, let scalar = key.unicodeScalars.first else { return false }
        return (33...126).contains(scalar.value) && key != "."
    }

    private static func isValidFrameName(_ name: String) -> Bool {
        guard (1...40).contains(name.count) else { return false }
        let allowed = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_")
        return name.unicodeScalars.allSatisfy { allowed.contains($0) }
    }

    private static func wrap(_ error: CharacterError) -> CharacterImportError {
        .invalidCharacter(error)
    }

    private static func describe(_ error: DecodingError) -> String {
        switch error {
        case .keyNotFound(let key, _):
            return "missing field \"\(key.stringValue)\""
        case .typeMismatch(_, let context):
            return "wrong type at \(path(context.codingPath))"
        case .valueNotFound(_, let context):
            return "missing value at \(path(context.codingPath))"
        case .dataCorrupted(let context):
            return context.debugDescription
        @unknown default:
            return "decoding failed"
        }
    }

    private static func path(_ codingPath: [CodingKey]) -> String {
        let joined = codingPath.map(\.stringValue).joined(separator: ".")
        return joined.isEmpty ? "the top level" : joined
    }

    // MARK: - Raw JSON shapes

    private struct RawCharacter: Decodable {
        let formatVersion: Int?
        let id: String?
        let name: String?
        let author: String?
        let summary: String?
        let canvas: RawCanvas?
        let palette: [String: String?]?
        let frames: [String: [String]]?
        let animations: [String: RawAnimation]?
    }

    private struct RawCanvas: Decodable {
        let width: Int
        let height: Int
    }

    private struct RawAnimation: Decodable {
        let frames: [String]?
        let frameDurationMs: [Double]?
    }
}
