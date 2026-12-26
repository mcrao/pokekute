import Foundation

public struct CharacterLibrarySnapshot: Equatable, Sendable {
    public let characters: [Character]
    public let issues: [CharacterLoadIssue]

    public init(characters: [Character], issues: [CharacterLoadIssue]) {
        self.characters = characters
        self.issues = issues
    }
}
