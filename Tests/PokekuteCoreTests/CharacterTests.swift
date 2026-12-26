import Testing
import Foundation
@testable import PokekuteCore

@Suite struct CharacterTests {
    // MARK: - Built-in Pikachu

    @Test
    func testBuiltInPikachuDefinesEveryDocumentedClip() {
        let pikachu = PikachuArt.character
        XCTAssertEqual(pikachu.id, "pikachu")
        XCTAssertEqual(pikachu.width, 48)
        XCTAssertEqual(pikachu.height, 48)
        for kind in ClipKind.allCases {
            XCTAssertTrue(pikachu.hasClip(kind), "Pikachu should define \(kind.rawValue)")
        }
        XCTAssertFalse(pikachu.frames.isEmpty)
        XCTAssertLessThanOrEqual(pikachu.frames.count, Character.maximumFrames)
    }

    @Test
    func testBuiltInPikachuFramesAreValidAndFullyUsed() {
        let pikachu = PikachuArt.character
        for (index, frame) in pikachu.frames.enumerated() {
            XCTAssertEqual(frame.width, 48, "frame \(index) width")
            XCTAssertEqual(frame.height, 48, "frame \(index) height")
            XCTAssertEqual(frame.pixels.count, 48 * 48)
            for pixel in frame.pixels {
                XCTAssertLessThan(Int(pixel), pikachu.palette.count)
            }
        }
        for kind in ClipKind.allCases {
            let clip = pikachu.resolvedClip(for: kind)
            XCTAssertFalse(clip.frameIndices.isEmpty, "\(kind.rawValue) has frames")
            XCTAssertEqual(Set(clip.frameIndices).count, clip.frameIndices.count, "\(kind.rawValue) repeats a frame")
            XCTAssertEqual(clip.frameIndices.count, clip.durations.count)
            XCTAssertEqual(clip.loops, kind.isLooping)
            for duration in clip.durations {
                XCTAssertGreaterThan(duration, 0)
            }
            for frameIndex in clip.frameIndices {
                XCTAssertTrue(pikachu.frames.indices.contains(frameIndex))
            }
        }
    }

    @Test
    func testBuiltInPikachuFramesDifferWithinAnimatedClips() {
        let pikachu = PikachuArt.character
        let idle = pikachu.resolvedClip(for: .idle)
        let idleFrames = Set(idle.frameIndices.map { pikachu.frames[$0] })
        XCTAssertGreaterThan(idleFrames.count, 1, "Idle should animate rather than show one static frame")
        for kind in [ClipKind.typing, .frenzy, .sleep, .cheer, .walk] {
            let frames = Set(pikachu.resolvedClip(for: kind).frameIndices.map { pikachu.frames[$0] })
            XCTAssertGreaterThan(frames.count, 1, "\(kind.rawValue) should animate")
        }
    }

