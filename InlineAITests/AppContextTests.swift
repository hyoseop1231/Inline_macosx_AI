import XCTest
@testable import InlineAI

final class AppContextTests: XCTestCase {

    func testInitializesWithAllProperties() {
        let context = AppContext(
            bundleID: "com.apple.TextEdit",
            processID: 1234,
            windowTitle: "Untitled"
        )
        XCTAssertEqual(context.bundleID, "com.apple.TextEdit")
        XCTAssertEqual(context.processID, 1234)
        XCTAssertEqual(context.windowTitle, "Untitled")
    }

    func testAllowsNilWindowTitle() {
        let context = AppContext(
            bundleID: "com.apple.Safari",
            processID: 5678,
            windowTitle: nil
        )
        XCTAssertNil(context.windowTitle)
    }

    func testSendableConformance() {
        let context: any Sendable = AppContext(
            bundleID: "com.apple.TextEdit",
            processID: 1234,
            windowTitle: nil
        )
        XCTAssertTrue(context is AppContext)
    }

    func testEquatableConformance() {
        let context1 = AppContext(bundleID: "com.apple.TextEdit", processID: 1234, windowTitle: "A")
        let context2 = AppContext(bundleID: "com.apple.TextEdit", processID: 1234, windowTitle: "A")
        let context3 = AppContext(bundleID: "com.apple.Safari", processID: 5678, windowTitle: "B")
        XCTAssertEqual(context1, context2)
        XCTAssertNotEqual(context1, context3)
    }

    func testDetectsKnownHWPBundleID() {
        let context = AppContext(
            bundleID: "com.hancom.hwp",
            processID: 11,
            windowTitle: "report.hwpx"
        )
        XCTAssertTrue(context.isLikelyHWPDocumentContext)
    }

    func testDetectsHWPByWindowTitleExtension() {
        let context = AppContext(
            bundleID: "com.apple.TextEdit",
            processID: 22,
            windowTitle: "Q1_final.hwp"
        )
        XCTAssertTrue(context.isLikelyHWPDocumentContext)
    }

    func testHWPDetectionFalseForNormalAppAndTitle() {
        let context = AppContext(
            bundleID: "com.apple.Pages",
            processID: 33,
            windowTitle: "meeting-notes.pages"
        )
        XCTAssertFalse(context.isLikelyHWPDocumentContext)
    }
}
