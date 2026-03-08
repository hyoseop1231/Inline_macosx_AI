import XCTest
@testable import InlineAI

final class TextSelectionTests: XCTestCase {

    func testInitializesWithProperties() {
        let context = AppContext(bundleID: "com.apple.TextEdit", processID: 1234, windowTitle: "Doc")
        let selection = TextSelection(rawText: "Hello World", sourceApp: context)
        XCTAssertEqual(selection.rawText, "Hello World")
        XCTAssertEqual(selection.sourceApp.bundleID, "com.apple.TextEdit")
    }

    func testIsEmptyForEmptyText() {
        let context = AppContext(bundleID: "com.apple.TextEdit", processID: 1234, windowTitle: nil)
        let selection = TextSelection(rawText: "", sourceApp: context)
        XCTAssertTrue(selection.isEmpty)
    }

    func testIsEmptyForNonEmptyText() {
        let context = AppContext(bundleID: "com.apple.TextEdit", processID: 1234, windowTitle: nil)
        let selection = TextSelection(rawText: "Hello", sourceApp: context)
        XCTAssertFalse(selection.isEmpty)
    }

    func testCharacterCountIsCorrect() {
        let context = AppContext(bundleID: "com.apple.TextEdit", processID: 1234, windowTitle: nil)
        let selection = TextSelection(rawText: "Hello", sourceApp: context)
        XCTAssertEqual(selection.characterCount, 5)
    }

    func testHandlesUnicodeText() {
        let context = AppContext(bundleID: "com.apple.TextEdit", processID: 1234, windowTitle: nil)
        let selection = TextSelection(rawText: "안녕하세요🙂!", sourceApp: context)
        XCTAssertEqual(selection.characterCount, 7)
        XCTAssertFalse(selection.isEmpty)
    }

    func testIsLongForLargeText() {
        let context = AppContext(bundleID: "com.apple.TextEdit", processID: 1234, windowTitle: nil)
        let longText = String(repeating: "a", count: 10_001)
        let selection = TextSelection(rawText: longText, sourceApp: context)
        XCTAssertTrue(selection.isLong)
    }

    func testIsLongForShortText() {
        let context = AppContext(bundleID: "com.apple.TextEdit", processID: 1234, windowTitle: nil)
        let selection = TextSelection(rawText: "Short text", sourceApp: context)
        XCTAssertFalse(selection.isLong)
    }

    func testSendableConformance() {
        let context = AppContext(bundleID: "com.apple.TextEdit", processID: 1234, windowTitle: nil)
        let selection: any Sendable = TextSelection(rawText: "Hello", sourceApp: context)
        XCTAssertTrue(selection is TextSelection)
    }

    func testStoresRuntimeContextWhenProvided() {
        let context = AppContext(bundleID: "com.hancom.hwp", processID: 99, windowTitle: "report.hwpx")
        let runtimeContext = TextSelectionRuntimeContext(
            utf16Range: TextSelectionRuntimeRange(location: 10, length: 5),
            leadingContext: "Before ",
            trailingContext: " After",
            containerUTF16Length: 120
        )

        let selection = TextSelection(
            rawText: "Hello",
            sourceApp: context,
            runtimeContext: runtimeContext
        )

        XCTAssertEqual(selection.runtimeContext, runtimeContext)
    }

    func testStoresRuntimeBoundsWhenProvided() {
        let context = AppContext(bundleID: "com.hancom.hwp", processID: 100, windowTitle: "report.hwpx")
        let bounds = CGRect(x: 120, y: 340, width: 220, height: 24)
        let popupAnchorRect = CGRect(x: 312, y: 340, width: 18, height: 24)
        let runtimeContext = TextSelectionRuntimeContext(
            utf16Range: TextSelectionRuntimeRange(location: 4, length: 8),
            leadingContext: "",
            trailingContext: "",
            containerUTF16Length: 32,
            boundsInScreen: bounds,
            popupAnchorRectInScreen: popupAnchorRect
        )

        let selection = TextSelection(
            rawText: "선택 문단",
            sourceApp: context,
            runtimeContext: runtimeContext
        )

        XCTAssertEqual(selection.runtimeContext?.boundsInScreen, bounds)
        XCTAssertEqual(selection.runtimeContext?.effectivePopupAnchorRect, popupAnchorRect)
    }

    func testPopupAnchorFallsBackToSelectionBoundsWhenNotProvided() {
        let bounds = CGRect(x: 120, y: 340, width: 220, height: 24)
        let runtimeContext = TextSelectionRuntimeContext(
            utf16Range: TextSelectionRuntimeRange(location: 2, length: 4),
            leadingContext: "",
            trailingContext: "",
            containerUTF16Length: 12,
            boundsInScreen: bounds
        )

        XCTAssertEqual(runtimeContext.effectivePopupAnchorRect, bounds)
    }
}
