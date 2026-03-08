import XCTest
import Foundation
@testable import InlineAI

final class PopupPositionerTests: XCTestCase {

    func testPositionsBelowCursor() {
        let cursorLocation = CGPoint(x: 500, y: 500)
        let popupSize = CGSize(width: 400, height: 300)
        let screenFrame = CGRect(x: 0, y: 0, width: 1920, height: 1080)

        let origin = PopupPositioner.calculateOrigin(
            cursorLocation: cursorLocation,
            popupSize: popupSize,
            screenVisibleFrame: screenFrame
        )

        // Popup should be below cursor (y decreases in macOS coordinate system)
        XCTAssertLessThan(origin.y, cursorLocation.y)
        // Popup should be centered horizontally on cursor
        XCTAssertEqual(origin.x, cursorLocation.x - popupSize.width / 2, accuracy: 0.001)
    }

    func testFlipsAboveCursorWhenNearBottom() {
        let cursorLocation = CGPoint(x: 500, y: 100)
        let popupSize = CGSize(width: 400, height: 300)
        let screenFrame = CGRect(x: 0, y: 0, width: 1920, height: 1080)

        let origin = PopupPositioner.calculateOrigin(
            cursorLocation: cursorLocation,
            popupSize: popupSize,
            screenVisibleFrame: screenFrame
        )

        // Popup should be above cursor since there is no room below
        XCTAssertGreaterThan(origin.y, cursorLocation.y)
    }

    func testClampsToRightEdge() {
        let cursorLocation = CGPoint(x: 1800, y: 500)
        let popupSize = CGSize(width: 400, height: 300)
        let screenFrame = CGRect(x: 0, y: 0, width: 1920, height: 1080)

        let origin = PopupPositioner.calculateOrigin(
            cursorLocation: cursorLocation,
            popupSize: popupSize,
            screenVisibleFrame: screenFrame
        )

        // Right edge of popup should not exceed screen
        XCTAssertLessThanOrEqual(origin.x + popupSize.width, screenFrame.maxX)
    }

    func testClampsToLeftEdge() {
        let cursorLocation = CGPoint(x: 50, y: 500)
        let popupSize = CGSize(width: 400, height: 300)
        let screenFrame = CGRect(x: 0, y: 0, width: 1920, height: 1080)

        let origin = PopupPositioner.calculateOrigin(
            cursorLocation: cursorLocation,
            popupSize: popupSize,
            screenVisibleFrame: screenFrame
        )

        // Left edge of popup should not go below screen left
        XCTAssertGreaterThanOrEqual(origin.x, screenFrame.minX)
    }

    func testHandlesMultiMonitorOffset() {
        let cursorLocation = CGPoint(x: 2500, y: 500)
        let popupSize = CGSize(width: 400, height: 300)
        // Second monitor starts at x=1920
        let screenFrame = CGRect(x: 1920, y: 0, width: 1920, height: 1080)

        let origin = PopupPositioner.calculateOrigin(
            cursorLocation: cursorLocation,
            popupSize: popupSize,
            screenVisibleFrame: screenFrame
        )

        // Popup should be within the second monitor bounds
        XCTAssertGreaterThanOrEqual(origin.x, screenFrame.minX)
        XCTAssertLessThanOrEqual(origin.x + popupSize.width, screenFrame.maxX)
    }

    func testUses24ptOffset() {
        let cursorLocation = CGPoint(x: 960, y: 540)
        let popupSize = CGSize(width: 400, height: 300)
        let screenFrame = CGRect(x: 0, y: 0, width: 1920, height: 1080)

        let origin = PopupPositioner.calculateOrigin(
            cursorLocation: cursorLocation,
            popupSize: popupSize,
            screenVisibleFrame: screenFrame
        )

        // Bottom of popup should start 24pt below cursor
        let expectedY = cursorLocation.y - PopupPositioner.cursorOffset - popupSize.height
        XCTAssertEqual(origin.y, expectedY, accuracy: 0.001)
    }

