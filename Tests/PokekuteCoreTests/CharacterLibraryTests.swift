import Foundation
import Testing
@testable import PokekuteCore

@Suite final class CharacterLibraryTests {
    private let root: URL

    init() throws {
        root = FileManager.default.temporaryDirectory
            .appendingPathComponent("pokekute-library-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    deinit {
        try? FileManager.default.removeItem(at: root)
    }

    private func writeBundle(folder: String, id: String? = nil, isDirectory: Bool = true) throws -> URL {
        let bundle = root.appendingPathComponent("\(folder).pokechar", isDirectory: isDirectory)
        if isDirectory {
            try FileManager.default.createDirectory(at: bundle, withIntermediateDirectories: true)
            var raw = Fixtures.rawJSONDictionary()
            if let id { raw["id"] = id }
            raw["name"] = folder
            let data = try Fixtures.jsonData(raw)
            try data.write(to: bundle.appendingPathComponent("character.json"))
        } else {
            try Data("not a bundle".utf8).write(to: bundle)
        }
        return bundle
    }

    @Test
    func testDefaultCustomDirectoryLivesUnderApplicationSupport() {
        let url = CharacterLibrary.defaultCustomDirectory()
        XCTAssertTrue(url.path.hasSuffix("Pokekute/Characters"), url.path)
        XCTAssertTrue(url.path.contains("Application Support"))

        let explicitBase = root.appendingPathComponent("Support", isDirectory: true)
        let derived = CharacterLibrary.defaultCustomDirectory(applicationSupport: explicitBase)
        XCTAssertEqual(derived.path, explicitBase.appendingPathComponent("Pokekute/Characters").path)
    }

    @Test
    func testLibraryWithoutCustomDirectoryReturnsOnlyBuiltIn() throws {
        let library = CharacterLibrary(customDirectory: nil)
        let snapshot = library.load()
        XCTAssertEqual(snapshot.characters.map(\.id), ["pikachu"])
        XCTAssertTrue(snapshot.issues.isEmpty)
        XCTAssertNil(try library.ensureCustomDirectory())
    }

    @Test
    func testMissingCustomDirectoryIsNotAnIssue() {
        let library = CharacterLibrary(customDirectory: root.appendingPathComponent("DoesNotExist"))
        let snapshot = library.load()
        XCTAssertEqual(snapshot.characters.map(\.id), ["pikachu"])
        XCTAssertTrue(snapshot.issues.isEmpty)
    }

    @Test
    func testValidCustomCharactersAreLoadedInStableOrder() throws {
        _ = try writeBundle(folder: "zeta", id: "zeta")
        _ = try writeBundle(folder: "alpha", id: "alpha")
        let library = CharacterLibrary(customDirectory: root)
        let snapshot = library.load()
        XCTAssertEqual(snapshot.characters.map(\.id), ["pikachu", "alpha", "zeta"])
        XCTAssertTrue(snapshot.issues.isEmpty)
        XCTAssertEqual(snapshot.characters[1].name, "alpha")
    }

    @Test
    func testInvalidBundlesProduceIssuesWithoutDisplacingPikachuOrValidCharacters() throws {
        _ = try writeBundle(folder: "good", id: "good-one")
        _ = try writeBundle(folder: "not-a-folder", isDirectory: false)

        let broken = root.appendingPathComponent("broken.pokechar", isDirectory: true)
        try FileManager.default.createDirectory(at: broken, withIntermediateDirectories: true)
        try Data("{oops".utf8).write(to: broken.appendingPathComponent("character.json"))

        let missingManifest = root.appendingPathComponent("empty.pokechar", isDirectory: true)
        try FileManager.default.createDirectory(at: missingManifest, withIntermediateDirectories: true)

        let badID = root.appendingPathComponent("bad-id.pokechar", isDirectory: true)
        try FileManager.default.createDirectory(at: badID, withIntermediateDirectories: true)
        var raw = Fixtures.rawJSONDictionary()
        raw["id"] = "Not Valid"
        try Fixtures.jsonData(raw).write(to: badID.appendingPathComponent("character.json"))

        // Non-bundle entries are ignored completely.
        let readme = root.appendingPathComponent("readme.txt")
        try Data("hello".utf8).write(to: readme)

        let snapshot = CharacterLibrary(customDirectory: root).load()
        XCTAssertEqual(snapshot.characters.map(\.id), ["pikachu", "good-one"])
        XCTAssertEqual(snapshot.issues.map(\.source), ["bad-id.pokechar", "broken.pokechar", "empty.pokechar", "not-a-folder.pokechar"])
        XCTAssertTrue(snapshot.issues.contains { $0.source == "broken.pokechar" && $0.message.contains("not valid") })
        XCTAssertTrue(snapshot.issues.contains { $0.source == "empty.pokechar" && $0.message.contains("character.json") })
        XCTAssertTrue(snapshot.issues.contains { $0.source == "not-a-folder.pokechar" && $0.message.contains("folders") })
        XCTAssertTrue(snapshot.issues.allSatisfy { !$0.message.isEmpty })
    }

    @Test
    func testCustomCharacterCannotClaimBuiltInIDOrDuplicateAnother() throws {
        _ = try writeBundle(folder: "a-fake", id: "pikachu")
        _ = try writeBundle(folder: "b-original", id: "partner")
        _ = try writeBundle(folder: "c-copy", id: "partner")

        let snapshot = CharacterLibrary(customDirectory: root).load()
        XCTAssertEqual(snapshot.characters.map(\.id), ["pikachu", "partner"])
        XCTAssertEqual(snapshot.characters.first?.name, "Pikachu", "Built-in Pikachu must stay in first position")
        XCTAssertEqual(snapshot.issues.map(\.source), ["a-fake.pokechar", "c-copy.pokechar"])
        XCTAssertTrue(snapshot.issues[0].message.contains("already in use"))
        XCTAssertTrue(snapshot.issues[1].message.contains("already in use"))
        XCTAssertTrue(snapshot.issues[0].message.contains("pikachu"))
        XCTAssertTrue(snapshot.issues[1].message.contains("partner"))
    }

    @Test
    func testEnsureCustomDirectoryCreatesFolder() throws {
        let target = root.appendingPathComponent("Nested/Characters", isDirectory: true)
        let library = CharacterLibrary(customDirectory: target)
        let created = try library.ensureCustomDirectory()
        XCTAssertEqual(created?.path, target.path)
        var isDirectory: ObjCBool = false
        XCTAssertTrue(FileManager.default.fileExists(atPath: target.path, isDirectory: &isDirectory))
        XCTAssertTrue(isDirectory.boolValue)
    }

    @Test
    func testLoadIssueIdentityIsStable() {
        let issue = CharacterLoadIssue(source: "a.pokechar", message: "bad")
        XCTAssertEqual(issue.id, "a.pokechar|bad")
        XCTAssertEqual(Set([issue, issue]).count, 1)
    }
}