    @Test
    func testBuiltInPikachuWalkIsAFourFrameSideProfileRunCycle() {
        let pikachu = PikachuArt.character
        let walk = pikachu.resolvedClip(for: .walk)
        XCTAssertEqual(walk.frameIndices.count, 4)
        XCTAssertEqual(Set(walk.frameIndices).count, 4, "Every run frame should be a distinct pose")
        XCTAssertEqual(walk.durations, [0.085, 0.075, 0.095, 0.075])

        let frames = walk.frameIndices.map { pikachu.frames[$0] }
        func opaqueBounds(_ frame: SpriteFrame) -> (minX: Int, maxX: Int, minY: Int, maxY: Int, count: Int) {
            var minX = 48, maxX = -1, minY = 48, maxY = -1, count = 0
            for y in 0..<48 {
                for x in 0..<48 where frame.index(x: x, y: y) != 0 {
                    minX = min(minX, x); maxX = max(maxX, x)
                    minY = min(minY, y); maxY = max(maxY, y)
                    count += 1
                }
            }
            return (minX, maxX, minY, maxY, count)
        }
        let bounds = frames.map(opaqueBounds)
        let stretches = bounds.map { $0.maxX - $0.minX }
        XCTAssertGreaterThan(stretches[2], stretches[0], "The airborne frame is stretched longer than the crouch")
        XCTAssertGreaterThan(stretches[1], stretches[0], "Push-off extends the legs beyond the crouch")
        XCTAssertLessThan(bounds[0].minY, bounds[2].minY + 4, "The swept ears stay high in every run pose")
        for index in 0..<3 {
            XCTAssertNotEqual(frames[index], frames[index + 1], "Run frames \(index) and \(index + 1) must differ")
        }
        for (index, frame) in frames.enumerated() {
            // Side profile: the tail blade sits in the upper-left and the red cheek near the right.
            var tailPixels = 0
            for y in 3..<12 {
                for x in 1..<17 where frame.index(x: x, y: y) != 0 { tailPixels += 1 }
            }
            XCTAssertGreaterThan(tailPixels, 40, "Frame \(index) should show a tail trailing behind")
            XCTAssertEqual(frame.pixels[0], 0)
            XCTAssertEqual(frame.pixels[47], 0)
            XCTAssertEqual(bounds[index].count > 300, true, "Frame \(index) should read as a full silhouette")
        }
    }

    @Test
    func testBuiltInPikachuUsesTransparentBackgroundAndOpaqueSilhouette() {
        let pikachu = PikachuArt.character
        let idle = pikachu.resolvedClip(for: .idle)
        let frame = pikachu.frames[idle.frameIndices[0]]
        let transparent = frame.pixels.filter { $0 == 0 }.count
        let opaque = frame.pixels.count - transparent
        XCTAssertGreaterThan(transparent, 400, "Corner pixels should stay transparent")
        XCTAssertGreaterThan(opaque, 400, "Pikachu should fill a good part of the canvas")
        XCTAssertEqual(frame.pixels[0], 0)
        XCTAssertEqual(frame.pixels[frame.pixels.count - 1], 0)
    }

    // MARK: - Validation

    @Test
    func testIDValidationAcceptsSlugAndRejectsBadShapes() {
        XCTAssertTrue(Character.isValidID("pikachu"))
        XCTAssertTrue(Character.isValidID("mr-mime-2"))
        XCTAssertFalse(Character.isValidID("a"))
        XCTAssertFalse(Character.isValidID("-leading"))
        XCTAssertFalse(Character.isValidID("trailing-"))
        XCTAssertFalse(Character.isValidID("Upper"))
        XCTAssertFalse(Character.isValidID("has space"))
        XCTAssertFalse(Character.isValidID(String(repeating: "a", count: 33)))
    }

    @Test
    func testInitRejectsInvalidIDAndBlankName() throws {
        let frame = try Fixtures.frame()
        XCTAssertThrowsError(try Character(
            id: "Bad_ID", name: "Name", width: 8, height: 8, palette: Fixtures.palette,
            frames: [frame], clips: [.idle: AnimationClip(frameIndices: [0], frameDurations: [0.2])]
        )) { XCTAssertEqual($0 as? CharacterError, .invalidID("Bad_ID")) }

        XCTAssertThrowsError(try Character(
            id: "valid-id", name: "   ", width: 8, height: 8, palette: Fixtures.palette,
            frames: [frame], clips: [.idle: AnimationClip(frameIndices: [0], frameDurations: [0.2])]
        )) { XCTAssertEqual($0 as? CharacterError, .invalidName) }
    }

    @Test
    func testInitRejectsDimensionsOutsideSupportedRange() throws {
        let frame = try Fixtures.frame()
        let clip = AnimationClip(frameIndices: [0], frameDurations: [0.2])
        for (width, height) in [(7, 8), (8, 7), (65, 8), (8, 65)] {
            XCTAssertThrowsError(try Character(
                id: "mini", name: "Mini", width: width, height: height, palette: Fixtures.palette,
                frames: [frame], clips: [.idle: clip]
            )) { error in
                guard case .invalidDimensions = error as? CharacterError else {
                    return XCTFail("Expected invalidDimensions, got \(error)")
                }
            }
        }
    }

