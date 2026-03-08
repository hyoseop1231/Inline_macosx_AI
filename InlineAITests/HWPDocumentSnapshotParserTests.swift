import XCTest
@testable import InlineAI

final class HWPDocumentSnapshotParserTests: XCTestCase {
    func testParseFlatBlocksCarriesHeadingPathAcrossSiblingParagraphs() throws {
        let payload: [String: Any] = [
            "blocks": [
                ["id": "heading-1", "type": "heading", "text": "Overview", "level": 1],
                ["id": "paragraph-1", "type": "paragraph", "text": "Opening paragraph."],
                ["id": "heading-2", "type": "heading", "text": "Results", "level": 1],
                ["id": "paragraph-2", "type": "paragraph", "text": "Results paragraph."],
                ["id": "heading-2-1", "type": "heading", "text": "Details", "level": 2],
                ["id": "paragraph-3", "type": "paragraph", "text": "Nested paragraph."],
            ],
        ]

        let snapshot = try XCTUnwrap(
            HWPDocumentSnapshotParser.parse(
                payload: payload,
                documentPath: "/tmp/report.hwpx",
                scannedAt: Date(timeIntervalSince1970: 1)
            )
        )

        XCTAssertEqual(snapshot.documentTitle, "report")
        XCTAssertEqual(snapshot.block(id: "paragraph-1")?.headingPath, ["Overview"])
        XCTAssertEqual(snapshot.block(id: "paragraph-2")?.headingPath, ["Results"])
        XCTAssertEqual(snapshot.block(id: "paragraph-3")?.headingPath, ["Results", "Details"])
    }

    func testParseNestedSectionsIncludesTableSummaryAndNestedHeadingPath() throws {
        let payload: [String: Any] = [
            "sections": [
                [
                    "id": "section-1",
                    "title": "Summary",
                    "blocks": [
                        ["id": "paragraph-1", "type": "paragraph", "text": "Intro paragraph."],
                    ],
                    "tables": [
                        [
                            "id": "table-1",
                            "type": "table",
                            "rows": [
                                [
                                    "type": "row",
                                    "cells": [
                                        ["text": "A1"],
                                        ["text": "B1"],
                                    ],
                                ],
                            ],
                        ],
                    ],
                    "sections": [
                        [
                            "id": "section-1-1",
                            "title": "Details",
                            "paragraphs": [
                                ["id": "paragraph-2", "type": "paragraph", "text": "Nested paragraph."],
                            ],
                        ],
                    ],
                ],
            ],
        ]

        let snapshot = try XCTUnwrap(
            HWPDocumentSnapshotParser.parse(
                payload: payload,
                documentPath: "/tmp/report.hwpx",
                scannedAt: Date(timeIntervalSince1970: 1)
            )
        )

        XCTAssertEqual(snapshot.block(id: "section-1")?.kind, .heading)
        XCTAssertEqual(snapshot.block(id: "paragraph-1")?.headingPath, ["Summary"])
        XCTAssertEqual(snapshot.block(id: "table-1")?.text, "A1 | B1")
        XCTAssertEqual(snapshot.block(id: "section-1-1")?.headingPath, ["Summary"])
        XCTAssertEqual(snapshot.block(id: "paragraph-2")?.headingPath, ["Summary", "Details"])
    }

    func testParsePlainTextFallbackRespectsMaxBlocks() throws {
        let payload: [String: Any] = [
            "text": "First paragraph.\n\nSecond paragraph.\n\nThird paragraph.",
        ]
        let options = HWPDocumentScanOptions(
            includeTables: true,
            includeCaptions: true,
            includeEmptyBlocks: false,
            maxBlocks: 2
        )

        let snapshot = try XCTUnwrap(
            HWPDocumentSnapshotParser.parse(
                payload: payload,
                documentPath: "/tmp/report.hwpx",
                scannedAt: Date(timeIntervalSince1970: 1),
                options: options
            )
        )

        XCTAssertEqual(snapshot.blocks.map(\.text), ["First paragraph.", "Second paragraph."])
    }

    func testParseCanExcludeTableBlocks() throws {
        let payload: [String: Any] = [
            "blocks": [
                [
                    "id": "table-1",
                    "type": "table",
                    "rows": [
                        [
                            "type": "row",
                            "cells": [
                                ["text": "A1"],
                                ["text": "B1"],
                            ],
                        ],
                    ],
                ],
                ["id": "paragraph-1", "type": "paragraph", "text": "Body paragraph."],
            ],
        ]
        let options = HWPDocumentScanOptions(
            includeTables: false,
            includeCaptions: true,
            includeEmptyBlocks: false,
            maxBlocks: nil
        )

        let snapshot = try XCTUnwrap(
            HWPDocumentSnapshotParser.parse(
                payload: payload,
                documentPath: "/tmp/report.hwpx",
                scannedAt: Date(timeIntervalSince1970: 1),
                options: options
            )
        )

        XCTAssertEqual(snapshot.blocks.map(\.id), ["paragraph-1"])
    }

    func testParseParagraphMetadataIncludesRunCount() throws {
        let payload: [String: Any] = [
            "blocks": [
                [
                    "id": "paragraph-1",
                    "type": "paragraph",
                    "text": "Styled paragraph.",
                    "runs": [
                        ["text": "Styled"],
                        ["text": " paragraph."],
                    ],
                ],
            ],
        ]

        let snapshot = try XCTUnwrap(
            HWPDocumentSnapshotParser.parse(
                payload: payload,
                documentPath: "/tmp/report.hwpx",
                scannedAt: Date(timeIntervalSince1970: 1)
            )
        )

        XCTAssertEqual(snapshot.block(id: "paragraph-1")?.metadata["run_count"], "2")
    }

    func testParseParagraphListPayloadMapsSectionAndIndexAnchors() throws {
        let payload: [String: Any] = [
            "paragraphs": [
                ["section": 0, "index": 0, "text": "First paragraph."],
                ["section": 0, "index": 2, "text": "Second paragraph."],
            ],
        ]

        let snapshot = try XCTUnwrap(
            HWPDocumentSnapshotParser.parse(
                payload: payload,
                documentPath: "/tmp/report.hwpx",
                scannedAt: Date(timeIntervalSince1970: 1)
            )
        )

        XCTAssertEqual(snapshot.blocks.map(\.kind), [.paragraph, .paragraph])
        XCTAssertEqual(snapshot.blocks.map(\.text), ["First paragraph.", "Second paragraph."])
        XCTAssertEqual(snapshot.blocks.map(\.anchor.sectionIndex), [0, 0])
        XCTAssertEqual(snapshot.blocks.map(\.anchor.paragraphIndex), [0, 2])
    }
}
