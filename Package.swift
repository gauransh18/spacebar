// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Spacebar",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "Spacebar",
            path: "Sources/Spacebar",
            swiftSettings: [.swiftLanguageMode(.v5)]
        )
    ]
)
