import Foundation
import Testing
@testable import PokekuteCore

@Suite struct CharacterJSONLoaderTests {
    private func data(mutating mutate: (inout [String: Any]) -> Void) throws -> Data {
        var raw = Fixtures.rawJSONDictionary()
        mutate(&raw)
        return try Fixtures.jsonData(raw)
    }

    private func assertInvalid(
        _ mutate: (inout [String: Any]) -> Void,
        equals expected: CharacterError,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws {
        let payload = try data(mutating: mutate)
        XCTAssertThrowsError(try CharacterJSONLoader.decode(data: payload), file: file, line: line) { error in
            guard let importError = error as? CharacterImportError else {
                return XCTFail("Expected CharacterImportError, got \(error)", file: file, line: line)
            }
            XCTAssertEqual(importError.characterError, expected, file: file, line: line)
            XCTAssertNotNil(importError.errorDescription, file: file, line: line)
        }
    }

    // MARK: - Success paths

    @Test
    func testValidDocumentDecodesCharacterFramesPaletteAndAnimations() throws {
        var raw = Fixtures.rawJSONDictionary()
        raw["palette"] = ["B": "#0000FF", "R": "#FF0000", ".": NSNull()]
        raw["animations"] = [
            "idle": ["frames": ["idle-0", "idle-1"], "frameDurationMs": [250, 500]],
            "walk": ["frames": ["idle-1"], "frameDurationMs": [125.5]],
        ]
        let character = try CharacterJSONLoader.decode(data: try Fixtures.jsonData(raw))

        XCTAssertEqual(character.id, "mini")
        XCTAssertEqual(character.name, "Mini")
        XCTAssertEqual(character.author, "Tests")
        XCTAssertEqual(character.summary, "A tiny test character.")
        XCTAssertEqual(character.width, 8)
        XCTAssertEqual(character.height, 8)
        // Palette keys are sorted (B before R) so index 1 is blue and index 2 is red.
        XCTAssertEqual(character.palette[0], .clear)
        XCTAssertEqual(character.palette[1], Fixtures.blue)
        XCTAssertEqual(character.palette[2], Fixtures.red)
        XCTAssertEqual(character.frames.count, 2)
        XCTAssertEqual(character.frames[0].index(x: 2, y: 1), 2)
        XCTAssertEqual(character.frames[0].index(x: 2, y: 5), 1)
        XCTAssertEqual(character.frames[0].index(x: 0, y: 0), 0)
        XCTAssertEqual(character.frames[1].index(x: 2, y: 2), 2)
        XCTAssertEqual(character.resolvedClip(for: .idle).frameIndices, [0, 1])
        XCTAssertEqual(character.resolvedClip(for: .idle).durations, [0.25, 0.5])
        XCTAssertEqual(character.resolvedClip(for: .walk).durations, [0.1255])
        // An unknown optional field is ignored rather than rejected.
        raw["futureField"] = ["anything": true]
        XCTAssertNoThrow(try CharacterJSONLoader.decode(data: try Fixtures.jsonData(raw)))
    }

    @Test
    func testMinimalCharacterOnlyNeedsIdleAndWorksWithNullTransparencyEntry() throws {
        let raw = try data(mutating: { raw in
            raw["author"] = nil
            raw["summary"] = nil
            raw["palette"] = ["R": "#FF0000", "B": "#0000FF", ".": NSNull()]
            raw["animations"] = [
                "idle": ["frames": ["idle-0", "idle-1"], "frameDurationMs": [300, 300]],
            ]
        })
        let character = try CharacterJSONLoader.decode(data: try raw)
        XCTAssertEqual(character.author, "")
        XCTAssertEqual(character.summary, "")
        XCTAssertFalse(character.hasClip(.sleep))
        XCTAssertEqual(character.resolvedClip(for: .sleep).frameIndices, [0, 1], "Missing sleep falls back to the looping idle clip")
        XCTAssertEqual(character.resolvedClip(for: .blink).frameIndices, [0], "Missing blink holds the first idle frame")
    }

    @Test
    func testLoadFromFileURLReadsDisk() throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("character.json")
        try Fixtures.validJSONData().write(to: url)
        let character = try CharacterJSONLoader.load(from: url)
        XCTAssertEqual(character.id, "mini")
        XCTAssertEqual(character.frames.count, 2)
    }

