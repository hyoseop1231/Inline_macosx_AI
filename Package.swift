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
            // 2026-06-10: 풀 Xcode(26.5) 설치로 Swift Testing 링크 가능 → 브릿지 2파일 재포함.
            // (CLT-only 시절 `ld: symbol(s) not found` 로 exclude했던 것. 브릿지가 XCTest 스타일
            // 테스트 클래스를 @Suite/@Test 로 노출해야 swift test 가 실제 테스트를 발견한다.)
            exclude: []
        ),
    ]
)
