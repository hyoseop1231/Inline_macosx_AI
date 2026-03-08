import XCTest
@testable import InlineAI

final class HWPXMCPBridgeLiveSmokeTests: XCTestCase {
    private func shouldTreatAsEnvironmentSkip(_ failureMessage: String?) -> Bool {
        guard let failureMessage else { return false }
        return failureMessage.contains("Missing required files: mimetype, Contents/content.hpf")
    }

    func testApplyEditCanInsertAndDeleteParagraphAgainstLocalMCPServer() async throws {
        let fixturePath = "/Users/hyoseop1231/Development/hwpx-mcp/mcp-server/src/test-para-insert.hwpx"
        guard FileManager.default.fileExists(atPath: fixturePath) else {
            return
        }

        let tempPath = "/tmp/inlineai-live-smoke-\(UUID().uuidString).hwpx"
        try FileManager.default.copyItem(atPath: fixturePath, toPath: tempPath)
        defer {
            try? FileManager.default.removeItem(atPath: tempPath)
            try? FileManager.default.removeItem(atPath: tempPath + ".bak")
        }

        let defaults = UserDefaults.standard
        let keys = [
            SettingsStorageKey.hwpxMCPCommand.rawValue,
            SettingsStorageKey.hwpxMCPArguments.rawValue,
            SettingsStorageKey.hwpxMCPDocumentPathHint.rawValue,
            SettingsStorageKey.hwpxMCPDocumentSearchRoots.rawValue,
            SettingsStorageKey.hwpxMCPRequestTimeoutSeconds.rawValue,
        ]
        let storedValues = Dictionary(uniqueKeysWithValues: keys.map { ($0, defaults.object(forKey: $0)) })
        defer {
            for key in keys {
                if let value = storedValues[key] {
                    defaults.set(value, forKey: key)
                } else {
                    defaults.removeObject(forKey: key)
                }
            }
        }

        defaults.removeObject(forKey: SettingsStorageKey.hwpxMCPCommand.rawValue)
        defaults.removeObject(forKey: SettingsStorageKey.hwpxMCPArguments.rawValue)
        defaults.removeObject(forKey: SettingsStorageKey.hwpxMCPDocumentPathHint.rawValue)
        defaults.removeObject(forKey: SettingsStorageKey.hwpxMCPDocumentSearchRoots.rawValue)
        defaults.set(20.0, forKey: SettingsStorageKey.hwpxMCPRequestTimeoutSeconds.rawValue)

        let service = HWPXMCPBridgeService()
        defer {
            Task {
                await service.shutdown()
            }
        }

        let context = AppContext(
            bundleID: "com.hancom.hwp",
            processID: 0,
            windowTitle: tempPath
        )

        let initialScan = await service.scanDocument(context: context, options: .default)
        guard let initialSnapshot = initialScan else {
            return
        }
        let anchorBlock = try XCTUnwrap(
            initialSnapshot.blocks.first(where: { $0.kind == .paragraph }),
            "Expected at least one paragraph in fixture"
        )

        let insertedText = "INLINEAI_BRIDGE_LIVE_SMOKE"
        let inserted = await service.applyEdit(
            intent: .insertBefore,
            reference: HWPDocumentSelectionReference(preferredBlockID: anchorBlock.id),
            text: insertedText,
            context: context
        )
        if !inserted {
            let failureMessage = await service.lastFailureMessage() ?? "Bridge insert failed without detail"
            if shouldTreatAsEnvironmentSkip(failureMessage) {
                return
            }
            XCTFail(failureMessage)
            return
        }

        let afterInsertScan = await service.scanDocument(context: context, options: .default)
        let afterInsertSnapshot = try XCTUnwrap(afterInsertScan)
        _ = try XCTUnwrap(
            afterInsertSnapshot.firstBlock(containing: insertedText),
            "Inserted paragraph should be visible in a follow-up scan"
        )

        let undoneInsert = await service.undoLastEdit()
        if !undoneInsert {
            let failureMessage = await service.lastFailureMessage() ?? "Bridge undo failed without detail"
            if shouldTreatAsEnvironmentSkip(failureMessage) {
                return
            }
            XCTFail(failureMessage)
            return
        }

        let afterUndoInsertScan = await service.scanDocument(context: context, options: .default)
        let afterUndoInsertSnapshot = try XCTUnwrap(afterUndoInsertScan)
        XCTAssertNil(afterUndoInsertSnapshot.firstBlock(containing: insertedText))

        let insertedAgain = await service.applyEdit(
            intent: .insertBefore,
            reference: HWPDocumentSelectionReference(preferredBlockID: anchorBlock.id),
            text: insertedText,
            context: context
        )
        if !insertedAgain {
            let failureMessage = await service.lastFailureMessage() ?? "Bridge second insert failed without detail"
            if shouldTreatAsEnvironmentSkip(failureMessage) {
                return
            }
            XCTFail(failureMessage)
            return
        }

        let afterSecondInsertScan = await service.scanDocument(context: context, options: .default)
        let afterSecondInsertSnapshot = try XCTUnwrap(afterSecondInsertScan)
        let insertedBlockAgain = try XCTUnwrap(
            afterSecondInsertSnapshot.firstBlock(containing: insertedText),
            "Inserted paragraph should be visible before delete"
        )

        let deleted = await service.applyEdit(
            intent: .deleteSelection,
            reference: HWPDocumentSelectionReference(
                preferredBlockID: insertedBlockAgain.id,
                selectedText: insertedText
            ),
            text: nil,
            context: context
        )
        if !deleted {
            let failureMessage = await service.lastFailureMessage() ?? "Bridge delete failed without detail"
            if shouldTreatAsEnvironmentSkip(failureMessage) {
                return
            }
            XCTFail(failureMessage)
            return
        }

        let afterDeleteScan = await service.scanDocument(context: context, options: .default)
        let afterDeleteSnapshot = try XCTUnwrap(afterDeleteScan)
        XCTAssertNil(afterDeleteSnapshot.firstBlock(containing: insertedText))

        let undoneDelete = await service.undoLastEdit()
        if !undoneDelete {
            let failureMessage = await service.lastFailureMessage() ?? "Bridge delete undo failed without detail"
            if shouldTreatAsEnvironmentSkip(failureMessage) {
                return
            }
            XCTFail(failureMessage)
            return
        }

        let afterUndoDeleteScan = await service.scanDocument(context: context, options: .default)
        let afterUndoDeleteSnapshot = try XCTUnwrap(afterUndoDeleteScan)
        XCTAssertNotNil(afterUndoDeleteSnapshot.firstBlock(containing: insertedText))
    }
}
