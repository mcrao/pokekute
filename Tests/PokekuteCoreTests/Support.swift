import Foundation
import Testing
@testable import PokekuteCore

enum Fixtures {
    static let red = PixelColor(hex: "#FF0000")!
    static let blue = PixelColor(hex: "#0000FF")!
    static let palette = PixelPalette(colors: [.clear, red, blue])

    static func frame(width: Int = 8, height: Int = 8, pixels: [UInt8]? = nil) throws -> SpriteFrame {
        try SpriteFrame(width: width, height: height, pixels: pixels ?? [UInt8](repeating: 1, count: width * height))
    }

    static func minimalCharacter(
        id: String = "mini",
        name: String = "Mini",
        frames: [SpriteFrame]? = nil,
        clips: [ClipKind: AnimationClip]? = nil
    ) throws -> Character {
        let sprite = try frame()
        let allFrames = frames ?? [sprite]
        let allClips = clips ?? [.idle: AnimationClip(frameIndices: [0], frameDurations: [0.5])]
        return try Character(
            id: id,
            name: name,
            width: sprite.width,
            height: sprite.height,
            palette: palette,
            frames: allFrames,
            clips: allClips
        )
    }

    /// A valid 8×8 character.json document as a mutable dictionary.
    static func rawJSONDictionary() -> [String: Any] {
        [
            "formatVersion": 1,
            "id": "mini",
            "name": "Mini",
            "author": "Tests",
            "summary": "A tiny test character.",
            "canvas": ["width": 8, "height": 8],
            "palette": ["R": "#FF0000", "B": "#0000FF"],
            "frames": [
                "idle-0": [
                    "........",
                    "..RRRR..",
                    "..RRRR..",
                    "........",
                    "........",
                    "..BBBB..",
                    "..BBBB..",
                    "........",
                ],
                "idle-1": [
                    "........",
                    "........",
                    "..RRRR..",
                    "..RRRR..",
                    "..BBBB..",
                    "..BBBB..",
                    "........",
                    "........",
                ],
            ],
            "animations": [
                "idle": ["frames": ["idle-0", "idle-1"], "frameDurationMs": [250, 250]],
            ],
        ]
    }

    static func jsonData(_ object: Any) throws -> Data {
        try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
    }

    static func validJSONData() throws -> Data {
        try jsonData(rawJSONDictionary())
    }
}

extension CharacterImportError {
    var characterError: CharacterError? {
        if case .invalidCharacter(let error) = self { return error }
        return nil
    }
}
