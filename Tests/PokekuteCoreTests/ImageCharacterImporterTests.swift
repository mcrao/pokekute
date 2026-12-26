import Foundation
import Testing
@testable import PokekuteCore

@Suite struct ImageCharacterImporterTests {
    private func rgba(width: Int, height: Int, _ pixel: (Int, Int) -> (UInt8, UInt8, UInt8, UInt8)) -> [UInt8] {
        var bytes: [UInt8] = []
        bytes.reserveCapacity(width * height * 4)
        for y in 0..<height {
            for x in 0..<width {
                let (r, g, b, a) = pixel(x, y)
                bytes.append(contentsOf: [r, g, b, a])
            }
        }
        return bytes
    }

    private func importDocument(
        _ bytes: [UInt8], width: Int, height: Int, id: String = "test-pet", name: String = "Test Pet"
    ) throws -> Character {
        let data = try ImageCharacterImporter.characterJSON(
            rgba: bytes, width: width, height: height, id: id, name: name
        )
        return try CharacterJSONLoader.decode(data: data)
    }

    @Test
    func testOpaqueImageLosesItsPlainBorderBackgroundAndBecomesASquareBobCharacter() throws {
        // A red square on a solid green background; no alpha channel at all.
        let bytes = rgba(width: 20, height: 12) { x, y in
            if (6..<14).contains(x) && (2..<10).contains(y) { return (220, 40, 30, 255) }
            return (20, 180, 60, 255)
        }
        let character = try importDocument(bytes, width: 20, height: 12, id: "square", name: "Square")

        XCTAssertEqual(character.width, 48)
        XCTAssertEqual(character.height, 48)
        XCTAssertEqual(character.id, "square")
        XCTAssertEqual(character.name, "Square")
        XCTAssertNotNil(character.clips[.idle])
        XCTAssertEqual(character.clips[.idle]?.frameIndices.count, 2, "A still image gets a gentle idle bob")
        XCTAssertLessThanOrEqual(character.palette.count, Character.maximumColors)
        // Green background was removed; only red plus transparent remain.
        XCTAssertEqual(character.palette.count, 2)
        XCTAssertEqual(character.palette[1], PixelColor(r: 220, g: 40, b: 30))

        let first = character.frames[0]
        let second = character.frames[1]
        XCTAssertEqual(first.index(x: 0, y: 0), 0)
        XCTAssertEqual(first.index(x: 24, y: 24), 1)
        // Lifted bob frame: each row is the one below it in the base frame.
        for y in 0..<47 {
            for x in 0..<48 {
                XCTAssertEqual(second.index(x: x, y: y), first.index(x: x, y: y + 1))
            }
        }
        XCTAssertEqual(second.index(x: 24, y: 47), 0)
    }

    @Test
    func testTransparentImageIsTrimmedAndUpscaledWithCrispEdges() throws {
        // A 3×3 blue block in the bottom-right of an otherwise transparent 10×10 canvas.
        let bytes = rgba(width: 10, height: 10) { x, y in
            (7..<10).contains(x) && (7..<10).contains(y) ? (30, 60, 220, 255) : (0, 0, 0, 0)
        }
        let character = try importDocument(bytes, width: 10, height: 10, id: "blue-block", name: "Blue Block")
        let frame = character.frames[0]

        // The 3×3 block is scaled to 44×44 and centered at offset (2, 2) in the 48×48 canvas.
        XCTAssertEqual(frame.index(x: 0, y: 0), 0)
        XCTAssertEqual(frame.index(x: 1, y: 1), 0)
        XCTAssertEqual(frame.index(x: 2, y: 2), 1)
        XCTAssertEqual(frame.index(x: 45, y: 45), 1)
        XCTAssertEqual(frame.index(x: 46, y: 46), 0)
        XCTAssertEqual(character.palette[1], PixelColor(r: 30, g: 60, b: 220))
    }

    @Test
    func testManyColoursAreReducedToThePaletteLimitDeterministically() throws {
        // A 64×64 image with thousands of distinct colours.
        let bytes = rgba(width: 64, height: 64) { x, y in
            (UInt8(x * 4), UInt8(y * 4), UInt8((x + y) * 2), 255)
        }
        let first = try ImageCharacterImporter.characterJSON(
            rgba: bytes, width: 64, height: 64, id: "gradient", name: "Gradient"
        )
        let second = try ImageCharacterImporter.characterJSON(
            rgba: bytes, width: 64, height: 64, id: "gradient", name: "Gradient"
        )
        XCTAssertEqual(first, second, "The same image must produce byte-identical JSON")

        let character = try CharacterJSONLoader.decode(data: first)
        XCTAssertLessThanOrEqual(character.palette.count - 1, ImageCharacterImporter.maximumImportedColors)
        XCTAssertEqual(character.palette.count, 32)
        XCTAssertEqual(character.frames.count, 2)
        // Every non-transparent pixel resolves to a real palette entry.
        for frame in character.frames {
            for pixel in frame.pixels {
                XCTAssertLessThan(Int(pixel), character.palette.count)
            }
        }
    }

    @Test
    func testFullyOpaqueSolidImageIsKeptInsteadOfErased() throws {
        let bytes = rgba(width: 8, height: 8) { _, _ in (40, 80, 200, 255) }
        let character = try importDocument(bytes, width: 8, height: 8, id: "solid", name: "Solid")
        XCTAssertEqual(character.palette.count, 2)
        let frame = character.frames[0]
        XCTAssertEqual(frame.index(x: 2, y: 2), 1)
        XCTAssertEqual(frame.index(x: 45, y: 45), 1)
        XCTAssertEqual(frame.index(x: 0, y: 0), 0)
    }

