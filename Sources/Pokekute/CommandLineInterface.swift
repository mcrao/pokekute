import Foundation
import PokekuteCore

/// Runs the non-UI command-line modes. A `nil` result means "launch the menu-bar app".
enum CommandLineInterface {
    static let usage = """
    \(AppInfo.name) \(AppInfo.version) — a tiny pixel-art Pikachu for your menu bar.

    Usage:
      Pokekute                         Launch the menu-bar companion
      Pokekute --export-preview <png>  Write a PNG contact sheet of every clip and frame
      Pokekute --export-character-preview <bundle-or-json> <png>
                                       Write a contact sheet for any .pokechar character
      Pokekute --export-iconset <dir>  Write an AppIcon.iconset folder (convert with iconutil)
      Pokekute --version               Print the version
      Pokekute --help                  Show this help

    Break reminder:
      Menu bar › Break Reminder starts a 15, 30, 45, or 60-minute focus timer. Pikachu
      cheers and plays its bundled Pikachu sound when time is up.

    Custom characters:
      Settings › Character › Add Character from Image… converts a PNG/JPEG/HEIC/TIFF/GIF
      into a .pokechar bundle. Or drop folders named Name.pokechar into
      ~/Library/Application Support/Pokekute/Characters
    """

    static func run(arguments: [String]) -> Int32? {
        guard let command = arguments.first else { return nil }
        switch command {
        case "--help", "-h":
            print(usage)
            return 0
        case "--version":
            print("\(AppInfo.name) \(AppInfo.version)")
            return 0
        case "--export-preview":
            guard arguments.count == 2 else {
                return usageError("--export-preview requires exactly one output path")
            }
            do {
                try ArtExporter.exportPreview(to: URL(fileURLWithPath: arguments[1]))
                print("Wrote preview to \(arguments[1])")
                return 0
            } catch {
                return failure("Preview export failed: \(error.localizedDescription)")
            }
        case "--export-character-preview":
            guard arguments.count == 3 else {
                return usageError("--export-character-preview requires a character path and an output path")
            }
            do {
                var source = URL(fileURLWithPath: arguments[1])
                if source.hasDirectoryPath || !source.pathExtension.lowercased().contains("json") {
                    let bundleURL = source.appendingPathComponent("character.json")
                    if FileManager.default.fileExists(atPath: bundleURL.path) {
                        source = bundleURL
                    }
                }
                let character = try CharacterJSONLoader.load(from: source)
                try ArtExporter.exportPreview(to: URL(fileURLWithPath: arguments[2]), character: character)
                print("Wrote preview to \(arguments[2])")
                return 0
            } catch {
                return failure("Character preview export failed: \(error.localizedDescription)")
            }
        case "--export-iconset":
            guard arguments.count == 2 else {
                return usageError("--export-iconset requires exactly one output directory")
            }
            do {
                try ArtExporter.exportIconset(to: URL(fileURLWithPath: arguments[1]))
                print("Wrote iconset to \(arguments[1])")
                return 0
            } catch {
                return failure("Icon export failed: \(error.localizedDescription)")
            }
        default:
            return usageError("unknown option '\(command)'")
        }
    }

    private static func usageError(_ message: String) -> Int32 {
        writeStderr("error: \(message)\n\n\(usage)\n")
        return 2
    }

    private static func failure(_ message: String) -> Int32 {
        writeStderr("error: \(message)\n")
        return 1
    }

    private static func writeStderr(_ message: String) {
        FileHandle.standardError.write(Data(message.utf8))
    }
}
