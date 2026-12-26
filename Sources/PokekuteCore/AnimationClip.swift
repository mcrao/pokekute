import CoreGraphics
import Foundation

public struct AnimationClip: Equatable, Sendable {
    public let frameIndices: [Int]
    public let frameDurations: [TimeInterval]

    public init(frameIndices: [Int], frameDurations: [TimeInterval]) {
        self.frameIndices = frameIndices
        self.frameDurations = frameDurations
    }

    public var totalDuration: TimeInterval {
        frameDurations.reduce(0, +)
    }
}
