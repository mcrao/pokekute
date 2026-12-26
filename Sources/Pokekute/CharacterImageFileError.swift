import Foundation

enum CharacterImageFileError: Error, Equatable, LocalizedError {
    case unreadableImage(String)
    case unavailableCharactersFolder
    case writeFailed(String)
    case characterDidNotLoad(String)

    var errorDescription: String? {
        switch self {
        case .unreadableImage(let reason):
            return "Could not read that image: \(reason)"
        case .unavailableCharactersFolder:
            return "The custom Characters folder is not available."
        case .writeFailed(let reason):
            return "Could not save the character: \(reason)"
        case .characterDidNotLoad(let id):
            return "The character was saved as \(id).pokechar but could not be loaded."
        }
    }
}