    @Test
    func testInitRejectsPaletteProblems() throws {
        let frame = try Fixtures.frame()
        let clip = AnimationClip(frameIndices: [0], frameDurations: [0.2])
        XCTAssertThrowsError(try Character(
            id: "mini", name: "Mini", width: 8, height: 8, palette: PixelPalette(colors: [.clear]),
            frames: [frame], clips: [.idle: clip]
        )) { XCTAssertEqual($0 as? CharacterError, .emptyPalette) }

        let tooMany = PixelPalette(colors: [.clear] + Array(repeating: Fixtures.red, count: 33))
        XCTAssertThrowsError(try Character(
            id: "mini", name: "Mini", width: 8, height: 8, palette: tooMany,
            frames: [frame], clips: [.idle: clip]
        )) { XCTAssertEqual($0 as? CharacterError, .tooManyColors(33)) }
    }

    @Test
    func testInitRejectsFrameWithOutOfRangePaletteIndex() throws {
        let frame = try Fixtures.frame(pixels: [0, 0, 0, 0, 0, 0, 0, 0,
                                                0, 0, 0, 0, 0, 0, 0, 0,
                                                0, 0, 0, 0, 0, 0, 0, 0,
                                                0, 0, 0, 0, 0, 0, 0, 0,
                                                0, 0, 0, 0, 0, 0, 0, 0,
                                                0, 0, 0, 0, 0, 0, 0, 0,
                                                0, 0, 0, 0, 0, 0, 0, 0,
                                                0, 0, 0, 0, 0, 0, 0, 9])
        XCTAssertThrowsError(try Character(
            id: "mini", name: "Mini", width: 8, height: 8, palette: Fixtures.palette,
            frames: [frame], clips: [.idle: AnimationClip(frameIndices: [0], frameDurations: [0.2])]
        )) { error in
            guard case .paletteIndexOutOfRange(_, let index) = error as? CharacterError else {
                return XCTFail("Expected paletteIndexOutOfRange, got \(error)")
            }
            XCTAssertEqual(index, 9)
        }
    }

    @Test
    func testInitRejectsFrameSizeMismatch() throws {
        let frame = try Fixtures.frame(width: 8, height: 8)
        XCTAssertThrowsError(try Character(
            id: "mini", name: "Mini", width: 10, height: 10, palette: Fixtures.palette,
            frames: [frame], clips: [.idle: AnimationClip(frameIndices: [0], frameDurations: [0.2])]
        )) { error in
            guard case .invalidFrameSize(let width, let height, _) = error as? CharacterError else {
                return XCTFail("Expected invalidFrameSize, got \(error)")
            }
            XCTAssertEqual(width, 8)
            XCTAssertEqual(height, 8)
        }
    }

    @Test
    func testInitRejectsNonSquareCanvas() throws {
        let frame = try Fixtures.frame(width: 10, height: 8)
        let clip = AnimationClip(frameIndices: [0], frameDurations: [0.2])
        XCTAssertThrowsError(try Character(
            id: "mini", name: "Mini", width: 10, height: 8, palette: Fixtures.palette,
            frames: [frame], clips: [.idle: clip]
        )) { error in
            XCTAssertEqual(error as? CharacterError, .nonSquareCanvas(width: 10, height: 8))
        }
    }

    @Test
    func testInitRejectsFramesWithNoArtwork() throws {
        let clip = AnimationClip(frameIndices: [0], frameDurations: [0.2])
        XCTAssertThrowsError(try Character(
            id: "mini", name: "Mini", width: 8, height: 8, palette: Fixtures.palette,
            frames: [], clips: [.idle: clip]
        )) { error in
            XCTAssertEqual(error as? CharacterError, .noFrames)
        }
    }

