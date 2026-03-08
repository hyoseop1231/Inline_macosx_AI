import XCTest
@testable import InlineAI

// MARK: - AppStatus Tests
// SPEC-INLINE-002: REQ-S-001 Menu Bar Status Indicator

final class AppStatusTests: XCTestCase {

    // MARK: - Icon Tests

    /// Test idle icon name returns "brain"
    func testIdleIconName() {
        XCTAssertEqual(AppStatus.idle.icon, "brain")
    }

    /// Test processing icon name returns "ellipsis.circle"
    func testProcessingIconName() {
        XCTAssertEqual(AppStatus.processing.icon, "ellipsis.circle")
    }

    /// Test error icon name returns "exclamationmark.triangle"
    func testErrorIconName() {
        XCTAssertEqual(AppStatus.error.icon, "exclamationmark.triangle")
    }

    /// Test all cases have non-empty icon names
    func testAllCasesHaveIcons() {
        for status in AppStatus.allCases {
            XCTAssertFalse(status.icon.isEmpty, "\(status) should have a non-empty icon name")
        }
    }

    /// Test all icon names are valid SF Symbols
    func testAllIconNamesAreValidSFSymbols() {
        // These are known valid SF Symbol names
        let expectedSymbols = ["brain", "ellipsis.circle", "exclamationmark.triangle"]
        for status in AppStatus.allCases {
            XCTAssertTrue(
                expectedSymbols.contains(status.icon),
                "\(status).icon should be a valid SF Symbol name"
            )
        }
    }

    // MARK: - Description Tests

    /// Test idle description
    func testIdleDescription() {
        XCTAssertEqual(AppStatus.idle.description, "Ready")
    }

    /// Test processing description
    func testProcessingDescription() {
        XCTAssertEqual(AppStatus.processing.description, "Processing...")
    }

    /// Test error description
    func testErrorDescription() {
        XCTAssertEqual(AppStatus.error.description, "Error")
    }

    /// Test all cases have non-empty descriptions
    func testAllCasesHaveDescriptions() {
        for status in AppStatus.allCases {
            XCTAssertFalse(status.description.isEmpty, "\(status) should have a non-empty description")
        }
    }

    // MARK: - Accessibility Tests

    /// Test idle accessibility description
    func testIdleAccessibilityDescription() {
        XCTAssertEqual(AppStatus.idle.accessibilityDescription, "Inline AI is ready")
    }

    /// Test processing accessibility description
    func testProcessingAccessibilityDescription() {
        XCTAssertEqual(AppStatus.processing.accessibilityDescription, "Inline AI is processing your request")
    }

    /// Test error accessibility description
    func testErrorAccessibilityDescription() {
        XCTAssertEqual(AppStatus.error.accessibilityDescription, "Inline AI encountered an error")
    }

    /// Test all cases have non-empty accessibility descriptions
    func testAllCasesHaveAccessibilityDescriptions() {
        for status in AppStatus.allCases {
            XCTAssertFalse(
                status.accessibilityDescription.isEmpty,
                "\(status) should have a non-empty accessibility description"
            )
        }
    }

    // MARK: - Raw Value Tests

    /// Test raw values match case names
    func testRawValues() {
        XCTAssertEqual(AppStatus.idle.rawValue, "idle")
        XCTAssertEqual(AppStatus.processing.rawValue, "processing")
        XCTAssertEqual(AppStatus.error.rawValue, "error")
    }

    /// Test initialization from raw value
    func testInitFromRawValue() {
        XCTAssertEqual(AppStatus(rawValue: "idle"), .idle)
        XCTAssertEqual(AppStatus(rawValue: "processing"), .processing)
        XCTAssertEqual(AppStatus(rawValue: "error"), .error)
        XCTAssertNil(AppStatus(rawValue: "unknown"))
    }

    // MARK: - CaseIterable Tests

    /// Test allCases contains all statuses
    func testAllCases() {
        XCTAssertEqual(AppStatus.allCases.count, 3)
        XCTAssertTrue(AppStatus.allCases.contains(.idle))
        XCTAssertTrue(AppStatus.allCases.contains(.processing))
        XCTAssertTrue(AppStatus.allCases.contains(.error))
    }

    // MARK: - Equatable Tests

    /// Test Equatable conformance
    func testEquatableConformance() {
        XCTAssertEqual(AppStatus.idle, AppStatus.idle)
        XCTAssertEqual(AppStatus.processing, AppStatus.processing)
        XCTAssertEqual(AppStatus.error, AppStatus.error)
        XCTAssertNotEqual(AppStatus.idle, AppStatus.processing)
        XCTAssertNotEqual(AppStatus.processing, AppStatus.error)
    }

    // MARK: - Sendable Tests

    /// Test Sendable conformance
    func testSendableConformance() {
        // This test verifies compile-time Sendable conformance
        let status = AppStatus.idle

        // Using it in a Sendable context
        Task {
            _ = status
        }
    }

    // MARK: - Default Tests

    /// Test default status is idle
    func testDefaultStatus() {
        XCTAssertEqual(AppStatus.default, .idle)
    }

    // MARK: - Switch Exhaustiveness Tests

    /// Test switch exhaustiveness (compile-time check)
    func testSwitchExhaustiveness() {
        for status in AppStatus.allCases {
            let result: String
            switch status {
            case .idle:
                result = "idle"
            case .processing:
                result = "processing"
            case .error:
                result = "error"
            }
            XCTAssertEqual(result, status.rawValue)
        }
    }
}
