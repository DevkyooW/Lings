// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "LingsMac",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "LingsMac", targets: ["LingsMac"])
    ],
    targets: [
        .executableTarget(
            name: "LingsMac",
            path: "Sources/LingsMac",
            linkerSettings: [
                .linkedLibrary("sqlite3"),
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("AudioToolbox")
            ]
        )
    ]
)