    @Test
    func testInitRejectsRepeatedFrameInsideOneClip() throws {
        let frame = try Fixtures.frame()
        XCTAssertThrowsError(try Character(
            id: "mini", name: "Mini", width: 8, height: 8, palette: Fixtures.palette,
            frames: [frame], clips: [.idle: AnimationClip(frameIndices: [0, 0], frameDurations: [0.2, 0.2])]
        )) { error in
            XCTAssertEqual(error as? CharacterError, .duplicateAnimationFrame(animation: "idle", frame: "frame-0"))
        }
    }

    @Test
    func testInitRequiresIdleAndRejectsBadClips() throws {
        let frame = try Fixtures.frame()
        let make: ([ClipKind: AnimationClip]) throws -> Character = { clips in
            try Character(id: "mini", name: "Mini", width: 8, height: 8, palette: Fixtures.palette, frames: [frame], clips: clips)
        }
        XCTAssertThrowsError(try make([.blink: AnimationClip(frameIndices: [0], frameDurations: [0.2])])) {
            XCTAssertEqual($0 as? CharacterError, .missingRequiredAnimation("idle"))
        }
        XCTAssertThrowsError(try make([.idle: AnimationClip(frameIndices: [0], frameDurations: [0])])) {
            XCTAssertEqual($0 as? CharacterError, .invalidDuration(animation: "idle", value: 0))
        }
        XCTAssertThrowsError(try make([.idle: AnimationClip(frameIndices: [0], frameDurations: [-1])])) {
            XCTAssertEqual($0 as? CharacterError, .invalidDuration(animation: "idle", value: -1000))
        }
        XCTAssertThrowsError(try make([.idle: AnimationClip(frameIndices: [0, 1], frameDurations: [0.2])])) {
            XCTAssertEqual($0 as? CharacterError, .durationCountMismatch(animation: "idle", expected: 2, actual: 1))
        }
        XCTAssertThrowsError(try make([.idle: AnimationClip(frameIndices: [3], frameDurations: [0.2])])) {
            XCTAssertEqual($0 as? CharacterError, .invalidFrameReference(animation: "idle", frame: "frame-3"))
        }
        XCTAssertThrowsError(try make([.idle: AnimationClip(frameIndices: [], frameDurations: [])])) {
            XCTAssertEqual($0 as? CharacterError, .emptyAnimation("idle"))
        }
    }

    // MARK: - Fallbacks and timing

    @Test
    func testMissingClipsResolveThroughFallbackChain() throws {
        let character = try Fixtures.minimalCharacter()
        let idle = character.resolvedClip(for: .idle)
        XCTAssertTrue(idle.loops)
        XCTAssertEqual(idle.frameIndices, [0])

        // A missing looping clip falls back to idle and keeps looping.
        let sleep = character.resolvedClip(for: .sleep)
        XCTAssertTrue(sleep.loops)
        XCTAssertEqual(sleep.frameIndices, [0])
        let frenzy = character.resolvedClip(for: .frenzy)
        XCTAssertTrue(frenzy.loops)

        // Missing one-shots hold the idle pose for their documented duration, then finish.
        for kind in [ClipKind.blink, .ears, .wink, .tailWag, .cheer] {
            let clip = character.resolvedClip(for: kind)
            XCTAssertFalse(clip.loops, "\(kind.rawValue) should be a one-shot")
            XCTAssertEqual(clip.frameIndices, [0])
            XCTAssertEqual(clip.totalDuration, kind.oneShotDuration, accuracy: 0.0001)
            XCTAssertFalse(clip.frameIndex(at: 0).finished)
            XCTAssertTrue(clip.frameIndex(at: kind.oneShotDuration).finished)
        }
    }

