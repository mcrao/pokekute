import Foundation

/// Built-in Pikachu plus every valid `*.pokechar` bundle in the custom characters directory.
public struct CharacterLibrary: Sendable {
    public static let builtInID = "pikachu"
    public static let bundleExtension = "pokechar"
    public static let manifestName = "character.json"

    public let builtIn: Character
    public let customDirectory: URL?

    public init(builtIn: Character = PikachuArt.character, customDirectory: URL?) {
        self.builtIn = builtIn
        self.customDirectory = customDirectory
    }

    /// `~/Library/Application Support/Pokekute/Characters`.
    public static func defaultCustomDirectory(
        fileManager: FileManager = .default,
        applicationSupport: URL? = nil
    ) -> URL {
        let base = applicationSupport
            ?? fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        return base.appendingPathComponent("Pokekute", isDirectory: true)
            .appendingPathComponent("Characters", isDirectory: true)
    }

    @discardableResult
    public func ensureCustomDirectory(fileManager: FileManager = .default) throws -> URL? {
        guard let customDirectory else { return nil }
        try fileManager.createDirectory(at: customDirectory, withIntermediateDirectories: true)
        return customDirectory
    }

    /// Loads all valid characters. Invalid custom bundles are reported, never thrown.
    public func load(fileManager: FileManager = .default) -> CharacterLibrarySnapshot {
        var characters: [Character] = [builtIn]
        var issues: [CharacterLoadIssue] = []
        var seenIDs: Set<String> = [builtIn.id]

        guard let customDirectory else {
            return CharacterLibrarySnapshot(characters: characters, issues: issues)
        }
        let entries: [URL]
        do {
            entries = try fileManager.contentsOfDirectory(
                at: customDirectory,
                includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsHiddenFiles]
            )
            .filter { $0.pathExtension.lowercased() == Self.bundleExtension }
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
        } catch let error as NSError where error.code == NSFileReadNoSuchFileError || error.code == NSFileNoSuchFileError {
            // Missing folder simply means no custom characters yet.
            return CharacterLibrarySnapshot(characters: characters, issues: issues)
        } catch {
            issues.append(CharacterLoadIssue(source: customDirectory.lastPathComponent, message: error.localizedDescription))
            return CharacterLibrarySnapshot(characters: characters, issues: issues)
        }

        for bundleURL in entries {
            let source = bundleURL.lastPathComponent
            let isDirectory = (try? bundleURL.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
            guard isDirectory else {
                let message = "\(Self.bundleExtension) bundles must be folders containing \(Self.manifestName)."
                issues.append(CharacterLoadIssue(source: source, message: message))
                continue
            }
            let manifestURL = bundleURL.appendingPathComponent(Self.manifestName)
            do {
                let character = try CharacterJSONLoader.load(from: manifestURL)
                guard seenIDs.insert(character.id).inserted else {
                    throw CharacterImportError.invalidCharacter(.duplicateID(character.id))
                }
                characters.append(character)
            } catch {
                issues.append(CharacterLoadIssue(source: source, message: error.localizedDescription))
            }
        }
        return CharacterLibrarySnapshot(characters: characters, issues: issues)
    }
}