    // MARK: - Document shape

    @Test
    func testMalformedJSONAndWrongTypesAreReported() throws {
        XCTAssertThrowsError(try CharacterJSONLoader.decode(data: Data("{not json".utf8))) { error in
            guard case .invalidJSON = error as? CharacterImportError else {
                return XCTFail("Expected invalidJSON, got \(error)")
            }
        }
        XCTAssertThrowsError(try CharacterJSONLoader.decode(data: Data("[]".utf8))) { error in
            guard case .invalidJSON = error as? CharacterImportError else {
                return XCTFail("Expected invalidJSON, got \(error)")
            }
        }
        let payload = try data { raw in raw["canvas"] = "8x8" }
        XCTAssertThrowsError(try CharacterJSONLoader.decode(data: payload)) { error in
            guard case .invalidJSON(let message) = error as? CharacterImportError else {
                return XCTFail("Expected invalidJSON, got \(error)")
            }
            XCTAssertTrue(message.contains("canvas"), "Diagnostic should point at the bad field: \(message)")
        }
    }

    @Test
    func testMissingRequiredTopLevelFieldsAreReported() throws {
        for key in ["formatVersion", "id", "name", "canvas", "frames", "animations"] {
            let payload = try data { raw in raw.removeValue(forKey: key) }
            XCTAssertThrowsError(try CharacterJSONLoader.decode(data: payload), "missing \(key)") { error in
                guard case .invalidJSON = error as? CharacterImportError else {
                    return XCTFail("Expected invalidJSON for missing \(key), got \(error)")
                }
            }
        }
        let payload = try data { raw in
            raw["canvas"] = ["width": 8]
        }
        XCTAssertThrowsError(try CharacterJSONLoader.decode(data: payload)) { error in
            guard case .invalidJSON = error as? CharacterImportError else {
                return XCTFail("Expected invalidJSON, got \(error)")
            }
        }
    }

    @Test
    func testUnsupportedFormatVersionIsRejected() throws {
        try assertInvalid({ $0["formatVersion"] = 2 }, equals: .unsupportedFormat(2))
        try assertInvalid({ $0["formatVersion"] = 0 }, equals: .unsupportedFormat(0))
    }

    // MARK: - Identity and canvas

    @Test
    func testInvalidIDIsRejected() throws {
        try assertInvalid({ $0["id"] = "Bad ID" }, equals: .invalidID("Bad ID"))
    }

    @Test
    func testBlankNameIsRejected() throws {
        try assertInvalid({ $0["name"] = "  " }, equals: .invalidName)
    }

    @Test
    func testDimensionsOutsideRangeAreRejected() throws {
        try assertInvalid({ $0["canvas"] = ["width": 7, "height": 8] }, equals: .invalidDimensions(width: 7, height: 8))
        try assertInvalid({ $0["canvas"] = ["width": 8, "height": 65] }, equals: .invalidDimensions(width: 8, height: 65))
    }

    @Test
    func testNonSquareCanvasIsRejected() throws {
        try assertInvalid(
            { $0["canvas"] = ["width": 16, "height": 8] },
            equals: .nonSquareCanvas(width: 16, height: 8)
        )
        try assertInvalid(
            { $0["canvas"] = ["width": 8, "height": 12] },
            equals: .nonSquareCanvas(width: 8, height: 12)
        )
    }

    @Test
    func testTwoInvalidAnimationsReportTheAlphabeticallyFirstDeterministically() throws {
        let payload = try data { raw in
            raw["animations"] = [
                "walk": ["frames": ["missing-walk"], "frameDurationMs": [100]],
                "blink": ["frames": ["missing-blink"], "frameDurationMs": [100]],
                "idle": ["frames": ["idle-0"], "frameDurationMs": [500]],
            ]
        }
        for _ in 0..<5 {
            XCTAssertThrowsError(try CharacterJSONLoader.decode(data: payload)) { error in
                XCTAssertEqual(
                    error as? CharacterImportError,
                    .invalidCharacter(.invalidFrameReference(animation: "blink", frame: "missing-blink"))
                )
            }
        }
    }

    // MARK: - Palette

