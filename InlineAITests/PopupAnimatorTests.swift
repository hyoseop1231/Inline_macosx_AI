import XCTest
import AppKit
@testable import InlineAI

// MARK: - PopupAnimator Tests
// SPEC-INLINE-002: REQ-E-006 Popup Appear Animation, REQ-E-007 Popup Dismiss Animation

@MainActor
final class PopupAnimatorTests: XCTestCase {

    // MARK: - Protocol Conformance Tests

    /// Test PopupAnimator conforms to PopupAnimating protocol
    func testPopupAnimatorConformsToProtocol() {
        let animator: PopupAnimating = PopupAnimator()
        XCTAssertNotNil(animator)
    }

    /// Test MockPopupAnimator conforms to PopupAnimating protocol
    func testMockPopupAnimatorConformsToProtocol() {
        let mock: PopupAnimating = MockPopupAnimator()
        XCTAssertNotNil(mock)
    }

    // MARK: - Appear Animation Tests

    /// Test animateAppear does not crash with a valid layer-backed view
    func testAnimateAppearDoesNotCrash() {
        // Given
        let animator = PopupAnimator()
        let view = NSView(frame: NSRect(x: 0, y: 0, width: 100, height: 100))
        view.wantsLayer = true

        // When -- should not crash
        animator.animateAppear(for: view)

        // Then
        XCTAssertNotNil(view.layer)
    }

    /// Test animateAppear with no layer does not crash
    func testAnimateAppearNoLayerDoesNotCrash() {
        // Given
        let animator = PopupAnimator()
        let view = NSView(frame: NSRect(x: 0, y: 0, width: 100, height: 100))
        // Intentionally not setting wantsLayer = true

        // When -- should not crash
        animator.animateAppear(for: view)

        // Then
        XCTAssertTrue(true, "Should handle missing layer gracefully")
    }

    /// Test animateAppear sets final opacity to 1.0
    func testAnimateAppearSetsOpacityToOne() {
        // Given
        let animator = PopupAnimator()
        let view = NSView(frame: NSRect(x: 0, y: 0, width: 100, height: 100))
        view.wantsLayer = true
        view.layer?.opacity = 0.0

        // When
        animator.animateAppear(for: view)

        // Then -- final state should be fully opaque
        XCTAssertEqual(view.layer?.opacity ?? 0, 1.0, accuracy: 0.001)
    }

    /// Test animateAppear sets final transform to identity
    func testAnimateAppearSetsIdentityTransform() {
        // Given
        let animator = PopupAnimator()
        let view = NSView(frame: NSRect(x: 0, y: 0, width: 100, height: 100))
        view.wantsLayer = true

        // When
        animator.animateAppear(for: view)

        // Then -- final state should be identity transform
        let transform = view.layer?.transform ?? CATransform3DIdentity
        XCTAssertTrue(CATransform3DIsIdentity(transform), "Final transform should be identity")
    }

    // MARK: - Dismiss Animation Tests

    /// Test animateDismiss calls completion block
    func testAnimateDismissCallsCompletion() {
        // Given
        let animator = PopupAnimator()
        let view = NSView(frame: NSRect(x: 0, y: 0, width: 100, height: 100))
        view.wantsLayer = true

        let completionExpectation = expectation(description: "Completion called")

        // When
        animator.animateDismiss(for: view) {
            completionExpectation.fulfill()
        }

        // Then
        wait(for: [completionExpectation], timeout: 2.0)
    }

    /// Test animateDismiss with no layer calls completion immediately
    func testAnimateDismissNoLayerCallsCompletion() {
        // Given
        let animator = PopupAnimator()
        let view = NSView(frame: NSRect(x: 0, y: 0, width: 100, height: 100))
        // No layer

        let completionExpectation = expectation(description: "Completion called")

        // When
        animator.animateDismiss(for: view) {
            completionExpectation.fulfill()
        }

        // Then -- completion should be called immediately when no layer
        wait(for: [completionExpectation], timeout: 1.0)
    }

