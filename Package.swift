// swift-tools-version: 5.9
import PackageDescription

// Tests use Swift Testing (the only test framework bundled with the Command Line Tools).
// `make test` passes the CLT framework/library search paths that SwiftPM does not add on its
// own for CLT-only installs. Full Xcode installs work with those same flags unchanged.
let package = Package(
    name: "Pokekute",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "PokekuteCore", targets: ["PokekuteCore"]),
        .executable(name: "Pokekute", targets: ["Pokekute"]),
    ],
    targets: [
        .target(name: "PokekuteCore"),
        .executableTarget(
            name: "Pokekute",
            dependencies: ["PokekuteCore"],
            resources: [.process("Resources")]
        ),
        .testTarget(name: "PokekuteCoreTests", dependencies: ["PokekuteCore"]),
        .testTarget(name: "PokekuteAppTests", dependencies: ["Pokekute", "PokekuteCore"]),
    ],
    swiftLanguageVersions: [.v5]
)
