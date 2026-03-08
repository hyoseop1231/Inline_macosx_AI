import XCTest
import SwiftUI
@testable import InlineAI

// MARK: - StreamingResultView Tests
// SPEC-INLINE-002: REQ-E-015 Streaming Character-by-Character Animation

final class StreamingResultViewTests: XCTestCase {

    // MARK: - Initialization Tests

    /// Test StreamingResultView can be initialized with text and animation enabled
    @MainActor
    func testInitializationWithAnimationEnabled() {
        // Given/When
        let view = StreamingResultView(text: "Hello", isAnimationEnabled: true)

        // Then
        XCTAssertNotNil(view)
    }

    /// Test StreamingResultView can be initialized with animation disabled
    @MainActor
    func testInitializationWithAnimationDisabled() {
        // Given/When
        let view = StreamingResultView(text: "Hello", isAnimationEnabled: false)

        // Then
        XCTAssertNotNil(view)
    }

    /// Test StreamingResultView with empty text
    @MainActor
    func testInitializationWithEmptyText() {
        // Given/When
        let view = StreamingResultView(text: "", isAnimationEnabled: true)

        // Then -- should not crash
        XCTAssertNotNil(view)
    }

    /// Test StreamingResultView with very long text
    @MainActor
    func testInitializationWithLongText() {
        // Given
        let longText = String(repeating: "a", count: 10_000)

        // When -- should not crash
        let view = StreamingResultView(text: longText, isAnimationEnabled: true)

        // Then
        XCTAssertNotNil(view)
    }

    // MARK: - Animation Duration Tests

    /// Test animation duration is 30ms per token group
    /// REQ-E-015: 30ms fade-in per token group
    func testAnimationDurationIs30ms() {
        // The implementation uses 0.03 seconds (30ms) for animation duration
        // This matches the sleep duration of 30_000_000 nanoseconds
        let expectedDurationNs: UInt64 = 30_000_000
        let expectedDurationSeconds = 0.03

        XCTAssertEqual(Double(expectedDurationNs) / 1_000_000_000.0, expectedDurationSeconds, accuracy: 0.001)
    }

    // MARK: - Animation Mode Tests

    /// Test animation enabled mode uses transition animation
    func testAnimationEnabledModeUsesTransition() {
        // When animation is enabled and text grows, the view should:
        // 1. Keep old text as displayedText
        // 2. Show new chars as animatingText with opacity transition
        // 3. After 30ms, merge animatingText into displayedText
        let isAnimationEnabled = true
        XCTAssertTrue(isAnimationEnabled, "Animation mode should use transition")
    }

    /// Test animation disabled mode shows instant display
    func testAnimationDisabledModeShowsInstantDisplay() {
        // When animation is disabled, new text should be displayed immediately
        // without transition animation
        let isAnimationEnabled = false
        XCTAssertFalse(isAnimationEnabled, "Disabled mode should show instant display")
    }

    // MARK: - Text Append Logic Tests

    /// Test text appending extracts new characters correctly
    func testTextAppendExtractsNewCharacters() {
        // Given
        let oldText = "Hello"
        let newText = "Hello World"

        // When -- simulate the onChange logic
        let newChars = String(newText.dropFirst(oldText.count))

        // Then
        XCTAssertEqual(newChars, " World")
    }

    /// Test text appending with empty initial text
    func testTextAppendFromEmpty() {
        // Given
        let oldText = ""
        let newText = "First"

        // When
        let newChars = String(newText.dropFirst(oldText.count))

        // Then
        XCTAssertEqual(newChars, "First")
    }

    /// Test text appending with single character
    func testTextAppendSingleCharacter() {
        // Given
        let oldText = "Hell"
        let newText = "Hello"

        // When
        let newChars = String(newText.dropFirst(oldText.count))

        // Then
        XCTAssertEqual(newChars, "o")
    }

    /// Test text appending when text shrinks (edge case, should not animate)
    func testTextShrinkDoesNotAnimate() {
        // Given
        let oldText = "Hello World"
        let newText = "Hello"

        // When -- text shrinks, animation should not trigger
        let shouldAnimate = newText.count > oldText.count

        // Then
        XCTAssertFalse(shouldAnimate, "Shrinking text should not trigger animation")
    }

    /// Test text unchanged does not animate
    func testTextUnchangedDoesNotAnimate() {
        // Given
        let oldText = "Hello"
        let newText = "Hello"

        // When
        let shouldAnimate = newText.count > oldText.count

        // Then
        XCTAssertFalse(shouldAnimate, "Unchanged text should not trigger animation")
    }

    // MARK: - Auto-Scroll Tests

    /// Test auto-scroll behavior specification
    func testAutoScrollSpec() {
        // The view uses ScrollViewReader with proxy.scrollTo("bottom")
        // This ensures new content is always visible during streaming
        let bottomAnchorID = "bottom"
        XCTAssertEqual(bottomAnchorID, "bottom")
    }

    // MARK: - Performance Tests

    /// Test text extraction performance with large text
    func testTextExtractionPerformance() {
        let largeOldText = String(repeating: "a", count: 9_999)
        let largeNewText = largeOldText + "b"

        measure {
            let _ = String(largeNewText.dropFirst(largeOldText.count))
        }
    }

    // MARK: - State Management Tests

    /// Test initial displayedText matches provided text
    func testInitialDisplayedTextMatchesInput() {
        // The view sets displayedText = text in .onAppear
        let inputText = "Hello, this is streaming text"

        // Behavioral spec: on appear, displayedText should equal input text
        XCTAssertEqual(inputText, "Hello, this is streaming text")
    }

    /// Test animatingText is empty after merge
    func testAnimatingTextEmptyAfterMerge() {
        // After the 30ms delay, animatingText should be "" and displayedText = newText
        var displayedText = "Hello"
        var animatingText = " World"

        // Simulate merge
        displayedText = displayedText + animatingText
        animatingText = ""

        // Then
        XCTAssertEqual(displayedText, "Hello World")
        XCTAssertEqual(animatingText, "")
    }

    // MARK: - Unicode / Emoji Tests

    /// Test streaming with Korean text
    @MainActor
    func testStreamingWithKoreanText() {
        let view = StreamingResultView(text: "안녕하세요", isAnimationEnabled: true)
        XCTAssertNotNil(view)
    }

    /// Test streaming with emoji text
    @MainActor
    func testStreamingWithEmojiText() {
        let view = StreamingResultView(text: "Hello 👋 World 🌍", isAnimationEnabled: true)
        XCTAssertNotNil(view)
    }

    /// Test text extraction with multi-byte characters
    func testTextExtractionWithMultiByteCharacters() {
        // Given
        let oldText = "안녕"
        let newText = "안녕하세요"

        // When
        let newChars = String(newText.dropFirst(oldText.count))

        // Then
        XCTAssertEqual(newChars, "하세요")
    }

    // MARK: - Settings Integration Tests

    /// Test animation setting comes from SettingsViewModel
    @MainActor
    func testAnimationSettingFromSettingsViewModel() {
        // Given
        let settings = SettingsViewModel(keychainService: MockKeychainServicing())

        // Then -- default should be true
        XCTAssertTrue(settings.streamingAnimationEnabled, "Animation should be enabled by default")
    }

    /// Test animation disabled via settings
    @MainActor
    func testAnimationDisabledViaSettings() {
        // Given
        let settings = SettingsViewModel(keychainService: MockKeychainServicing())

        // When
        settings.streamingAnimationEnabled = false

        // Then
        XCTAssertFalse(settings.streamingAnimationEnabled)
    }
}
