import AppKit

// @MX:NOTE: [AUTO] InlinePopupWindow is a non-activating NSPanel for floating popup
// REQ-S-003: Floating panel that does not steal focus
// REQ-N-002: No focus stealing from source application
// REQ-E-006: 150ms ease-out appear animation
// REQ-E-007: 100ms ease-in dismiss animation

/// Non-activating floating panel for inline AI popup
/// REQ-S-003: AC-S003-1 through AC-S003-4
@MainActor
class InlinePopupWindow: NSPanel {

    // MARK: - Properties

    /// Animator for appear/dismiss transitions
    private let animator: PopupAnimating

    // MARK: - Initialization

    init(contentRect: NSRect, animator: PopupAnimating = PopupAnimator()) {
        self.animator = animator

        super.init(
            contentRect: contentRect,
            styleMask: [.nonactivatingPanel, .titled, .closable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        // REQ-S-003: AC-S003-4 - Critical panel configuration
        isFloatingPanel = true
        level = .floating
        becomesKeyOnlyIfNeeded = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false

        // Visual configuration
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        isMovableByWindowBackground = true
        backgroundColor = .windowBackgroundColor
        isOpaque = false
        hasShadow = true

        // Content view layer-backed for rounded corners and animations
        contentView?.wantsLayer = true
        contentView?.layer?.cornerRadius = 12
        contentView?.layer?.masksToBounds = true

        // Minimum size
        minSize = NSSize(width: 300, height: 200)
    }

    // MARK: - Animation

    /// Shows the popup with appear animation
    /// REQ-E-006: 150ms ease-out fade+scale appear
    func showWithAnimation() {
        orderFrontRegardless()
        guard let view = contentView else { return }
        animator.animateAppear(for: view)
    }

    /// Dismisses the popup with dismiss animation
    /// REQ-E-007: 100ms ease-in fade+scale dismiss
    func dismissWithAnimation(completion: @escaping () -> Void = {}) {
        guard let view = contentView else {
            orderOut(nil)
            completion()
            return
        }
        animator.animateDismiss(for: view) { [weak self] in
            self?.orderOut(nil)
            completion()
        }
    }

    // NSPanel requires this override to accept key events
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}
