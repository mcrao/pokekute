import CoreGraphics
import Foundation

/// A clip resolved against a character, including fallbacks, with absolute frame start times.
public struct ResolvedClip: Equatable, Sendable {
    public let kind: ClipKind
    public let frameIndices: [Int]
    public let starts: [TimeInterval]
    public let durations: [TimeInterval]
    public let totalDuration: TimeInterval
    public let loops: Bool

    public init(kind: ClipKind, frameIndices: [Int], durations: [TimeInterval], loops: Bool) {
        self.kind = kind
        self.frameIndices = frameIndices
        self.durations = durations
        self.loops = loops
        var cursor: TimeInterval = 0
        var starts: [TimeInterval] = []
        for duration in durations {
            starts.append(cursor)
            cursor += duration
        }
        self.starts = starts
        self.totalDuration = cursor
    }

    /// Returns the frame to show at `elapsed` seconds into the clip and whether a one-shot has finished.
    public func frameIndex(at elapsed: TimeInterval) -> (frameIndex: Int, finished: Bool) {
        guard let firstFrame = frameIndices.first, let lastFrame = frameIndices.last, totalDuration > 0 else {
            return (0, true)
        }
        // Compare with a tiny tolerance so accumulated floating-point error in frame boundaries
        // (for example 0.1 + 0.2) does not hold the previous frame for an extra instant or skip
        // the wrap at the end of a loop.
        let epsilon = 1e-9
        if loops {
            var raw = elapsed.truncatingRemainder(dividingBy: totalDuration)
            if raw < 0 { raw += totalDuration }
            if raw >= totalDuration - epsilon { raw = 0 }
            let time = raw + epsilon
            for index in durations.indices.reversed() where starts[index] <= time {
                return (frameIndices[index], false)
            }
            return (firstFrame, false)
        }
        let time = max(0, elapsed) + epsilon
        if time >= totalDuration {
            return (lastFrame, true)
        }
        for index in durations.indices.reversed() where starts[index] <= time {
            return (frameIndices[index], false)
        }
        return (firstFrame, false)
    }
}
