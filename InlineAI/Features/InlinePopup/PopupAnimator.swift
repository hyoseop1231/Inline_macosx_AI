import AppKit

// @MX:NOTE: PopupAnimator provides Core Animation-based popup transitions
// REQ-E-006: Popup appear animation (fade + scale, 150ms, ease-out)
// REQ-E-007: Popup dismiss animation (fade + scale, 100ms, ease-in)
// REQ-N-003: Animation must not block user input

/// Protocol for popup animation to enable testability
@MainActor
protocol PopupAnimating {
    func animateAppear(for view: NSView)
    func animateDismiss(for view: NSView, completion: @escaping () -> Void)
}

/// Core Animation-based popup animator
/// @MainActor isolated for thread-safe layer access
@MainActor
struct PopupAnimator: PopupAnimating {

    // MARK: - Animation Constants

    /// Appear animation duration (150ms)
    /// REQ-E-006: AC-E006-3
    private let appearDuration: CFTimeInterval = 0.15

    /// Dismiss animation duration (100ms)
    /// REQ-E-007: AC-E007-3
    private let dismissDuration: CFTimeInterval = 0.10

    /// Initial scale for appear animation
    private let appearInitialScale: CGFloat = 0.95

    /// Final scale for dismiss animation
    private let dismissFinalScale: CGFloat = 0.95

    // MARK: - Public Methods

    /// Animates popup appearance with fade-in and scale-up
    /// REQ-E-006: AC-E006-1 through AC-E006-5
    /// - Parameter view: The view to animate
    func animateAppear(for view: NSView) {
        // Check for reduced motion preference
        // REQ-N-003: If reduce motion enabled, skip animation
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else {
            // Set final state immediately
            view.layer?.opacity = 1.0
            view.layer?.transform = CATransform3DIdentity
            return
        }

        // Ensure layer exists
        guard let layer = view.layer else { return }

        // Set initial state
        layer.opacity = 0.0
        layer.transform = CATransform3DMakeScale(appearInitialScale, appearInitialScale, 1.0)

        // Create opacity animation
        let opacityAnimation = CABasicAnimation(keyPath: "opacity")
        opacityAnimation.fromValue = 0.0
        opacityAnimation.toValue = 1.0
        opacityAnimation.duration = appearDuration
        opacityAnimation.timingFunction = CAMediaTimingFunction(name: .easeOut)

        // Create scale animation
        let scaleAnimation = CABasicAnimation(keyPath: "transform.scale")
        scaleAnimation.fromValue = appearInitialScale
        scaleAnimation.toValue = 1.0
        scaleAnimation.duration = appearDuration
        scaleAnimation.timingFunction = CAMediaTimingFunction(name: .easeOut)

        // Create animation group
        let animationGroup = CAAnimationGroup()
        animationGroup.animations = [opacityAnimation, scaleAnimation]
        animationGroup.duration = appearDuration
        animationGroup.fillMode = .forwards
        animationGroup.isRemovedOnCompletion = false

        // Apply animation
        layer.add(animationGroup, forKey: "appearAnimation")

        // Set final state
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.opacity = 1.0
        layer.transform = CATransform3DIdentity
        CATransaction.commit()
    }

    /// Animates popup dismissal with fade-out and scale-down
    /// REQ-E-007: AC-E007-1 through AC-E007-5
    /// - Parameters:
    ///   - view: The view to animate
    ///   - completion: Callback when animation completes
    func animateDismiss(for view: NSView, completion: @escaping () -> Void) {
        // Check for reduced motion preference
        // REQ-N-003: If reduce motion enabled, call completion immediately
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else {
            completion()
            return
        }

        // Ensure layer exists
        guard let layer = view.layer else {
            completion()
            return
        }

        // In tests/offscreen contexts there is no backing window, so finish immediately.
        if view.window == nil {
            layer.opacity = 0.0
            layer.transform = CATransform3DMakeScale(dismissFinalScale, dismissFinalScale, 1.0)
            completion()
            return
        }

        // Ensure completion runs once even if Core Animation completion does not fire in offscreen/test contexts.
        var didComplete = false
        let completeOnce = {
            guard !didComplete else { return }
            didComplete = true
            completion()
        }

        // Use CATransaction for completion callback
        CATransaction.begin()
        CATransaction.setCompletionBlock {
            completeOnce()
        }

        // Create opacity animation
        let opacityAnimation = CABasicAnimation(keyPath: "opacity")
        opacityAnimation.fromValue = 1.0
        opacityAnimation.toValue = 0.0
        opacityAnimation.duration = dismissDuration
        opacityAnimation.timingFunction = CAMediaTimingFunction(name: .easeIn)

        // Create scale animation
        let scaleAnimation = CABasicAnimation(keyPath: "transform.scale")
        scaleAnimation.fromValue = 1.0
        scaleAnimation.toValue = dismissFinalScale
        scaleAnimation.duration = dismissDuration
        scaleAnimation.timingFunction = CAMediaTimingFunction(name: .easeIn)

        // Create animation group
        let animationGroup = CAAnimationGroup()
        animationGroup.animations = [opacityAnimation, scaleAnimation]
        animationGroup.duration = dismissDuration
        animationGroup.fillMode = .forwards
        animationGroup.isRemovedOnCompletion = false

        // Apply animation
        layer.add(animationGroup, forKey: "dismissAnimation")

        // Set final state
        CATransaction.setDisableActions(true)
        layer.opacity = 0.0
        layer.transform = CATransform3DMakeScale(dismissFinalScale, dismissFinalScale, 1.0)

        CATransaction.commit()

        // Fallback completion in case the transaction callback is skipped.
        DispatchQueue.main.asyncAfter(deadline: .now() + dismissDuration + 0.05) {
            completeOnce()
        }
    }
}

// MARK: - Mock Animator for Testing

/// Mock animator for unit testing without actual animation
@MainActor
final class MockPopupAnimator: PopupAnimating {
    /// Tracks if animateAppear was called
    private(set) var appearCalled = false

    /// Tracks if animateDismiss was called
    private(set) var dismissCalled = false

    /// Tracks view passed to animateAppear
    private(set) var appearedView: NSView?

    /// Tracks view passed to animateDismiss
    private(set) var dismissedView: NSView?

    func animateAppear(for view: NSView) {
        appearCalled = true
        appearedView = view
        // Set final state immediately for testing
        view.layer?.opacity = 1.0
        view.layer?.transform = CATransform3DIdentity
    }

    func animateDismiss(for view: NSView, completion: @escaping () -> Void) {
        dismissCalled = true
        dismissedView = view
        // Call completion immediately for testing
        completion()
    }

    /// Resets tracking state
    func reset() {
        appearCalled = false
        dismissCalled = false
        appearedView = nil
        dismissedView = nil
    }
}