    /// Test animateDismiss sets final opacity to 0
    func testAnimateDismissSetsOpacityToZero() {
        // Given
        let animator = PopupAnimator()
        let view = NSView(frame: NSRect(x: 0, y: 0, width: 100, height: 100))
        view.wantsLayer = true
        view.layer?.opacity = 1.0

        let completionExpectation = expectation(description: "Completion")

        // When
        animator.animateDismiss(for: view) {
            completionExpectation.fulfill()
        }

        wait(for: [completionExpectation], timeout: 2.0)

        // Then
        XCTAssertEqual(view.layer?.opacity ?? 1, 0.0, accuracy: 0.001)
    }

    // MARK: - Rapid Sequence Tests

    /// Test rapid appear/dismiss sequence does not crash
    func testRapidAppearDismissSequence() {
        // Given
        let animator = PopupAnimator()
        let view = NSView(frame: NSRect(x: 0, y: 0, width: 100, height: 100))
        view.wantsLayer = true

        // When -- rapid sequence
        for _ in 0..<5 {
            animator.animateAppear(for: view)
            let exp = expectation(description: "dismiss")
            animator.animateDismiss(for: view) {
                exp.fulfill()
            }
            wait(for: [exp], timeout: 1.0)
        }

        // Then
        XCTAssertTrue(true, "Rapid animation sequences should complete without crashes")
    }

    // MARK: - Zero-Sized View Tests

    /// Test animation with zero-sized view
    func testAnimationWithZeroSizedView() {
        // Given
        let animator = PopupAnimator()
        let view = NSView(frame: .zero)
        view.wantsLayer = true

        // When -- should not crash
        animator.animateAppear(for: view)

        let exp = expectation(description: "dismiss")
        animator.animateDismiss(for: view) {
            exp.fulfill()
        }
        wait(for: [exp], timeout: 1.0)

        // Then
        XCTAssertTrue(true, "Animation should handle zero-sized views gracefully")
    }

    // MARK: - MockPopupAnimator Tests

    /// Test MockPopupAnimator tracks appear calls
    func testMockTracksAppearCalls() {
        // Given
        let mock = MockPopupAnimator()
        let view = NSView(frame: NSRect(x: 0, y: 0, width: 100, height: 100))

        XCTAssertFalse(mock.appearCalled)
        XCTAssertNil(mock.appearedView)

        // When
        mock.animateAppear(for: view)

        // Then
        XCTAssertTrue(mock.appearCalled)
        XCTAssertTrue(mock.appearedView === view)
    }

    /// Test MockPopupAnimator tracks dismiss calls
    func testMockTracksDismissCalls() {
        // Given
        let mock = MockPopupAnimator()
        let view = NSView(frame: NSRect(x: 0, y: 0, width: 100, height: 100))

        XCTAssertFalse(mock.dismissCalled)

        // When
        var completionCalled = false
        mock.animateDismiss(for: view) {
            completionCalled = true
        }

        // Then
        XCTAssertTrue(mock.dismissCalled)
        XCTAssertTrue(mock.dismissedView === view)
        XCTAssertTrue(completionCalled, "Mock should call completion immediately")
    }

    /// Test MockPopupAnimator reset clears state
    func testMockResetClearsState() {
        // Given
        let mock = MockPopupAnimator()
        let view = NSView(frame: NSRect(x: 0, y: 0, width: 100, height: 100))
        mock.animateAppear(for: view)
        mock.animateDismiss(for: view) {}

        XCTAssertTrue(mock.appearCalled)
        XCTAssertTrue(mock.dismissCalled)

        // When
        mock.reset()

        // Then
        XCTAssertFalse(mock.appearCalled)
        XCTAssertFalse(mock.dismissCalled)
        XCTAssertNil(mock.appearedView)
        XCTAssertNil(mock.dismissedView)
    }

    /// Test MockPopupAnimator sets layer state for appear
    func testMockSetsLayerStateOnAppear() {
        // Given
        let mock = MockPopupAnimator()
        let view = NSView(frame: NSRect(x: 0, y: 0, width: 100, height: 100))
        view.wantsLayer = true
        view.layer?.opacity = 0.0

        // When
        mock.animateAppear(for: view)

        // Then
        XCTAssertEqual(view.layer?.opacity, 1.0, accuracy: 0.001)
    }
}