    func testClampsToTopEdge() {
        let cursorLocation = CGPoint(x: 960, y: 1060)
        let popupSize = CGSize(width: 400, height: 300)
        let screenFrame = CGRect(x: 0, y: 0, width: 1920, height: 1080)

        let origin = PopupPositioner.calculateOrigin(
            cursorLocation: cursorLocation,
            popupSize: popupSize,
            screenVisibleFrame: screenFrame
        )

        XCTAssertLessThanOrEqual(origin.y + popupSize.height, screenFrame.maxY)
    }

    func testPositionsRelativeToAnchorRect() {
        let anchorRect = CGRect(x: 320, y: 700, width: 120, height: 20)
        let popupSize = CGSize(width: 400, height: 300)
        let screenFrame = CGRect(x: 0, y: 0, width: 1920, height: 1080)

        let origin = PopupPositioner.calculateOrigin(
            anchorRect: anchorRect,
            popupSize: popupSize,
            screenVisibleFrame: screenFrame
        )

        XCTAssertEqual(origin.x, anchorRect.maxX - PopupPositioner.anchorAttachmentInset, accuracy: 0.001)
        XCTAssertLessThan(origin.y, anchorRect.minY)
    }

    func testAnchorRectFlipsAboveWhenNearBottom() {
        let anchorRect = CGRect(x: 320, y: 10, width: 120, height: 20)
        let popupSize = CGSize(width: 400, height: 300)
        let screenFrame = CGRect(x: 0, y: 0, width: 1920, height: 1080)

        let origin = PopupPositioner.calculateOrigin(
            anchorRect: anchorRect,
            popupSize: popupSize,
            screenVisibleFrame: screenFrame
        )

        XCTAssertGreaterThan(origin.y, anchorRect.maxY)
    }

    func testAnchorRectClampsToLeftEdgeAfterCaretInset() {
        let anchorRect = CGRect(x: 20, y: 500, width: 8, height: 18)
        let popupSize = CGSize(width: 400, height: 300)
        let screenFrame = CGRect(x: 0, y: 0, width: 1920, height: 1080)

        let origin = PopupPositioner.calculateOrigin(
            anchorRect: anchorRect,
            popupSize: popupSize,
            screenVisibleFrame: screenFrame
        )

        XCTAssertGreaterThanOrEqual(origin.x, screenFrame.minX + PopupPositioner.edgePadding)
    }

    func testPreferredPopupSizeUsesContentFittingHeight() {
        let fittingSize = CGSize(width: 500, height: 348)
        let currentSize = CGSize(width: 500, height: 400)
        let screenFrame = CGRect(x: 0, y: 0, width: 1440, height: 900)

        let preferredSize = PopupPositioner.preferredPopupSize(
            contentFittingSize: fittingSize,
            currentSize: currentSize,
            screenVisibleFrame: screenFrame
        )

        XCTAssertEqual(preferredSize.width, 500, accuracy: 0.001)
        XCTAssertEqual(preferredSize.height, 348, accuracy: 0.001)
    }

    func testPreferredPopupSizeClampsToMinimumAndAvailableHeight() {
        let fittingSize = CGSize(width: 420, height: 1200)
        let currentSize = CGSize(width: 500, height: 400)
        let screenFrame = CGRect(x: 0, y: 0, width: 540, height: 420)

        let preferredSize = PopupPositioner.preferredPopupSize(
            contentFittingSize: fittingSize,
            currentSize: currentSize,
            screenVisibleFrame: screenFrame
        )

        XCTAssertEqual(preferredSize.width, PopupPositioner.minimumPopupSize.width, accuracy: 0.001)
        XCTAssertEqual(
            preferredSize.height,
            screenFrame.height - PopupPositioner.edgePadding * 2,
            accuracy: 0.001
        )
    }
}
