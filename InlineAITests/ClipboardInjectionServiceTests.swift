import XCTest
import AppKit
@testable import InlineAI

@MainActor
final class ClipboardInjectionServiceTests: XCTestCase {
    func testInjectReturnsFalseWhenTargetApplicationCannotBeActivated() async throws {
        let pasteboard = NSPasteboard(name: NSPasteboard.Name("InlineAITests-\(UUID().uuidString)"))
        pasteboard.clearContents()
        var pasteInvoked = false
        let service = ClipboardInjectionService(
            pasteboard: pasteboard,
            appActivator: { _ in false },
            pasteAction: { pasteInvoked = true },
            prePasteDelay: .zero,
            postPasteDelay: .zero
        )

        let result = try await service.inject(
            text: "Injected",
            into: AppContext(bundleID: "com.apple.TextEdit", processID: 44, windowTitle: nil)
        )

        XCTAssertFalse(result)
        XCTAssertFalse(pasteInvoked)
        XCTAssertNil(pasteboard.string(forType: .string))
    }

    func testInjectActivatesCapturedContextBeforePasteAndRestoresPasteboard() async throws {
        let pasteboard = NSPasteboard(name: NSPasteboard.Name("InlineAITests-\(UUID().uuidString)"))
        pasteboard.clearContents()
        pasteboard.setString("Original", forType: .string)

        var activatedContext: AppContext?
        var pasteCount = 0
        let service = ClipboardInjectionService(
            pasteboard: pasteboard,
            appActivator: { context in
                activatedContext = context
                return true
            },
            pasteAction: { pasteCount += 1 },
            prePasteDelay: .zero,
            postPasteDelay: .zero
        )
        let context = AppContext(bundleID: "com.apple.TextEdit", processID: 55, windowTitle: "draft.txt")

        let result = try await service.inject(text: "Injected", into: context)

        XCTAssertTrue(result)
        XCTAssertEqual(activatedContext?.processID, context.processID)
        XCTAssertEqual(activatedContext?.bundleID, context.bundleID)
        XCTAssertEqual(pasteCount, 1)
        XCTAssertEqual(pasteboard.string(forType: .string), "Original")
    }
}
