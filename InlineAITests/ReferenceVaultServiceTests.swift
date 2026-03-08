import XCTest
@testable import InlineAI

final class ReferenceVaultServiceTests: XCTestCase {
    private var storageURL: URL!

    override func setUp() async throws {
        try await super.setUp()
        storageURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: false)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: storageURL)
        storageURL = nil
        try await super.tearDown()
    }

    func testUpsertInferredDocumentReturnsRecentDocument() async {
        let service = ReferenceVaultService(storageURL: storageURL)
        let context = AppContext(bundleID: "com.hancom.hwp", processID: 10, windowTitle: "proposal.hwpx")

        _ = await service.upsertInferredDocument(
            title: "proposal.hwpx",
            sourceApp: context,
            sectionPath: ["Intro"],
            filePathHint: "/tmp/proposal.hwpx"
        )

        let recent = await service.getRecentDocuments(limit: 5)

        XCTAssertEqual(recent.count, 1)
        XCTAssertEqual(recent.first?.displayTitle, "proposal.hwpx")
        XCTAssertEqual(recent.first?.sectionPath, ["Intro"])
    }

    func testUpsertMergesExistingDocumentByTitleAndBundleID() async {
        let service = ReferenceVaultService(storageURL: storageURL)
        let context = AppContext(bundleID: "com.apple.TextEdit", processID: 11, windowTitle: "draft.txt")

        let first = await service.upsertInferredDocument(
            title: "draft.txt",
            sourceApp: context,
            sectionPath: [],
            filePathHint: nil
        )
        let second = await service.upsertInferredDocument(
            title: "draft.txt",
            sourceApp: context,
            sectionPath: ["Summary"],
            filePathHint: nil
        )
        let recent = await service.getRecentDocuments(limit: 5)

        XCTAssertEqual(first.id, second.id)
        XCTAssertEqual(recent.count, 1)
        XCTAssertEqual(recent.first?.sectionPath, ["Summary"])
    }

    func testPinnedDocumentsPersistAcrossReinitialization() async {
        let service = ReferenceVaultService(storageURL: storageURL)
        let context = AppContext(bundleID: "com.hancom.hwp", processID: 12, windowTitle: "report.hwpx")

        let document = await service.upsertInferredDocument(
            title: "report.hwpx",
            sourceApp: context,
            sectionPath: ["Results"],
            filePathHint: "/tmp/report.hwpx"
        )
        await service.setPinned(true, for: document.id)

        let reloaded = ReferenceVaultService(storageURL: storageURL)
        let pinned = await reloaded.getPinnedDocuments()

        XCTAssertEqual(pinned.count, 1)
        XCTAssertEqual(pinned.first?.displayTitle, "report.hwpx")
        XCTAssertTrue(pinned.first?.isPinned == true)
    }

    func testUpsertImportedDocumentIndexesChunks() async {
        let service = ReferenceVaultService(storageURL: storageURL)
        let fileURL = URL(fileURLWithPath: "/tmp/reference.txt")
        let document = await service.upsertImportedDocument(
            title: "reference.txt",
            fileURL: fileURL,
            excerpt: "First paragraph.\n\nSecond paragraph with more detail.",
            chunks: []
        )

        XCTAssertEqual(document.sourceFileExtension, "txt")
        XCTAssertFalse(document.chunks.isEmpty)
        XCTAssertEqual(document.chunks.first?.order, 0)
    }

    func testUpsertImportedDocumentPreservesProvidedChunkAnchors() async {
        let service = ReferenceVaultService(storageURL: storageURL)
        let fileURL = URL(fileURLWithPath: "/tmp/reference.md")
        let chunks = [
            ReferenceChunk(
                title: "reference.md",
                text: "Overview paragraph",
                sectionPath: ["Overview"],
                order: 0
            ),
            ReferenceChunk(
                title: "reference.md",
                text: "Details paragraph",
                sectionPath: ["Overview", "Details"],
                order: 1
            )
        ]

        let document = await service.upsertImportedDocument(
            title: "reference.md",
            fileURL: fileURL,
            excerpt: "Overview paragraph\n\nDetails paragraph",
            chunks: chunks
        )

        XCTAssertEqual(document.chunks.map(\.sectionPath), [["Overview"], ["Overview", "Details"]])
    }

    func testResolveDocumentsMatchesPresetBindingsInOrder() async {
        let service = ReferenceVaultService(storageURL: storageURL)
        let context = AppContext(bundleID: "com.apple.TextEdit", processID: 13, windowTitle: "draft.txt")
        let inferred = await service.upsertInferredDocument(
            title: "draft.txt",
            sourceApp: context,
            sectionPath: ["Summary"],
            filePathHint: nil
        )
        let imported = await service.upsertImportedDocument(
            title: "reference.md",
            fileURL: URL(fileURLWithPath: "/tmp/reference.md"),
            excerpt: "Overview paragraph",
            chunks: [
                ReferenceChunk(
                    title: "reference.md",
                    text: "Overview paragraph",
                    sectionPath: ["Overview"],
                    order: 0
                )
            ]
        )

        let bindings = [
            ReferenceFocusPreset.ReferenceBinding(reference: imported, handle: "reference"),
            ReferenceFocusPreset.ReferenceBinding(reference: inferred, handle: "draft")
        ]
        let resolved = await service.resolveDocuments(matching: bindings, limit: 3)

        XCTAssertEqual(resolved.map(\.id), [imported.id, inferred.id])
    }
}