    @Test
    func testOpaqueImageWithoutAPlainBackgroundIsKeptIntact() throws {
        // Four quadrants meeting in the middle; the corners disagree, so nothing is flood-filled away.
        let bytes = rgba(width: 8, height: 8) { x, y in
            switch (x < 4, y < 4) {
            case (true, true): return (220, 40, 30, 255)
            case (false, true): return (40, 200, 60, 255)
            case (true, false): return (30, 70, 220, 255)
            case (false, false): return (230, 200, 30, 255)
            }
        }
        let character = try importDocument(bytes, width: 8, height: 8, id: "quadrants", name: "Quadrants")
        XCTAssertEqual(character.palette.count, 5, "All four subject colours plus transparency survive")
        let frame = character.frames[0]
        XCTAssertNotEqual(frame.index(x: 2, y: 2), 0)
        XCTAssertNotEqual(frame.index(x: 45, y: 45), 0)
        XCTAssertEqual(frame.index(x: 0, y: 0), 0)
    }

    @Test
    func testFullyTransparentImageIsRejected() {
        let bytes = [UInt8](repeating: 0, count: 8 * 8 * 4)
        XCTAssertThrowsError(try ImageCharacterImporter.characterJSON(
            rgba: bytes, width: 8, height: 8, id: "empty", name: "Empty"
        )) { error in
            XCTAssertEqual(error as? CharacterImageImportError, .noVisiblePixels)
        }
    }

    @Test
    func testInvalidInputsAreRejectedWithTypedErrors() {
        XCTAssertThrowsError(try ImageCharacterImporter.characterJSON(
            rgba: [], width: 0, height: 8, id: "pet", name: "Pet"
        )) { error in
            XCTAssertEqual(error as? CharacterImageImportError, .invalidDimensions(width: 0, height: 8))
        }
        XCTAssertThrowsError(try ImageCharacterImporter.characterJSON(
            rgba: [], width: 5000, height: 8, id: "pet", name: "Pet"
        )) { error in
            XCTAssertEqual(error as? CharacterImageImportError, .imageTooLarge(width: 5000, height: 8))
        }
        XCTAssertThrowsError(try ImageCharacterImporter.characterJSON(
            rgba: [1, 2, 3], width: 2, height: 2, id: "pet", name: "Pet"
        )) { error in
            XCTAssertEqual(error as? CharacterImageImportError, .pixelCountMismatch(expected: 16, actual: 3))
        }
        let valid = [UInt8](repeating: 255, count: 8 * 8 * 4)
        XCTAssertThrowsError(try ImageCharacterImporter.characterJSON(
            rgba: valid, width: 8, height: 8, id: "Bad ID", name: "Pet"
        )) { error in
            XCTAssertEqual(error as? CharacterImageImportError, .invalidID("Bad ID"))
        }
        XCTAssertThrowsError(try ImageCharacterImporter.characterJSON(
            rgba: valid, width: 8, height: 8, id: "pet", name: "   "
        )) { error in
            XCTAssertEqual(error as? CharacterImageImportError, .invalidName)
        }
    }

    @Test
    func testSuggestedIDsAreSlugsSafeForBundlesAndReservedNames() {
        XCTAssertEqual(ImageCharacterImporter.suggestedID(fromFileName: "My Pet!.png"), "my-pet")
        XCTAssertEqual(ImageCharacterImporter.suggestedID(fromFileName: "Snorlax_2.jpg"), "snorlax-2")
        XCTAssertEqual(ImageCharacterImporter.suggestedID(fromFileName: "123.png"), "123")
        XCTAssertEqual(ImageCharacterImporter.suggestedID(fromFileName: "a.png"), "custom-pet")
        XCTAssertEqual(ImageCharacterImporter.suggestedID(fromFileName: "!!!.png"), "custom-pet")
        XCTAssertEqual(ImageCharacterImporter.suggestedID(fromFileName: "pikachu.png"), "pikachu")

        let long = ImageCharacterImporter.suggestedID(fromFileName: String(repeating: "a", count: 60) + ".png")
        XCTAssertLessThanOrEqual(long.count, 32)
        XCTAssertTrue(Character.isValidID(long))
    }

    @Test
    func testUniqueIDAppendsSuffixAndStaysWithinTheIDLimit() {
        XCTAssertEqual(ImageCharacterImporter.uniqueID(base: "ember", existing: []), "ember")
        XCTAssertEqual(ImageCharacterImporter.uniqueID(base: "ember", existing: ["ember"]), "ember-2")
        XCTAssertEqual(ImageCharacterImporter.uniqueID(base: "ember", existing: ["ember", "ember-2"]), "ember-3")
        XCTAssertEqual(ImageCharacterImporter.uniqueID(base: "pikachu", existing: ["pikachu"]), "pikachu-2")

        let base = String(repeating: "a", count: 32)
        let unique = ImageCharacterImporter.uniqueID(base: base, existing: [base])
        XCTAssertLessThanOrEqual(unique.count, 32)
        XCTAssertTrue(Character.isValidID(unique))
        XCTAssertTrue(unique.hasSuffix("-2"))
        XCTAssertFalse(unique.contains("--"))
    }

    @Test
    func testDisplayNameIsDerivedFromTheFileName() {
        XCTAssertEqual(ImageCharacterImporter.displayName(fromFileName: "my_pet.png"), "my pet")
        XCTAssertEqual(ImageCharacterImporter.displayName(fromFileName: "Fire-Fox.jpg"), "Fire Fox")
        XCTAssertEqual(ImageCharacterImporter.displayName(fromFileName: " .png"), "Custom Character")
        XCTAssertEqual(ImageCharacterImporter.displayName(fromFileName: "   .png"), "Custom Character")
    }
}