    @Test
    func testFallbackPrefersIntermediateClipWhenPresent() throws {
        let frameA = try Fixtures.frame()
        let frameB = try Fixtures.frame(pixels: [UInt8](repeating: 2, count: 64))
        let character = try Fixtures.minimalCharacter(
            frames: [frameA, frameB],
            clips: [
                .idle: AnimationClip(frameIndices: [0], frameDurations: [0.5]),
                .typing: AnimationClip(frameIndices: [0, 1], frameDurations: [0.1, 0.1]),
            ]
        )
        XCTAssertEqual(character.resolvedClip(for: .frenzy).totalDuration, 0.2, accuracy: 0.0001)
        XCTAssertTrue(character.resolvedClip(for: .frenzy).loops)
        XCTAssertEqual(character.resolvedClip(for: .frenzy).frameIndices, [0, 1])
        XCTAssertEqual(character.resolvedClip(for: .tailWag).frameIndices, [0])
    }

    @Test
    func testLoopingClipWrapsAndHonoursPerFrameDurations() {
        let clip = ResolvedClip(kind: .idle, frameIndices: [4, 7, 9], durations: [0.1, 0.2, 0.3], loops: true)
        XCTAssertEqual(clip.totalDuration, 0.6, accuracy: 0.0001)
        XCTAssertEqual(clip.frameIndex(at: 0).frameIndex, 4)
        XCTAssertEqual(clip.frameIndex(at: 0.05).frameIndex, 4)
        XCTAssertEqual(clip.frameIndex(at: 0.1).frameIndex, 7)
        XCTAssertEqual(clip.frameIndex(at: 0.29).frameIndex, 7)
        XCTAssertEqual(clip.frameIndex(at: 0.3).frameIndex, 9)
        XCTAssertEqual(clip.frameIndex(at: 0.59).frameIndex, 9)
        XCTAssertEqual(clip.frameIndex(at: 0.6).frameIndex, 4)
        XCTAssertEqual(clip.frameIndex(at: 1.05).frameIndex, 9)
        XCTAssertEqual(clip.frameIndex(at: 1.25).frameIndex, 4)
        XCTAssertFalse(clip.frameIndex(at: 100).finished)
        // Negative elapsed time wraps instead of crashing.
        XCTAssertEqual(clip.frameIndex(at: -0.05).frameIndex, 9)
    }

    @Test
    func testOneShotClipFinishesAtTotalDuration() {
        let clip = ResolvedClip(kind: .cheer, frameIndices: [2, 5], durations: [0.25, 0.5], loops: false)
        XCTAssertEqual(clip.frameIndex(at: 0).frameIndex, 2)
        XCTAssertFalse(clip.frameIndex(at: 0.25).finished)
        XCTAssertEqual(clip.frameIndex(at: 0.25).frameIndex, 5)
        XCTAssertFalse(clip.frameIndex(at: 0.74).finished)
        XCTAssertEqual(clip.frameIndex(at: 0.75).frameIndex, 5)
        XCTAssertTrue(clip.frameIndex(at: 0.75).finished)
        XCTAssertTrue(clip.frameIndex(at: 3).finished)
        XCTAssertEqual(clip.frameIndex(at: -1).frameIndex, 2)
    }

    @Test
    func testEmptyResolvedClipIsSafelyFinished() {
        let clip = ResolvedClip(kind: .idle, frameIndices: [], durations: [], loops: true)
        XCTAssertEqual(clip.frameIndex(at: 0).frameIndex, 0)
        XCTAssertTrue(clip.frameIndex(at: 0).finished)
    }

    @Test
    func testCharacterFrameIndexConvenienceMatchesResolvedClip() throws {
        let character = try Fixtures.minimalCharacter()
        let direct = character.resolvedClip(for: .cheer).frameIndex(at: 10)
        let viaCharacter = character.frameIndex(for: .cheer, elapsed: 10)
        XCTAssertEqual(viaCharacter.frameIndex, direct.frameIndex)
        XCTAssertEqual(viaCharacter.finished, direct.finished)
    }
}
