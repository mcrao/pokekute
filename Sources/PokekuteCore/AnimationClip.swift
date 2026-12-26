import Foundation

/// A clip's ordered frame indices and matching per-frame durations in seconds.
public struct AnimationClip: Equatable, Sendable {
    public let frameIndices: [Int]
    public let frameDurations: [TimeInterval]

    public init(frameIndices: [Int], frameDurations: [TimeInterval]) {
        self.frameIndices = frameIndices
        self.frameDurations = frameDurations
    }
}
