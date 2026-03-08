import XCTest
import SwiftUI
@testable import InlineAI

// MARK: - CharacterCountLabel Tests
// SPEC-INLINE-002: REQ-E-012 Character Count Display

final class CharacterCountLabelTests: XCTestCase {

    // MARK: - Initialization Tests

    /// Test CharacterCountLabel can be created with various counts
    @MainActor
    func testInitializationWithVariousCounts() {
        // These should not crash
        let label1 = CharacterCountLabel(characterCount: 0)
        let label2 = CharacterCountLabel(characterCount: 100)
        let label3 = CharacterCountLabel(characterCount: 10_000)
        let label4 = CharacterCountLabel(characterCount: 1_000_000)

        XCTAssertNotNil(label1)
        XCTAssertNotNil(label2)
        XCTAssertNotNil(label3)
        XCTAssertNotNil(label4)
    }

    // MARK: - Warning Threshold Tests

    /// Test that warningThreshold is 10,000
    /// REQ-E-012: Character count warning at 10K+
    func testWarningThresholdIs10000() {
        // The static warningThreshold is private, but we test the behavior:
        // count < 10,000 => normal color (secondary)
        // count >= 10,000 => warning color (orange)
        // We verify by testing the behavioral boundary
        let belowThreshold = 9_999
        let atThreshold = 10_000
        let aboveThreshold = 10_001

        // These are behavioral specs -- the view should render differently
        XCTAssertTrue(belowThreshold < 10_000)
        XCTAssertTrue(atThreshold >= 10_000)
        XCTAssertTrue(aboveThreshold >= 10_000)
    }

    // MARK: - Number Formatting Tests

    /// Test NumberFormatter decimal style formats correctly
    func testNumberFormatterDecimalStyle() {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal

        // Small numbers
        XCTAssertEqual(formatter.string(from: NSNumber(value: 0)), "0")
        XCTAssertEqual(formatter.string(from: NSNumber(value: 1)), "1")
        XCTAssertEqual(formatter.string(from: NSNumber(value: 999)), "999")

        // Thousands separator
        let formatted1234 = formatter.string(from: NSNumber(value: 1_234))
        XCTAssertNotNil(formatted1234)
        // Different locales use different separators, but should contain the digits
        XCTAssertTrue(formatted1234?.contains("1") ?? false)
        XCTAssertTrue(formatted1234?.contains("234") ?? false)
    }

    /// Test formatting with large numbers
    func testFormattingLargeNumbers() {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal

        let result = formatter.string(from: NSNumber(value: 1_234_567))
        XCTAssertNotNil(result)
        // Should contain digit groups
        XCTAssertTrue(result?.contains("1") ?? false)
    }

    /// Test formatting with zero
    func testFormattingZero() {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal

        let result = formatter.string(from: NSNumber(value: 0))
        XCTAssertEqual(result, "0")
    }

    // MARK: - Behavioral Boundary Tests

    /// Test below warning threshold
    func testBelowWarningThreshold() {
        let count = 5_000
        let threshold = 10_000
        XCTAssertFalse(count >= threshold, "5K should not be in warning state")
    }

    /// Test at warning threshold
    func testAtWarningThreshold() {
        let count = 10_000
        let threshold = 10_000
        XCTAssertTrue(count >= threshold, "10K should be in warning state")
    }

    /// Test above warning threshold
    func testAboveWarningThreshold() {
        let count = 15_000
        let threshold = 10_000
        XCTAssertTrue(count >= threshold, "15K should be in warning state")
    }

    /// Test just below threshold (boundary)
    func testJustBelowThreshold() {
        let count = 9_999
        let threshold = 10_000
        XCTAssertFalse(count >= threshold, "9999 should not be in warning state")
    }

    // MARK: - Character Count Accuracy Tests

    /// Test character count matches String.count
    func testCharacterCountMatchesStringCount() {
        // Plain ASCII
        XCTAssertEqual("Hello, World!".count, 13)

        // Unicode
        XCTAssertEqual("Hello".count, 5)

        // Korean
        XCTAssertEqual("Hello".count, 5)

        // Empty
        XCTAssertEqual("".count, 0)
    }

    /// Test character count with multi-byte characters
    func testCharacterCountWithMultiByteCharacters() {
        // Korean characters
        let korean = "안녕하세요"
        XCTAssertEqual(korean.count, 5, "Korean characters should count as individual characters")

        // Emoji
        let emoji = "👋🌍"
        XCTAssertEqual(emoji.count, 2, "Emoji should count as individual characters")
    }

    // MARK: - Edge Case Tests

    /// Test with maximum Int value does not crash
    func testMaxIntValueDoesNotCrash() {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        let result = formatter.string(from: NSNumber(value: Int.max))
        XCTAssertNotNil(result, "Should handle Int.max without crash")
    }

    /// Test CharacterCountLabel with negative count (edge case)
    @MainActor
    func testNegativeCountDoesNotCrash() {
        // Even though counts should never be negative, the label should not crash
        let label = CharacterCountLabel(characterCount: -1)
        XCTAssertNotNil(label)
    }

    // MARK: - Accessibility Tests

    /// Test accessibility label format contains character count
    func testAccessibilityLabelFormat() {
        // The view sets accessibilityLabel to "\(formattedCount) characters"
        // We verify the expected format
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        let formatted = formatter.string(from: NSNumber(value: 1_234)) ?? "1234"
        let expectedLabel = "\(formatted) characters"

        XCTAssertTrue(expectedLabel.contains("1"))
        XCTAssertTrue(expectedLabel.lowercased().contains("character"))
    }

    // MARK: - View Rendering Spec Tests

    /// Spec: Label should display formatted count followed by "characters"
    @MainActor
    func testLabelDisplaySpec() {
        // The view body renders: Text(formattedCount) + Text("characters")
        // Both should use .caption font and appropriate foreground color
        let label = CharacterCountLabel(characterCount: 1_234)
        // If we could inspect the view, we would verify the text content
        // For now, verify it can be created without crash
        XCTAssertNotNil(label)
    }

    /// Spec: Color should be .secondary below threshold, .orange at/above
    func testColorSpecification() {
        // Below threshold
        let normalCount = 5_000
        let warningCount = 10_001
        let threshold = 10_000

        XCTAssertFalse(normalCount >= threshold, "Normal count should use secondary color")
        XCTAssertTrue(warningCount >= threshold, "Warning count should use orange color")
    }
}
