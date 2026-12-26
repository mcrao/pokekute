import Foundation

/// Keyboard and mouse-button counts observed during one tick, plus whether any input happened at
/// all. `inputObserved` lets the nap timer stay accurate when reactions are switched off.
public struct PetActivity: Equatable, Sendable {
    public var keyPresses: Int
    public var mouseClicks: Int
    public var inputObserved: Bool

    public init(keyPresses: Int = 0, mouseClicks: Int = 0, inputObserved: Bool = false) {
        self.keyPresses = max(0, keyPresses)
        self.mouseClicks = max(0, mouseClicks)
        self.inputObserved = inputObserved
    }

    public static let none = PetActivity()
}
