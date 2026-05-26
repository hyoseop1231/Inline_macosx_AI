import XCTest
@testable import InlineAI

final class HopLauncherTests: XCTestCase {
    func testResolveBundleURLDoesNotCrashWhenHopIsAbsent() {
        // On a developer Mac without HOP installed, this should just return nil (or a valid URL),
        // but must never throw. Smoke-level check only.
        let launcher = HopLauncher()
        _ = launcher.resolveBundleURL()
    }

    func testIsInstalledMatchesResolve() {
        let launcher = HopLauncher()
        let resolved = launcher.resolveBundleURL()
        XCTAssertEqual(launcher.isInstalled(), resolved != nil)
    }

    func testOpenThrowsFileNotFoundForMissingPath() async {
        let launcher = HopLauncher()
        let bogus = URL(fileURLWithPath: "/tmp/does-not-exist-\(UUID().uuidString).hwp")
        do {
            try await launcher.open(fileURL: bogus)
            XCTFail("Expected HopLauncherError.fileNotFound")
        } catch let error as HopLauncherError {
            switch error {
            case .fileNotFound(let path):
                XCTAssertEqual(path, bogus.path)
            default:
                XCTFail("Expected fileNotFound, got \(error)")
            }
        } catch {
            XCTFail("Expected HopLauncherError, got \(error)")
        }
    }

    func testKnownBundleIdentifiersAreReasonable() {
        XCTAssertTrue(HopLauncher.knownBundleIdentifiers.contains("com.golbin.hop"))
        XCTAssertEqual(HopLauncher.appName, "HOP")
    }

    func testErrorDescriptionsAreHumanReadable() {
        let errors: [HopLauncherError] = [
            .hopNotInstalled,
            .fileNotFound("/tmp/x.hwp"),
            .launchFailed("process crashed"),
        ]
        for error in errors {
            let description = error.errorDescription ?? ""
            XCTAssertFalse(description.isEmpty, "Error \(error) must produce a non-empty description")
        }
    }
}
