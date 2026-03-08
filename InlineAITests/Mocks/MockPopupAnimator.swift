import Foundation
import AppKit
@testable import InlineAI

// MARK: - TestPopupAnimator
// Separate mock for test-specific needs that does not conflict with MockPopupAnimator in InlineAI
// The production MockPopupAnimator in PopupAnimator.swift already conforms to PopupAnimating

/// Test-specific popup animator mock with extended tracking capabilities
/// Uses a different name to avoid conflict with InlineAI.MockPopupAnimator
@MainActor
final class TestPopupAnimator: PopupAnimating {

    // MARK: - Call Tracking

    /// Number of times animateAppear() was called
    private(set) var appearCallCount: Int = 0

    /// Number of times animateDismiss() was called
    private(set) var dismissCallCount: Int = 0

    /// Views passed to animateAppear
    private(set) var appearedViews: [NSView] = []

    /// Views passed to animateDismiss
    private(set) var dismissedViews: [NSView] = []

    /// Completion blocks captured from dismiss calls
    private var capturedCompletions: [() -> Void] = []

    // MARK: - Behavior Control

    /// If true, animations will be skipped (instant)
    var shouldSkipAnimation: Bool = true

    /// If true, simulate reduce motion preference
    var reduceMotionEnabled: Bool = false

    /// Duration to simulate for appear animation
    var appearDuration: TimeInterval = 0.15

    /// Duration to simulate for dismiss animation
    var dismissDuration: TimeInterval = 0.10

    // MARK: - PopupAnimating

    func animateAppear(for view: NSView) {
        appearCallCount += 1
        appearedViews.append(view)

        // Set final state immediately for testing
        view.layer?.opacity = 1.0
        view.layer?.transform = CATransform3DIdentity
    }

    func animateDismiss(for view: NSView, completion: @escaping () -> Void) {
        dismissCallCount += 1
        dismissedViews.append(view)
        capturedCompletions.append(completion)

        // Call completion immediately for testing
        completion()
    }

    // MARK: - Test Helpers

    /// Reset all tracking state
    func reset() {
        appearCallCount = 0
        dismissCallCount = 0
        appearedViews.removeAll()
        dismissedViews.removeAll()
        capturedCompletions.removeAll()
        shouldSkipAnimation = true
        reduceMotionEnabled = false
    }

    /// Verify appear was called
    var wasAppearCalled: Bool {
        return appearCallCount > 0
    }

    /// Verify dismiss was called
    var wasDismissCalled: Bool {
        return dismissCallCount > 0
    }
}

// MARK: - Convenience Factory

extension TestPopupAnimator {

    /// Create an animator that skips all animations
    static func noAnimation() -> TestPopupAnimator {
        let mock = TestPopupAnimator()
        mock.shouldSkipAnimation = true
        return mock
    }

    /// Create an animator with custom durations
    static func customDurations(appear: TimeInterval, dismiss: TimeInterval) -> TestPopupAnimator {
        let mock = TestPopupAnimator()
        mock.appearDuration = appear
        mock.dismissDuration = dismiss
        return mock
    }
}
