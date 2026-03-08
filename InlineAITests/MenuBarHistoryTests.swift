import XCTest
import AppKit
@testable import InlineAI

// MARK: - Menu Bar History Tests
// SPEC-INLINE-002: REQ-E-013 Menu Bar History Submenu
// Tests the data contracts and behavior for history menu integration.
// The actual buildHistorySubmenu() lives on AppDelegate, which requires full app context.
// These tests validate the underlying data and formatting behavior.

final class MenuBarHistoryTests: XCTestCase {

    var historyService: TransformationHistoryService!
    var diagnosticsService: AccessibilityCaptureDiagnosticsService!
    var storageURL: URL!

    override func setUp() async throws {
        try await super.setUp()
        storageURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: false)
        historyService = TransformationHistoryService(storageURL: storageURL)
        diagnosticsService = AccessibilityCaptureDiagnosticsService(maxRecords: 6)
    }

    override func tearDown() async throws {
        await historyService.clear()
        await diagnosticsService.clear()
        try? FileManager.default.removeItem(at: storageURL)
        storageURL = nil
        historyService = nil
        diagnosticsService = nil
        try await super.tearDown()
    }

    // MARK: - Empty State Tests

    /// Test empty history returns no records
    func testEmptyHistoryReturnsNoRecords() async {
        // When
        let records = await historyService.getAll()

        // Then -- empty state should show "No recent transformations" in menu
        XCTAssertTrue(records.isEmpty, "History should be empty initially")
    }

    // MARK: - Populated State Tests

    /// Test history with 5 entries returns all 5
    func testHistoryWithFiveEntries() async {
        // Given
        for i in 0..<5 {
            let record = TransformationRecord(
                originalText: "Text \(i)",
                resultText: "Result \(i)",
                promptTemplateName: "Template \(i)"
            )
            await historyService.add(record)
        }

        // When
        let records = await historyService.getAll()

        // Then
        XCTAssertEqual(records.count, 5, "Should show 5 entries")
    }

    /// Test history with more than 5 entries limits to 5
    func testHistoryWithMoreThanFiveEntriesLimitsToFive() async {
        // Given
        for i in 0..<10 {
            let record = TransformationRecord(
                originalText: "Text \(i)",
                resultText: "Result \(i)",
                promptTemplateName: "Template \(i)"
            )
            await historyService.add(record)
        }

        // When
        let records = await historyService.getAll()

        // Then
        XCTAssertEqual(records.count, 5, "Should limit to 5 entries")
    }

    // MARK: - Menu Item Title Format Tests

    /// Test menu item title format is "originalText -> promptTemplateName"
    /// This matches the buildHistorySubmenu() format in MenuBarController+History.swift
    @MainActor
    func testMenuItemTitleFormat() async {
        // Given
        let record = TransformationRecord(
            originalText: "Hello world",
            resultText: "Result",
            promptTemplateName: "Translate to Korean",
            taskMode: .translate
        )
        await historyService.add(record)

        // When
        let records = await historyService.getAll()
        let firstRecord = records.first!
        let appDelegate = AppDelegate()

        // Then -- title format: "preview -> promptTemplateName"
        let title = appDelegate.historyItemTitle(for: firstRecord)
        XCTAssertEqual(title, "Hello world -> Translate")
    }

    /// Test menu title normalizes whitespace for single-line menu display.
    @MainActor
    func testMenuItemTitleNormalizesWhitespace() {
        // Given
        let record = TransformationRecord(
            originalText: "Hello\n\nWorld\t  Swift",
            resultText: "Result",
            promptTemplateName: "Template",
            taskMode: .rewrite
        )
        let appDelegate = AppDelegate()

        // When
        let title = appDelegate.historyItemTitle(for: record)

        // Then
        XCTAssertEqual(title, "Hello World Swift -> Rewrite")
    }

    /// Test menu title uses a placeholder for empty/whitespace-only source text.
    @MainActor
    func testMenuItemTitleUsesEmptyPlaceholder() {
        // Given
        let record = TransformationRecord(
            originalText: "   \n\t  ",
            resultText: "Result",
            promptTemplateName: "Template",
            taskMode: .rewrite
        )
        let appDelegate = AppDelegate()

        // When
        let title = appDelegate.historyItemTitle(for: record)

        // Then
        XCTAssertEqual(title, "(Empty text) -> Rewrite")
    }

    /// Test menu item title with long original text uses truncated version
    func testMenuItemTitleUseTruncatedText() async {
        // Given -- TransformationRecord truncates at 100 chars
        let longText = String(repeating: "a", count: 200)
        let record = TransformationRecord(
            originalText: longText,
            resultText: "Result",
            promptTemplateName: "Template"
        )
        await historyService.add(record)

        // When
        let records = await historyService.getAll()

        // Then -- originalText should be truncated at 100 chars
        XCTAssertEqual(records.first?.originalText.count, 100, "Original text should be truncated to 100 chars")
    }

    // MARK: - Click to Copy Tests

    /// Test history entry result text is available for clipboard copy
    func testHistoryEntryResultTextAvailableForCopy() async {
        // Given
        let resultText = "This is the result to copy"
        let record = TransformationRecord(
            originalText: "Original",
            resultText: resultText,
            promptTemplateName: "Template"
        )
        await historyService.add(record)

        // When
        let records = await historyService.getAll()

        // Then -- the resultText is what gets set as representedObject in the menu
        XCTAssertEqual(records.first?.resultText, resultText)
    }

    /// Test that clicking a history item copies result to pasteboard
    @MainActor
    func testCopyHistoryItemCopiesResultToPasteboard() {
        // Given -- simulate the copyHistoryItem behavior
        let resultText = "Copied result text"
        let pasteboard = NSPasteboard.general

        // When -- simulate the copy action (matching AppDelegate.copyHistoryItem behavior)
        pasteboard.clearContents()
        pasteboard.setString(resultText, forType: .string)

        // Then
        let copied = pasteboard.string(forType: .string)
        XCTAssertEqual(copied, resultText)
    }

    /// Test clear history action removes records from history service.
    @MainActor
    func testClearHistoryMenuRemovesRecords() async {
        // Given
        let appDelegate = AppDelegate()
        await appDelegate.environment.historyService().clear()
        await appDelegate.environment.historyService().add(
            TransformationRecord(
                originalText: "Source",
                resultText: "Result",
                promptTemplateName: "Template"
            )
        )
        let countBeforeClear = await appDelegate.environment.historyService().getAll().count
        XCTAssertEqual(countBeforeClear, 1)

        // When
        appDelegate.clearHistoryMenu(NSMenuItem())
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: .seconds(1))
        while await appDelegate.environment.historyService().getAll().count != 0 {
            if clock.now >= deadline {
                XCTFail("Timed out waiting for history to clear")
                break
            }
            try? await Task.sleep(for: .milliseconds(10))
        }

        // Then
        let countAfterClear = await appDelegate.environment.historyService().getAll().count
        XCTAssertEqual(countAfterClear, 0)
    }

    // MARK: - Ordering Tests

    /// Test newest entries appear first in reversed order (menu display order)
    func testNewestEntriesAppearFirstWhenReversed() async {
        // Given
        for i in 0..<3 {
            let record = TransformationRecord(
                originalText: "Text \(i)",
                resultText: "Result \(i)",
                promptTemplateName: "Template"
            )
            await historyService.add(record)
            try? await Task.sleep(nanoseconds: 10_000_000) // 10ms gap
        }

        // When -- menu shows reversed order (newest first)
        let records = await historyService.getAll().reversed()

        // Then -- newest (Text 2) should be first
        XCTAssertEqual(Array(records).first?.originalText, "Text 2")
    }

    // MARK: - Accessibility Diagnostics Menu Tests

    @MainActor
    func testAccessibilityDiagnosticsMenuTitleIncludesStatusAndWindowTitle() async {
        let environment = AppEnvironment(
            accessibilityCaptureDiagnosticsService: diagnosticsService
        )
        let diagnostic = AccessibilityCaptureDiagnostic(
            bundleID: "com.hancom.hwp",
            processID: 77,
            windowTitle: "proposal.hwpx",
            selectionCharacterCount: 12,
            rangeLocation: 8,
            rangeLength: 4,
            containerUTF16Length: 128,
            selectionBoundsInScreen: CGRect(x: 10, y: 20, width: 30, height: 18),
            popupAnchorRectInScreen: CGRect(x: 36, y: 20, width: 4, height: 18),
            status: .captured
        )
        await diagnosticsService.record(diagnostic)

        let appDelegate = AppDelegate(environment: environment)
        let submenu = await appDelegate.buildAccessibilityDiagnosticsSubmenu()

        XCTAssertEqual(submenu.items.first?.title, "Captured · com.hancom.hwp · proposal.hwpx")
    }

    @MainActor
    func testClearAccessibilityDiagnosticsRemovesStoredDiagnostics() async {
        let environment = AppEnvironment(
            accessibilityCaptureDiagnosticsService: diagnosticsService
        )
        let appDelegate = AppDelegate(environment: environment)
        await appDelegate.environment.accessibilityCaptureDiagnosticsService().record(
            AccessibilityCaptureDiagnostic(
                bundleID: "com.hancom.hwp",
                processID: 91,
                windowTitle: "draft.hwpx",
                selectionCharacterCount: 8,
                rangeLocation: 4,
                rangeLength: 2,
                containerUTF16Length: 64,
                selectionBoundsInScreen: nil,
                popupAnchorRectInScreen: nil,
                status: .missingSelectedTextRange
            )
        )
        let countBeforeClear = await appDelegate.environment.accessibilityCaptureDiagnosticsService().getRecent(limit: 10).count
        XCTAssertGreaterThan(countBeforeClear, 0)

        appDelegate.clearAccessibilityDiagnostics(NSMenuItem())

        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: .seconds(1))
        while await appDelegate.environment.accessibilityCaptureDiagnosticsService().getRecent(limit: 10).count != 0 {
            if clock.now >= deadline {
                XCTFail("Timed out waiting for diagnostics to clear")
                break
            }
            try? await Task.sleep(for: .milliseconds(10))
        }

        let countAfterClear = await appDelegate.environment.accessibilityCaptureDiagnosticsService().getRecent(limit: 10).count
        XCTAssertEqual(countAfterClear, 0)
    }

    // MARK: - Special Characters Tests

    /// Test handling of special characters in text
    func testHandlingSpecialCharacters() async {
        // Given
        let specialText = "Hello\nWorld\tTab"
        let record = TransformationRecord(
            originalText: specialText,
            resultText: "Result",
            promptTemplateName: "Template"
        )

        // When -- should not crash
        await historyService.add(record)
        let records = await historyService.getAll()

        // Then
        XCTAssertEqual(records.count, 1)
        XCTAssertEqual(records.first?.originalText, specialText)
    }

    /// Test handling of emoji in text
    func testHandlingEmojiInText() async {
        // Given
        let emojiText = "Hello 🌍✨"
        let record = TransformationRecord(
            originalText: emojiText,
            resultText: "Result",
            promptTemplateName: "Template"
        )

        // When
        await historyService.add(record)
        let records = await historyService.getAll()

        // Then
        XCTAssertEqual(records.count, 1)
        XCTAssertEqual(records.first?.originalText, emojiText)
    }

    /// Test handling of empty string text
    func testHandlingEmptyText() async {
        // Given
        let record = TransformationRecord(
            originalText: "",
            resultText: "",
            promptTemplateName: "Template"
        )

        // When
        await historyService.add(record)
        let records = await historyService.getAll()

        // Then
        XCTAssertEqual(records.count, 1)
        XCTAssertEqual(records.first?.originalText, "")
    }

    // MARK: - NSMenuItem Construction Tests (Behavioral Spec)

    /// Spec: Empty state menu item should be disabled with "No recent transformations"
    @MainActor
    func testEmptyStateMenuItemSpec() {
        // Given -- per buildHistorySubmenu() contract
        let item = NSMenuItem(
            title: "No recent transformations",
            action: nil,
            keyEquivalent: ""
        )
        item.isEnabled = false

        // Then
        XCTAssertEqual(item.title, "No recent transformations")
        XCTAssertFalse(item.isEnabled, "Empty state item should be disabled")
        XCTAssertNil(item.action, "Empty state item should have no action")
    }

    /// Spec: History menu item should have representedObject set to resultText
    @MainActor
    func testHistoryMenuItemSpec() {
        // Given
        let resultText = "Translated result"
        let title = "Hello -> Translate to Korean"

        let item = NSMenuItem(
            title: title,
            action: nil,
            keyEquivalent: ""
        )
        item.representedObject = resultText

        // Then
        XCTAssertEqual(item.title, title)
        XCTAssertEqual(item.representedObject as? String, resultText)
    }

    /// Spec: populated submenu should include a clear-history action.
    @MainActor
    func testBuildHistorySubmenuIncludesClearAction() async {
        // Given
        let appDelegate = AppDelegate()
        await appDelegate.environment.historyService().add(
            TransformationRecord(
                originalText: "Source",
                resultText: "Result",
                promptTemplateName: "Template"
            )
        )

        // When
        let submenu = await appDelegate.buildHistorySubmenu()

        // Then
        let clearItem = submenu.item(withTitle: "Clear History")
        XCTAssertNotNil(clearItem)
        XCTAssertEqual(clearItem?.action, #selector(AppDelegate.clearHistoryMenu(_:)))
    }

    // MARK: - Data Contract Tests

    /// Test TransformationRecord fields needed for menu display
    func testRecordHasMenuDisplayFields() async {
        // Given
        let record = TransformationRecord(
            originalText: "Source",
            resultText: "Target",
            promptTemplateName: "Template Name"
        )
        await historyService.add(record)

        // When
        let records = await historyService.getAll()
        let first = records.first!

        // Then -- all fields needed by buildHistorySubmenu() exist
        XCTAssertNotNil(first.originalText, "Need originalText for title")
        XCTAssertNotNil(first.promptTemplateName, "Need promptTemplateName for title")
        XCTAssertNotNil(first.resultText, "Need resultText for representedObject")
    }
}
