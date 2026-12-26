// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Pokekute",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "PokekuteCore", targets: ["PokekuteCore"]),
        .executable(name: "Pokekute", targets: ["Pokekute"]),
    ],
    targets: [
        .target(name: "PokekuteCore"),
        .executableTarget(name: "Pokekute", dependencies: ["PokekuteCore"]),
        .testTarget(name: "PokekuteCoreTests", dependencies: ["PokekuteCore"]),
    ],
    swiftLanguageVersions: [.v5]
)
