import XCTest
@testable import InlineAI

final class AccessibilityCaptureDiagnosticsServiceTests: XCTestCase {
    private var logDirectoryURL: URL!
    private var service: AccessibilityCaptureDiagnosticsService!

    override func setUp() async throws {
        try await super.setUp()
        logDirectoryURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        service = AccessibilityCaptureDiagnosticsService(maxRecords: 5, logDirectoryURL: logDirectoryURL)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: logDirectoryURL)
        service = nil
        logDirectoryURL = nil
        try await super.tearDown()
    }

    func testRecordPersistsJSONLineToSessionLogFile() async throws {
        await service.record(
            AccessibilityCaptureDiagnostic(
                bundleID: "com.hancom.hwp",
                processID: 77,
                windowTitle: "proposal.hwpx",
                selectionCharacterCount: 24,
                rangeLocation: 10,
                rangeLength: 6,
                containerUTF16Length: 120,
                selectionBoundsInScreen: CGRect(x: 10, y: 20, width: 30, height: 16),
                popupAnchorRectInScreen: CGRect(x: 38, y: 20, width: 2, height: 16),
                status: .captured
            )
        )

        let logFileURL = await service.logFileURL()
        let fileContents = try String(contentsOf: logFileURL, encoding: .utf8)

        XCTAssertTrue(fileContents.contains("\"bundleID\":\"com.hancom.hwp\""))
        XCTAssertTrue(fileContents.contains("\"status\":\"captured\""))
        XCTAssertTrue(fileContents.contains("\"windowTitle\":\"proposal.hwpx\""))
    }

    func testClearRemovesInMemoryAndPersistedDiagnostics() async throws {
        await service.record(
            AccessibilityCaptureDiagnostic(
                bundleID: "com.test.app",
                processID: 1,
                windowTitle: nil,
                selectionCharacterCount: 8,
                rangeLocation: 2,
                rangeLength: 3,
                containerUTF16Length: 30,
                selectionBoundsInScreen: nil,
                popupAnchorRectInScreen: nil,
                status: .missingSelectedTextRange
            )
        )

        await service.clear()

        let recent = await service.getRecent(limit: 10)
        let exported = try await service.exportJSONLines(limit: nil)

        XCTAssertTrue(recent.isEmpty)
        XCTAssertEqual(exported, "")
    }
}
