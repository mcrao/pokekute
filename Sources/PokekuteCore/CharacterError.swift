import CoreGraphics
import Foundation

public enum CharacterError: Error, Equatable, LocalizedError {
    case unsupportedFormat(Int)
    case invalidID(String)
    case duplicateID(String)
    case unknownClip(String)
    case invalidName
    case invalidDimensions(width: Int, height: Int)
    case emptyPalette
    case tooManyColors(Int)
    case invalidPaletteKey(String)
    case invalidColor(key: String, value: String)
    case reservedPaletteKey(String)
    case invalidFrameName(String)
    case tooManyFrames(Int)
    case duplicateFrameName(String)
    case invalidFrameSize(width: Int, height: Int, pixelCount: Int)
    case rowCountMismatch(frame: String, expected: Int, actual: Int)
    case rowWidthMismatch(frame: String, row: Int, expected: Int, actual: Int)
    case unknownPaletteCharacter(frame: String, row: Int, character: String)
    case invalidFrameReference(animation: String, frame: String)
    case missingRequiredAnimation(String)
    case emptyAnimation(String)
    case tooManyAnimations(Int)
    case invalidDuration(animation: String, value: Double)
    case durationCountMismatch(animation: String, expected: Int, actual: Int)
    case duplicateAnimationFrame(animation: String, frame: String)
    case paletteIndexOutOfRange(frame: String, index: Int)
    case fileTooLarge(bytes: Int, limit: Int)

    public var errorDescription: String? {
        switch self {
        case .unsupportedFormat(let version):
            return "Unsupported formatVersion \(version). This version of Pokekute reads formatVersion 1."
        case .invalidID(let id):
            return "Invalid character id \"\(id)\". Use 2–32 lowercase letters, digits, or hyphens, starting with a letter or digit."
        case .duplicateID(let id):
            return "Character id \"\(id)\" is already in use. Choose a unique id."
        case .unknownClip(let name):
            let valid = ClipKind.allCases.map(\.rawValue).joined(separator: ", ")
            return "Unknown animation \"\(name)\". Supported animations: \(valid)."
        case .invalidName:
            return "Character name must not be empty."
        case .invalidDimensions(let width, let height):
            return "Canvas \(width)×\(height) is outside the supported range of 8–64 pixels per side."
        case .emptyPalette:
            return "Palette is empty. Add at least one colour besides \".\"."
        case .tooManyColors(let count):
            return "Palette has \(count) colours; at most 32 colours (plus \".\" transparency) are supported."
        case .invalidPaletteKey(let key):
            return "Invalid palette key \"\(key)\". Keys must be one printable ASCII character and cannot be a space."
        case .invalidColor(let key, let value):
            return "Palette colour for \"\(key)\" is not a #RRGGBB or #RRGGBBAA hex value: \"\(value)\"."
        case .reservedPaletteKey(let key):
            return "Palette key \"\(key)\" is reserved for transparency."
        case .invalidFrameName(let name):
            return "Invalid frame name \"\(name)\". Use 1–40 letters, digits, hyphens, or underscores."
        case .tooManyFrames(let count):
            return "Character has \(count) frames; at most 96 are supported."
        case .duplicateFrameName(let name):
            return "Frame \"\(name)\" is defined more than once."
        case .invalidFrameSize(let width, let height, let pixelCount):
            return "Frame buffer \(width)×\(height) does not match its \(pixelCount) pixels."
        case .rowCountMismatch(let frame, let expected, let actual):
            return "Frame \"\(frame)\" has \(actual) rows; canvas height is \(expected)."
        case .rowWidthMismatch(let frame, let row, let expected, let actual):
            return "Frame \"\(frame)\" row \(row + 1) has \(actual) characters; canvas width is \(expected)."
        case .unknownPaletteCharacter(let frame, let row, let character):
            return "Frame \"\(frame)\" row \(row + 1) uses \"\(character)\", which is not in the palette."
        case .invalidFrameReference(let animation, let frame):
            return "Animation \"\(animation)\" references unknown frame \"\(frame)\"."
        case .missingRequiredAnimation(let name):
            return "Required animation \"\(name)\" is missing."
        case .emptyAnimation(let name):
            return "Animation \"\(name)\" has no frames."
        case .tooManyAnimations(let count):
            return "Character defines \(count) animations; at most \(ClipKind.allCases.count) are supported."
        case .invalidDuration(let animation, let value):
            return "Animation \"\(animation)\" has an invalid frame duration \(value) ms; durations must be greater than 0 and at most 5000 ms."
        case .durationCountMismatch(let animation, let expected, let actual):
            return "Animation \"\(animation)\" lists \(actual) durations for \(expected) frames."
        case .duplicateAnimationFrame(let animation, let frame):
            return "Animation \"\(animation)\" lists frame \"\(frame)\" more than once."
        case .paletteIndexOutOfRange(let frame, let index):
            return "Frame \"\(frame)\" uses palette index \(index), but the palette has fewer colours."
        case .fileTooLarge(let bytes, let limit):
            return "character.json is \(bytes) bytes; the limit is \(limit) bytes."
        }
    }
}
