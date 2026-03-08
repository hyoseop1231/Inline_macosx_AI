import Foundation

// @MX:NOTE: PopupPositioner calculates cursor-relative popup placement
// REQ-E-001: Popup appears near cursor position
// REQ-O-001: Multi-monitor support with screen boundary clamping

enum PopupPositioner {
    static let defaultPopupSize = CGSize(width: 500, height: 400)
    static let minimumPopupSize = CGSize(width: 500, height: 260)
    static let maximumPopupWidth: CGFloat = 620.0

    /// Vertical offset from cursor in points
    static let cursorOffset: CGFloat = 24.0

    /// Horizontal padding from screen edge
    static let edgePadding: CGFloat = 8.0

    /// Keeps the popup slightly left of the caret so it feels attached, not detached to the right.
    static let anchorAttachmentInset: CGFloat = 72.0

    /// Calculates the origin point for the popup window.
    ///
    /// Strategy (per SPEC Section 5.5):
    /// 1. Default: 24pt below cursor, centered horizontally
    /// 2. If overflows bottom: flip to 24pt above cursor
    /// 3. Clamp to screen visible frame boundaries
    ///
    /// - Parameters:
    ///   - cursorLocation: Current mouse position in screen coordinates
    ///   - popupSize: Width and height of the popup
    ///   - screenVisibleFrame: Visible area of the screen containing the cursor
    /// - Returns: Bottom-left origin point for the popup window
    static func calculateOrigin(
        cursorLocation: CGPoint,
        popupSize: CGSize,
        screenVisibleFrame: CGRect
    ) -> CGPoint {
        // Center horizontally on cursor
        var x = cursorLocation.x - popupSize.width / 2
        // Position below cursor (macOS coordinate: y increases upward)
        var y = cursorLocation.y - cursorOffset - popupSize.height

        // Flip above cursor if popup would overflow below screen
        if y < screenVisibleFrame.minY {
            y = cursorLocation.y + cursorOffset
        }

        // Clamp horizontal position to screen bounds
        if x + popupSize.width > screenVisibleFrame.maxX {
            x = screenVisibleFrame.maxX - popupSize.width - edgePadding
        }
        if x < screenVisibleFrame.minX {
            x = screenVisibleFrame.minX + edgePadding
        }

        // Clamp vertical position after potential flip.
        if y + popupSize.height > screenVisibleFrame.maxY {
            y = screenVisibleFrame.maxY - popupSize.height - edgePadding
        }
        if y < screenVisibleFrame.minY {
            y = screenVisibleFrame.minY + edgePadding
        }

        return CGPoint(x: x, y: y)
    }

    static func calculateOrigin(
        anchorRect: CGRect,
        popupSize: CGSize,
        screenVisibleFrame: CGRect
    ) -> CGPoint {
        var x = anchorRect.maxX - anchorAttachmentInset
        var y = anchorRect.minY - cursorOffset - popupSize.height

        if y < screenVisibleFrame.minY {
            y = anchorRect.maxY + cursorOffset
        }

        if x + popupSize.width > screenVisibleFrame.maxX {
            x = screenVisibleFrame.maxX - popupSize.width - edgePadding
        }
        if x < screenVisibleFrame.minX {
            x = screenVisibleFrame.minX + edgePadding
        }

        if y + popupSize.height > screenVisibleFrame.maxY {
            y = screenVisibleFrame.maxY - popupSize.height - edgePadding
        }
        if y < screenVisibleFrame.minY {
            y = screenVisibleFrame.minY + edgePadding
        }

        return CGPoint(x: x, y: y)
    }

    static func preferredPopupSize(
        contentFittingSize: CGSize,
        currentSize: CGSize,
        screenVisibleFrame: CGRect
    ) -> CGSize {
        let fallbackSize = currentSize == .zero ? defaultPopupSize : currentSize
        guard contentFittingSize.width > 0, contentFittingSize.height > 0 else {
            return fallbackSize
        }

        let availableWidth = max(
            minimumPopupSize.width,
            screenVisibleFrame.width - edgePadding * 2
        )
        let availableHeight = max(
            minimumPopupSize.height,
            screenVisibleFrame.height - edgePadding * 2
        )

        let width = min(
            max(contentFittingSize.width.rounded(.up), minimumPopupSize.width),
            min(availableWidth, maximumPopupWidth)
        )
        let height = min(
            max(contentFittingSize.height.rounded(.up), minimumPopupSize.height),
            availableHeight
        )

        return CGSize(width: width, height: height)
    }
}
