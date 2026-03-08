import XCTest
import SwiftUI
@testable import InlineAI

@MainActor
final class UISmokeTests: XCTestCase {
    func testInlinePopupViewCanBeHosted() {
        let viewModel = InlinePopupViewModel(environment: AppEnvironment())
        let view = InlinePopupView(viewModel: viewModel)
        let host = NSHostingView(rootView: view)

        XCTAssertNotNil(host)
        host.layoutSubtreeIfNeeded()
    }

    func testSettingsViewCanBeHosted() {
        let viewModel = SettingsViewModel(
            keychainService: MockKeychainServicing(),
            connectionTester: { _ in .success }
        )
        let view = SettingsView(viewModel: viewModel)
        let host = NSHostingView(rootView: view)

        XCTAssertNotNil(host)
        host.layoutSubtreeIfNeeded()
    }

    func testReferenceLibraryViewCanBeHosted() {
        let viewModel = ReferenceLibraryViewModel(
            referenceVaultService: ReferenceVaultService(persistenceEnabled: false)
        )
        let view = ReferenceLibraryView(viewModel: viewModel)
        let host = NSHostingView(rootView: view)

        XCTAssertNotNil(host)
        host.layoutSubtreeIfNeeded()
    }

    func testInlinePopupWindowShowAndDismissSmoke() {
        let animator = MockPopupAnimator()
        let window = InlinePopupWindow(
            contentRect: NSRect(x: 0, y: 0, width: 420, height: 400),
            animator: animator
        )
        window.contentView = NSHostingView(rootView: Text("Smoke"))

        window.showWithAnimation()
        XCTAssertTrue(animator.appearCalled)

        let exp = expectation(description: "dismiss completion")
        window.dismissWithAnimation {
            exp.fulfill()
        }
        wait(for: [exp], timeout: 1.0)
        XCTAssertTrue(animator.dismissCalled)
    }

    func testAppDelegateRepositionsPopupWhenWindowResizes() throws {
        let appDelegate = AppDelegate()
        let anchorRect = CGRect(x: 480, y: 620, width: 16, height: 22)
        let selection = TextSelection(
            rawText: "선택 문장",
            sourceApp: AppContext(bundleID: "com.hancom.hwp", processID: 201, windowTitle: "sample.hwpx"),
            runtimeContext: TextSelectionRuntimeContext(
                utf16Range: TextSelectionRuntimeRange(location: 3, length: 5),
                leadingContext: "앞 문장",
                trailingContext: "뒤 문장",
                containerUTF16Length: 50,
                boundsInScreen: CGRect(x: 420, y: 620, width: 76, height: 22),
                popupAnchorRectInScreen: anchorRect
            )
        )

        appDelegate.viewModel.state = .ready(selection)
        appDelegate.viewModel.prepareCapturedSelection(selection)
        appDelegate.showPopup()

        guard let popupWindow = appDelegate.popupWindow else {
            XCTFail("Popup window should exist after showPopup")
            return
        }

        let resizedFrame = CGRect(origin: popupWindow.frame.origin, size: CGSize(width: 540, height: 320))
        popupWindow.setFrame(resizedFrame, display: false)
        appDelegate.windowDidResize(Notification(name: NSWindow.didResizeNotification, object: popupWindow))

        let anchorPoint = CGPoint(x: anchorRect.midX, y: anchorRect.midY)
        let screen = NSScreen.screens.first { $0.frame.contains(anchorPoint) } ?? NSScreen.main
        let visibleFrame = try XCTUnwrap(screen?.visibleFrame)
        let expectedOrigin = PopupPositioner.calculateOrigin(
            anchorRect: anchorRect,
            popupSize: resizedFrame.size,
            screenVisibleFrame: visibleFrame
        )

        XCTAssertEqual(popupWindow.frame.origin.x, expectedOrigin.x, accuracy: 0.001)
        XCTAssertEqual(popupWindow.frame.origin.y, expectedOrigin.y, accuracy: 0.001)

        popupWindow.orderOut(nil)
    }
}
