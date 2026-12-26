import Foundation
import Testing
@testable import PokekuteCore

@Suite
struct ExampleCharacterTests {
    private static func examplesDirectory() -> URL {
        // Tests/PokekuteCoreTests/ExampleCharacterTests.swift -> repository root
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Examples/Characters", isDirectory: true)
    }

    @Test
    func testShippedEmberExampleLoadsThroughTheSameValidatorAsUserCharacters() throws {
        let library = CharacterLibrary(customDirectory: Self.examplesDirectory())
        let snapshot = library.load()

        XCTAssertTrue(snapshot.issues.isEmpty, "\(snapshot.issues)")
        XCTAssertEqual(snapshot.characters.map(\.id), ["pikachu", "ember"])
        let ember = try XCTUnwrap(snapshot.characters.first { $0.id == "ember" })
        XCTAssertEqual(ember.name, "Ember")
        XCTAssertEqual(ember.author, "Pokekute examples")
        XCTAssertEqual(ember.width, 24)
        XCTAssertEqual(ember.height, 24)
        XCTAssertEqual(ember.clips[.idle]?.frameIndices.count, 2)

        // Missing optional clips fall back along the documented chains.
        let walk = ember.resolvedClip(for: .walk)
        XCTAssertEqual(walk.frameIndices, ember.resolvedClip(for: .idle).frameIndices)
        let frenzy = ember.resolvedClip(for: .frenzy)
        XCTAssertEqual(frenzy.frameIndices, ember.clips[.typing]?.frameIndices)
        let ears = ember.resolvedClip(for: .ears)
        XCTAssertEqual(ears.frameIndices, ember.clips[.blink]?.frameIndices)
    }
}
