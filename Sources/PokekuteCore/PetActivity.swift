import Foundation

public struct PetActivity: Equatable, Sendable {
    public var keyPresses: Int
    public var mouseClicks: Int

    public init(keyPresses: Int = 0, mouseClicks: Int = 0) {
        self.keyPresses = max(0, keyPresses)
        self.mouseClicks = max(0, mouseClicks)
    }

    public static let none = PetActivity()
}
