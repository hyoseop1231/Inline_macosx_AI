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
            path: "InlineAITests",
            // @MX:NOTE: LegacyXCTestBridge{Tests,AdditionalTests}.swift 는 기존 XCTest 를
            // Swift Testing `@Test` 매크로로 중복 노출하는 브릿지. Testing framework 링크 없이는
            // `ld: symbol(s) not found` 로 테스트 전체가 실패하므로 exclude.
            // 2026-04-23 복구: XCTest 경로만 실행되도록 유지. LegacyXCTestRuntime.swift (XCTest only) 는 남김.
            // @MX:TODO: Swift Testing 경로가 필요해지면 linkerSettings + swiftpm.sh 에 -F/-framework/rpath 추가 검토.
            exclude: [
                "LegacyXCTestBridgeTests.swift",
                "LegacyXCTestBridgeAdditionalTests.swift",
            ]
        ),
    ]
)
