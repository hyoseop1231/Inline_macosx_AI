// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "InlineAI",
    platforms: [.macOS(.v14)],
    dependencies: [
        .package(url: "https://github.com/sindresorhus/KeyboardShortcuts", exact: "2.2.4"),
    ],
    targets: [
        .executableTarget(
            name: "InlineAI",
            dependencies: ["KeyboardShortcuts"],
            path: "InlineAI",
            exclude: ["Resources/Info.plist"]
        ),
        .target(
            name: "XCTest",
            path: "XCTestShim"
        ),
        .testTarget(
            name: "InlineAITests",
            dependencies: ["InlineAI", "XCTest"],
            path: "InlineAITests"
        ),
    ]
)
