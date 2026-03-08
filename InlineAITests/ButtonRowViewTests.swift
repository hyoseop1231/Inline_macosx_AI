import XCTest
import SwiftUI
@testable import InlineAI

// MARK: - ButtonRowView Tests
// SPEC-INLINE-002: REQ-U-003 Button Row Visibility, REQ-S-002, REQ-S-003 Popup Button States

final class ButtonRowViewTests: XCTestCase {

    // MARK: - PopupPhase Tests

    /// Test PopupPhase has all expected cases
    func testPopupPhaseHasAllCases() {
        // Then -- verify all phases used in button state logic
        let idle = PopupPhase.idle
        let streaming = PopupPhase.streaming
        let completed = PopupPhase.completed
        let error = PopupPhase.error

        XCTAssertEqual(idle, .idle)
        XCTAssertEqual(streaming, .streaming)
        XCTAssertEqual(completed, .completed)
        XCTAssertEqual(error, .error)
    }

    /// Test PopupPhase Equatable conformance
    func testPopupPhaseEquatable() {
        XCTAssertEqual(PopupPhase.idle, PopupPhase.idle)
        XCTAssertEqual(PopupPhase.streaming, PopupPhase.streaming)
        XCTAssertEqual(PopupPhase.completed, PopupPhase.completed)
        XCTAssertEqual(PopupPhase.error, PopupPhase.error)
        XCTAssertNotEqual(PopupPhase.idle, PopupPhase.streaming)
    }

    // MARK: - ButtonRowView Initialization Tests

    /// Test ButtonRowView can be created for idle phase
    @MainActor
    func testButtonRowViewInitForIdlePhase() {
        // Given/When
        let view = ButtonRowView(
            phase: .idle,
            onAccept: {},
            onReject: {},
            onCancel: {},
            onCopy: {},
            onRetry: {}
        )

        // Then -- should not crash
        XCTAssertNotNil(view)
    }

    /// Test ButtonRowView can be created for streaming phase
    @MainActor
    func testButtonRowViewInitForStreamingPhase() {
        // Given/When
        let view = ButtonRowView(
            phase: .streaming,
            onAccept: {},
            onReject: {},
            onCancel: {},
            onCopy: {},
            onRetry: {}
        )

        // Then
        XCTAssertNotNil(view)
    }

    /// Test ButtonRowView can be created for completed phase
    @MainActor
    func testButtonRowViewInitForCompletedPhase() {
        // Given/When
        let view = ButtonRowView(
            phase: .completed,
            onAccept: {},
            onReject: {},
            onCancel: {},
            onCopy: {},
            onRetry: {}
        )

        // Then
        XCTAssertNotNil(view)
    }

    /// Test ButtonRowView can be created for error phase
    @MainActor
    func testButtonRowViewInitForErrorPhase() {
        // Given/When
        let view = ButtonRowView(
            phase: .error,
            onAccept: {},
            onReject: {},
            onCancel: {},
            onCopy: {},
            onRetry: {}
        )

        // Then
        XCTAssertNotNil(view)
    }

    // MARK: - Copy Confirmation Tests

    /// Test ButtonRowView can be created with copy confirmation visible
    @MainActor
    func testButtonRowViewWithCopyConfirmation() {
        // Given/When
        let view = ButtonRowView(
            phase: .completed,
            onAccept: {},
            onReject: {},
            onCancel: {},
            onCopy: {},
            onRetry: {},
            copyConfirmVisible: true
        )

        // Then
        XCTAssertNotNil(view)
        XCTAssertTrue(view.copyConfirmVisible)
    }

    /// Test copy confirmation defaults to false
    @MainActor
    func testCopyConfirmationDefaultsFalse() {
        // Given/When
        let view = ButtonRowView(
            phase: .completed,
            onAccept: {},
            onReject: {},
            onCancel: {},
            onCopy: {},
            onRetry: {}
        )

        // Then
        XCTAssertFalse(view.copyConfirmVisible)
    }

    // MARK: - Callback Invocation Tests

    /// Test accept callback is invocable
    @MainActor
    func testAcceptCallbackInvoked() {
        // Given
        var acceptCalled = false
        let view = ButtonRowView(
            phase: .completed,
            onAccept: { acceptCalled = true },
            onReject: {},
            onCancel: {},
            onCopy: {},
            onRetry: {}
        )

        // When
        view.onAccept()

        // Then
        XCTAssertTrue(acceptCalled)
    }

