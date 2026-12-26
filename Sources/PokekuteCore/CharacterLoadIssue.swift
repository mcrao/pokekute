import Foundation

public struct CharacterLoadIssue: Equatable, Hashable, Identifiable, Sendable {
    public let source: String
    public let message: String

    public init(source: String, message: String) {
        self.source = source
        self.message = message
    }

    public var id: String { "\(source)|\(message)" }
}
