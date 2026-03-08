import XCTest
@testable import InlineAI

final class StructuredEditAuditServiceTests: XCTestCase {
    func testGetRecentReturnsNewestFirst() async {
        let service = StructuredEditAuditService(persistenceEnabled: false)

        await service.add(
            StructuredEditAuditRecord(
                timestamp: Date(timeIntervalSince1970: 100),
                outcome: .applied,
                intent: .replaceSelection,
                documentTitle: "proposal.hwpx",
                sectionPath: ["Intro"],
                anchorText: "First paragraph",
                detailMessage: "Applied content"
            )
        )
        await service.add(
            StructuredEditAuditRecord(
                timestamp: Date(timeIntervalSince1970: 200),
                outcome: .failed,
                intent: .deleteSelection,
                documentTitle: "proposal.hwpx",
                sectionPath: ["Body"],
                anchorText: "Second paragraph",
                detailMessage: "Delete failed"
            )
        )

        let recent = await service.getRecent(limit: 2)

        XCTAssertEqual(recent.map(\.outcome), [.failed, .applied])
        XCTAssertEqual(recent.first?.detailMessage, "Delete failed")
    }

    func testClearRemovesStoredRecords() async {
        let service = StructuredEditAuditService(persistenceEnabled: false)
        await service.add(
            StructuredEditAuditRecord(
                outcome: .applied,
                intent: .insertAfter,
                documentTitle: "report.hwpx",
                sectionPath: [],
                anchorText: "Anchor",
                detailMessage: nil
            )
        )

        await service.clear()

        let recent = await service.getRecent(limit: 5)
        XCTAssertTrue(recent.isEmpty)
    }

    func testRecordPreservesReplayContextMetadata() async {
        let service = StructuredEditAuditService(persistenceEnabled: false)
        let reference = ReferenceDocument(
            id: UUID(uuidString: "11111111-1111-1111-1111-111111111111") ?? UUID(),
            title: "Strategy Notes",
            sourceAppBundleID: "local.import",
            kind: .importedFile,
            filePathHint: "/tmp/strategy.md"
        )
        let record = StructuredEditAuditRecord(
            outcome: .applied,
            intent: .insertAfter,
            taskMode: .referenceAwareRewrite,
            templateID: PromptTemplate.rewrite.id,
            documentTitle: "proposal.hwpx",
            sectionPath: ["Body"],
            anchorText: "Anchor",
            referenceFocusQuery: "@strategy-notes 핵심만",
            referenceFocusPresetName: "Strategy",
            referenceBindings: [
                ReferenceFocusPreset.ReferenceBinding(reference: reference, handle: "strategy-notes")
            ],
            previewText: "전략 메모를 반영한 새 문단",
            detailMessage: "Applied content"
        )
        await service.add(record)

        let recent = await service.getRecent(limit: 1)

        XCTAssertEqual(recent.first?.taskMode, .referenceAwareRewrite)
        XCTAssertEqual(recent.first?.templateID, PromptTemplate.rewrite.id)
        XCTAssertEqual(recent.first?.referenceFocusQuery, "@strategy-notes 핵심만")
        XCTAssertEqual(recent.first?.referenceFocusPresetName, "Strategy")
        XCTAssertEqual(recent.first?.referenceBindings.first?.handle, "strategy-notes")
        XCTAssertEqual(recent.first?.previewText, "전략 메모를 반영한 새 문단")
    }
}