    @Test
    func testEmptyPaletteIsRejected() throws {
        try assertInvalid({ $0["palette"] = [:] }, equals: .emptyPalette)
        try assertInvalid({ $0["palette"] = [".": NSNull()] }, equals: .emptyPalette)
    }

    @Test
    func testTransparencyKeyCannotHaveColour() throws {
        try assertInvalid({ $0["palette"] = [".": "#FF0000"] }, equals: .reservedPaletteKey("."))
        try assertInvalid({ $0["palette"] = ["R": "#FF0000", ".": "#000000"] }, equals: .reservedPaletteKey("."))
    }

    @Test
    func testInvalidPaletteKeysAreRejected() throws {
        try assertInvalid({ $0["palette"] = ["RR": "#FF0000"] }, equals: .invalidPaletteKey("RR"))
        try assertInvalid({ $0["palette"] = ["é": "#FF0000"] }, equals: .invalidPaletteKey("é"))
    }

    @Test
    func testInvalidPaletteColoursAreRejected() throws {
        try assertInvalid({ $0["palette"] = ["R": "red"] }, equals: .invalidColor(key: "R", value: "red"))
        try assertInvalid({ $0["palette"] = ["R": "#FF00"] }, equals: .invalidColor(key: "R", value: "#FF00"))
        try assertInvalid({ $0["palette"] = ["R": NSNull()] }, equals: .invalidColor(key: "R", value: "null"))
    }

    @Test
    func testTooManyColoursAreRejected() throws {
        var tooMany: [String: Any] = [:]
        for index in 0..<33 {
            let key = String(UnicodeScalar(UInt8(65 + index)))
            tooMany[key] = String(format: "#%06X", index * 1000)
        }
        try assertInvalid({ $0["palette"] = tooMany }, equals: .tooManyColors(33))
    }

    @Test
    func testPaletteWithExactlyMaximumColoursIsAccepted() throws {
        var palette: [String: Any] = [:]
        let keys = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdef")
        XCTAssertEqual(keys.count, 32)
        for (index, key) in keys.enumerated() {
            palette[String(key)] = String(format: "#%02X80FF", index * 7)
        }
        let payload = try data { raw in
            raw["palette"] = palette
            raw["frames"] = ["idle-0": Array(repeating: "........", count: 8)]
            raw["animations"] = ["idle": ["frames": ["idle-0"], "frameDurationMs": [100]]]
        }
        let character = try CharacterJSONLoader.decode(data: payload)
        XCTAssertEqual(character.palette.count, 33)
    }

    // MARK: - Frames

    @Test
    func testInvalidFrameNameIsRejected() throws {
        try assertInvalid({ raw in
            var frames = raw["frames"] as! [String: Any]
            frames["bad name!"] = frames["idle-0"]
            raw["frames"] = frames
        }, equals: .invalidFrameName("bad name!"))
    }

    @Test
    func testRowCountMismatchIsRejected() throws {
        try assertInvalid({ raw in
            var frames = raw["frames"] as! [String: Any]
            frames["idle-0"] = Array((frames["idle-0"] as! [String]).dropLast())
            raw["frames"] = frames
        }, equals: .rowCountMismatch(frame: "idle-0", expected: 8, actual: 7))
    }

    @Test
    func testRowWidthMismatchIsRejected() throws {
        try assertInvalid({ raw in
            var frames = raw["frames"] as! [String: Any]
            var rows = frames["idle-0"] as! [String]
            rows[2] = "..RRR.."
            frames["idle-0"] = rows
            raw["frames"] = frames
        }, equals: .rowWidthMismatch(frame: "idle-0", row: 2, expected: 8, actual: 7))
    }

    @Test
    func testUnknownPaletteCharacterIsRejected() throws {
        try assertInvalid({ raw in
            var frames = raw["frames"] as! [String: Any]
            var rows = frames["idle-0"] as! [String]
            rows[1] = "..RRXR.."
            frames["idle-0"] = rows
            raw["frames"] = frames
        }, equals: .unknownPaletteCharacter(frame: "idle-0", row: 1, character: "X"))
    }

    @Test
    func testTooManyFramesAreRejected() throws {
        let tooManyFrames = Dictionary(uniqueKeysWithValues: (0..<97).map { index in
            ("frame-\(index)", [String](repeating: "........", count: 8))
        })
        try assertInvalid({ $0["frames"] = tooManyFrames }, equals: .tooManyFrames(97))
    }

