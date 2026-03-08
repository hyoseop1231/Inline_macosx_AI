import Foundation
import XCTest
@testable import InlineAI

final class DocumentImportServiceTests: XCTestCase {
    private var tempDirectory: URL!

    override func setUp() async throws {
        try await super.setUp()
        tempDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: tempDirectory, withIntermediateDirectories: true)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: tempDirectory)
        tempDirectory = nil
        try await super.tearDown()
    }

    func testImportPlainTextFileExtractsContent() async throws {
        let fileURL = tempDirectory.appendingPathComponent("notes.txt")
        try "Alpha\nBeta\nGamma".write(to: fileURL, atomically: true, encoding: .utf8)

        let service = DocumentImportService()
        let imported = try await service.importDocument(at: fileURL)

        XCTAssertEqual(imported.format, .plainText)
        XCTAssertEqual(imported.title, "notes.txt")
        XCTAssertTrue(imported.extractedText.contains("Alpha"))
        XCTAssertTrue(imported.extractedText.contains("Gamma"))
        XCTAssertEqual(imported.chunks.count, 1)
        XCTAssertTrue(imported.chunks.first?.sectionPath.isEmpty == true)
    }

    func testImportMarkdownBuildsSectionAnchoredChunks() async throws {
        let fileURL = tempDirectory.appendingPathComponent("notes.md")
        let markdown = """
        # Overview
        Intro paragraph.

        ## Details
        First detail paragraph.

        Second detail paragraph.
        """
        try markdown.write(to: fileURL, atomically: true, encoding: .utf8)

        let service = DocumentImportService()
        let imported = try await service.importDocument(at: fileURL)

        XCTAssertEqual(imported.format, .plainText)
        XCTAssertEqual(imported.chunks.count, 2)
        XCTAssertEqual(imported.chunks[0].sectionPath, ["Overview"])
        XCTAssertEqual(imported.chunks[1].sectionPath, ["Overview", "Details"])
    }

    func testImportDocxExtractsVisibleText() async throws {
        let sourceURL = tempDirectory.appendingPathComponent("draft.txt")
        let docxURL = tempDirectory.appendingPathComponent("draft.docx")
        try "Docx paragraph one.\nDocx paragraph two.".write(to: sourceURL, atomically: true, encoding: .utf8)
        try runTool("/usr/bin/textutil", ["-convert", "docx", sourceURL.path, "-output", docxURL.path])

        let service = DocumentImportService()
        let imported = try await service.importDocument(at: docxURL)

        XCTAssertEqual(imported.format, .docx)
        XCTAssertTrue(imported.extractedText.contains("Docx paragraph one"))
        XCTAssertTrue(imported.extractedText.contains("Docx paragraph two"))
        XCTAssertFalse(imported.chunks.isEmpty)
    }

    func testImportHwpxExtractsSectionText() async throws {
        let contentsDirectory = tempDirectory.appendingPathComponent("Contents", isDirectory: true)
        try FileManager.default.createDirectory(at: contentsDirectory, withIntermediateDirectories: true)
        let sectionURL = contentsDirectory.appendingPathComponent("section0.xml")
        let xml = """
        <hp:section xmlns:hp=\"http://www.hancom.co.kr/hwpml/2011/paragraph\">
          <hp:p><hp:run><hp:t>First paragraph</hp:t></hp:run></hp:p>
          <hp:p><hp:run><hp:t>Second paragraph</hp:t></hp:run></hp:p>
        </hp:section>
        """
        try xml.write(to: sectionURL, atomically: true, encoding: .utf8)

        let hwpxURL = tempDirectory.appendingPathComponent("sample.hwpx")
        try runTool("/usr/bin/zip", ["-q", "-r", hwpxURL.path, "Contents"], workingDirectory: tempDirectory)

        let service = DocumentImportService()
        let imported = try await service.importDocument(at: hwpxURL)

        XCTAssertEqual(imported.format, .hwpx)
        XCTAssertTrue(imported.extractedText.contains("First paragraph"))
        XCTAssertTrue(imported.extractedText.contains("Second paragraph"))
        XCTAssertEqual(imported.chunks.first?.sectionPath, ["Section 1"])
    }

    func testImportUnsupportedFormatThrows() async throws {
        let fileURL = tempDirectory.appendingPathComponent("legacy.hwp")
        try Data([0x00, 0x01, 0x02]).write(to: fileURL)

        let service = DocumentImportService()

        do {
            _ = try await service.importDocument(at: fileURL)
            XCTFail("Expected unsupported format error")
        } catch let error as DocumentImportError {
            XCTAssertEqual(error, .unsupportedFormat("hwp"))
        }
    }

    private func runTool(
        _ executablePath: String,
        _ arguments: [String],
        workingDirectory: URL? = nil
    ) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executablePath)
        process.arguments = arguments
        process.currentDirectoryURL = workingDirectory
        try process.run()
        process.waitUntilExit()
        XCTAssertEqual(process.terminationStatus, 0)
    }
}
