import Foundation

public enum CharacterImportError: Error, Equatable, LocalizedError {
    case unreadableFile(String)
    case fileTooLarge(bytes: Int, limit: Int)
    case invalidJSON(String)
    case invalidCharacter(CharacterError)

    public var errorDescription: String? {
        switch self {
        case .unreadableFile(let reason):
            return "Could not read character.json: \(reason)"
        case .fileTooLarge(let bytes, let limit):
            return "character.json is \(bytes) bytes; the limit is \(limit) bytes."
        case .invalidJSON(let reason):
            return "character.json is not valid: \(reason)"
        case .invalidCharacter(let error):
            return error.errorDescription
        }
    }
}