    // MARK: - Animations

    @Test
    func testUnknownClipIsRejected() throws {
        try assertInvalid({ raw in
            raw["animations"] = ["dance": ["frames": ["idle-0"], "frameDurationMs": [100]]]
        }, equals: .unknownClip("dance"))
    }

    @Test
    func testEmptyAnimationIsRejected() throws {
        try assertInvalid({ raw in
            raw["animations"] = ["idle": ["frames": ["idle-0"], "frameDurationMs": [100]],
                                 "blink": ["frames": [], "frameDurationMs": []]]
        }, equals: .emptyAnimation("blink"))
    }

    @Test
    func testDurationCountMismatchIsRejected() throws {
        try assertInvalid({ raw in
            var animations = raw["animations"] as! [String: Any]
            var idle = animations["idle"] as! [String: Any]
            idle["frameDurationMs"] = [100]
            animations["idle"] = idle
            raw["animations"] = animations
        }, equals: .durationCountMismatch(animation: "idle", expected: 2, actual: 1))
    }

    @Test
    func testDurationsOutsideRangeAreRejected() throws {
        for badDuration in [0.0, -50.0, 5001.0] {
            try assertInvalid({ raw in
                raw["animations"] = ["idle": ["frames": ["idle-0"], "frameDurationMs": [badDuration]]]
            }, equals: .invalidDuration(animation: "idle", value: badDuration))
        }
    }

    @Test
    func testMissingFrameReferenceIsRejected() throws {
        try assertInvalid({ raw in
            raw["animations"] = ["idle": ["frames": ["idle-9"], "frameDurationMs": [100]]]
        }, equals: .invalidFrameReference(animation: "idle", frame: "idle-9"))
    }

    @Test
    func testDuplicateFrameInsideAnAnimationIsRejected() throws {
        try assertInvalid({ raw in
            raw["animations"] = ["idle": ["frames": ["idle-0", "idle-0"], "frameDurationMs": [100, 100]]]
        }, equals: .duplicateAnimationFrame(animation: "idle", frame: "idle-0"))
    }

    @Test
    func testTooManyAnimationsAreRejected() throws {
        try assertInvalid({ raw in
            let names = ClipKind.allCases.map(\.rawValue) + ["extra-one", "extra-two"]
            var animations: [String: Any] = [:]
            for name in names {
                animations[name] = ["frames": ["idle-0"], "frameDurationMs": [100]]
            }
            raw["animations"] = animations
        }, equals: .tooManyAnimations(12))
    }

    @Test
    func testMissingIdleIsRejectedEvenWhenOtherClipsExist() throws {
        try assertInvalid({ raw in
            raw["animations"] = ["blink": ["frames": ["idle-0"], "frameDurationMs": [100]]]
        }, equals: .missingRequiredAnimation("idle"))
    }

    // MARK: - File-level errors

    @Test
    func testMissingFileIsReportedAsUnreadable() {
        let url = URL(fileURLWithPath: "/nonexistent-pokekute-\(UUID().uuidString)/character.json")
        XCTAssertThrowsError(try CharacterJSONLoader.load(from: url)) { error in
            guard case .unreadableFile = error as? CharacterImportError else {
                return XCTFail("Expected unreadableFile, got \(error)")
            }
            XCTAssertFalse(error.localizedDescription.isEmpty)
        }
    }

    @Test
    func testOversizedFileIsRejectedBeforeDecoding() throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("character.json")
        var payload = try Fixtures.validJSONData()
        payload.append(Data(repeating: 0x20, count: CharacterJSONLoader.maximumFileBytes))
        try payload.write(to: url)
        XCTAssertThrowsError(try CharacterJSONLoader.load(from: url)) { error in
            guard case .fileTooLarge(let bytes, let limit) = error as? CharacterImportError else {
                return XCTFail("Expected fileTooLarge, got \(error)")
            }
            XCTAssertGreaterThan(bytes, limit)
            XCTAssertEqual(limit, CharacterJSONLoader.maximumFileBytes)
        }
    }

    private func makeTemporaryDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("pokekute-tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}
