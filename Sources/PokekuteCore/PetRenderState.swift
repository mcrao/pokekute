import Foundation

/// What the overlay should draw for one tick. Pure data, no AppKit types.
public struct PetRenderState: Equatable, Sendable {
    public let clip: ClipKind
    public let frameIndex: Int
    public let isSleeping: Bool
    public let isFrenzied: Bool
    public let isTyping: Bool
    public let isOneShot: Bool

    public init(clip: ClipKind, frameIndex: Int, isSleeping: Bool, isFrenzied: Bool, isTyping: Bool, isOneShot: Bool) {
        self.clip = clip
        self.frameIndex = frameIndex
        self.isSleeping = isSleeping
        self.isFrenzied = isFrenzied
        self.isTyping = isTyping
        self.isOneShot = isOneShot
    }
}
