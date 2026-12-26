import Foundation

public enum CharacterImageImportError: Error, Equatable, LocalizedError {
    case invalidDimensions(width: Int, height: Int)
    case imageTooLarge(width: Int, height: Int)
    case pixelCountMismatch(expected: Int, actual: Int)
    case noVisiblePixels
    case invalidID(String)
    case invalidName

    public var errorDescription: String? {
        switch self {
        case .invalidDimensions(let width, let height):
            return "The image has invalid dimensions (\(width)×\(height))."
        case .imageTooLarge(let width, let height):
            return "The image is \(width)×\(height) pixels; the limit is \(ImageCharacterImporter.maximumSourceDimension) per side."
        case .pixelCountMismatch(let expected, let actual):
            return "The image pixel buffer has \(actual) bytes; expected \(expected)."
        case .noVisiblePixels:
            return "No character pixels were found. Use an image with a transparent or plain background and a visible sprite."
        case .invalidID(let id):
            return "\"\(id)\" is not a valid character id: use 2–32 lowercase letters, digits, or hyphens."
        case .invalidName:
            return "The character name cannot be blank."
        }
    }
}