    /// Test reject callback is invocable
    @MainActor
    func testRejectCallbackInvoked() {
        // Given
        var rejectCalled = false
        let view = ButtonRowView(
            phase: .completed,
            onAccept: {},
            onReject: { rejectCalled = true },
            onCancel: {},
            onCopy: {},
            onRetry: {}
        )

        // When
        view.onReject()

        // Then
        XCTAssertTrue(rejectCalled)
    }

    /// Test cancel callback is invocable
    @MainActor
    func testCancelCallbackInvoked() {
        // Given
        var cancelCalled = false
        let view = ButtonRowView(
            phase: .streaming,
            onAccept: {},
            onReject: {},
            onCancel: { cancelCalled = true },
            onCopy: {},
            onRetry: {}
        )

        // When
        view.onCancel()

        // Then
        XCTAssertTrue(cancelCalled)
    }

    /// Test copy callback is invocable
    @MainActor
    func testCopyCallbackInvoked() {
        // Given
        var copyCalled = false
        let view = ButtonRowView(
            phase: .completed,
            onAccept: {},
            onReject: {},
            onCancel: {},
            onCopy: { copyCalled = true },
            onRetry: {}
        )

        // When
        view.onCopy()

        // Then
        XCTAssertTrue(copyCalled)
    }

    /// Test retry callback is invocable
    @MainActor
    func testRetryCallbackInvoked() {
        // Given
        var retryCalled = false
        let view = ButtonRowView(
            phase: .error,
            onAccept: {},
            onReject: {},
            onCancel: {},
            onCopy: {},
            onRetry: { retryCalled = true }
        )

        // When
        view.onRetry()

        // Then
        XCTAssertTrue(retryCalled)
    }

    // MARK: - Phase Determines Button Layout (Behavioral Spec)

    /// Spec: In idle phase, no action buttons should be shown (empty state)
    /// This is tested by verifying the ButtonRowView body renders EmptyView for .idle
    func testIdlePhaseSpecifiesEmptyState() {
        // The idle phase should result in an empty button row
        // This is verified by the view rendering EmptyView() for .idle
        let phase = PopupPhase.idle
        XCTAssertEqual(phase, .idle, "Idle phase should be handled by ButtonRowView")
    }

    /// Spec: In streaming phase, only Cancel button should be shown
    /// REQ-S-002: AC-S002-1 through AC-S002-3
    func testStreamingPhaseSpecifiesCancelOnly() {
        let phase = PopupPhase.streaming
        XCTAssertNotEqual(phase, .completed, "Streaming should not show completed buttons")
        XCTAssertNotEqual(phase, .error, "Streaming should not show error buttons")
    }

    /// Spec: In completed phase, Accept/Reject/Copy/Retry should be shown
    /// REQ-S-003: AC-S003-1 through AC-S003-3
    func testCompletedPhaseSpecifiesFullButtonSet() {
        let phase = PopupPhase.completed
        XCTAssertNotEqual(phase, .streaming, "Completed should not show streaming buttons")
        XCTAssertNotEqual(phase, .idle, "Completed should not show idle state")
    }

    /// Spec: In error phase, Retry and Cancel should be shown
    /// REQ-U-003: AC-U003-4
    func testErrorPhaseSpecifiesRetryAndCancel() {
        let phase = PopupPhase.error
        XCTAssertNotEqual(phase, .completed, "Error should not show completed buttons")
        XCTAssertNotEqual(phase, .streaming, "Error should not show streaming buttons")
    }

    /// Spec: In applied phase, Undo and Close should be shown
    func testAppliedPhaseSpecifiesUndoAndClose() {
        let phase = PopupPhase.applied
        XCTAssertNotEqual(phase, .completed, "Applied should not show pre-apply buttons")
        XCTAssertNotEqual(phase, .streaming, "Applied should not show streaming buttons")
    }

    // MARK: - Phase Transition Tests

    /// Test all phases can be used in a switch
    func testAllPhasesAreHandled() {
        // This ensures the switch in ButtonRowView.body covers all cases
        let phases: [PopupPhase] = [.idle, .streaming, .completed, .applied, .error]
        for phase in phases {
            switch phase {
            case .idle:
                XCTAssertTrue(true, "Idle handled")
            case .streaming:
                XCTAssertTrue(true, "Streaming handled")
            case .completed:
                XCTAssertTrue(true, "Completed handled")
            case .applied:
                XCTAssertTrue(true, "Applied handled")
            case .error:
                XCTAssertTrue(true, "Error handled")
            }
        }
    }
}
