import Foundation

/// A complete, validated character: art, palette, and semantic animation clips.
public struct Character: Equatable, Sendable {
    public static let supportedFormatVersion = 1
    public static let dimensionRange = 8...64
    public static let maximumFrames = 96
    public static let maximumColors = 32

    public let id: String
    public let name: String
    public let author: String
    public let summary: String
    public let width: Int
    public let height: Int
    public let palette: PixelPalette
    public let frames: [SpriteFrame]
    public let clips: [ClipKind: AnimationClip]

    public init(
        id: String,
        name: String,
        author: String = "",
        summary: String = "",
        width: Int,
        height: Int,
        palette: PixelPalette,
        frames: [SpriteFrame],
        clips: [ClipKind: AnimationClip]
    ) throws {
        guard Self.isValidID(id) else { throw CharacterError.invalidID(id) }
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw CharacterError.invalidName }
        guard Self.dimensionRange.contains(width), Self.dimensionRange.contains(height) else {
            throw CharacterError.invalidDimensions(width: width, height: height)
        }
        guard width == height else { throw CharacterError.nonSquareCanvas(width: width, height: height) }
        guard palette.count >= 2 else { throw CharacterError.emptyPalette }
        guard palette.count <= Self.maximumColors + 1 else { throw CharacterError.tooManyColors(palette.count - 1) }
        guard frames.count <= Self.maximumFrames else { throw CharacterError.tooManyFrames(frames.count) }
        guard !frames.isEmpty else { throw CharacterError.noFrames }

        for (frameIndex, frame) in frames.enumerated() {
            guard frame.width == width, frame.height == height else {
                throw CharacterError.invalidFrameSize(width: frame.width, height: frame.height, pixelCount: frame.pixels.count)
            }
            if let bad = frame.pixels.firstIndex(where: { Int($0) >= palette.count }) {
                throw CharacterError.paletteIndexOutOfRange(frame: "frame-\(frameIndex)", index: Int(frame.pixels[bad]))
            }
        }

        for kind in clips.keys.sorted(by: { $0.rawValue < $1.rawValue }) {
            guard let clip = clips[kind] else { continue }
            guard !clip.frameIndices.isEmpty, !clip.frameDurations.isEmpty else {
                throw CharacterError.emptyAnimation(kind.rawValue)
            }
            guard clip.frameIndices.count == clip.frameDurations.count else {
                throw CharacterError.durationCountMismatch(
                    animation: kind.rawValue,
                    expected: clip.frameIndices.count,
                    actual: clip.frameDurations.count
                )
            }
            for duration in clip.frameDurations where !(duration > 0 && duration <= 5) {
                throw CharacterError.invalidDuration(animation: kind.rawValue, value: duration * 1000)
            }
            for frameIndex in clip.frameIndices where !frames.indices.contains(frameIndex) {
                throw CharacterError.invalidFrameReference(animation: kind.rawValue, frame: "frame-\(frameIndex)")
            }
            var seen: Set<Int> = []
            for frameIndex in clip.frameIndices where !seen.insert(frameIndex).inserted {
                throw CharacterError.duplicateAnimationFrame(animation: kind.rawValue, frame: "frame-\(frameIndex)")
            }
        }
        guard clips[.idle] != nil else { throw CharacterError.missingRequiredAnimation(ClipKind.idle.rawValue) }

        self.id = id
        self.name = name
        self.author = author
        self.summary = summary
        self.width = width
        self.height = height
        self.palette = palette
        self.frames = frames
        self.clips = clips
    }

    public static func isValidID(_ id: String) -> Bool {
        guard (2...32).contains(id.count) else { return false }
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyz0123456789-")
        guard id.unicodeScalars.allSatisfy({ allowed.contains($0) }) else { return false }
        guard let first = id.unicodeScalars.first, CharacterSet.alphanumerics.contains(first) else { return false }
        guard !id.hasSuffix("-") else { return false }
        return true
    }

    /// True when the character defines `kind` directly (without falling back).
    func hasClip(_ kind: ClipKind) -> Bool {
        clips[kind] != nil
    }

    /// Resolves a semantic clip, applying documented fallbacks for missing clips.
    public func resolvedClip(for kind: ClipKind) -> ResolvedClip {
        if let clip = clips[kind] {
            return ResolvedClip(kind: kind, frameIndices: clip.frameIndices, durations: clip.frameDurations, loops: kind.isLooping)
        }
        if kind.isLooping {
            for fallback in kind.fallbackChain {
                if let clip = clips[fallback] {
                    return ResolvedClip(kind: kind, frameIndices: clip.frameIndices, durations: clip.frameDurations, loops: true)
                }
            }
        } else {
            let firstIdleFrame = clips[.idle]?.frameIndices.first ?? 0
            let frame = kind.fallbackChain.lazy.compactMap { clips[$0]?.frameIndices.first }.first ?? firstIdleFrame
            return ResolvedClip(kind: kind, frameIndices: [frame], durations: [kind.oneShotDuration], loops: false)
        }
        return ResolvedClip(kind: .idle, frameIndices: [0], durations: [1], loops: true)
    }

    /// Convenience wrapper around `resolvedClip(for:)` sampled at `elapsed` seconds.
    func frameIndex(for kind: ClipKind, elapsed: TimeInterval) -> (frameIndex: Int, finished: Bool) {
        resolvedClip(for: kind).frameIndex(at: elapsed)
    }
}
