import AppKit
import Foundation
import PDFKit
import UniformTypeIdentifiers

enum ImportedReferenceFormat: String, Sendable, Equatable {
    case plainText
    case pdf
    case docx
    case hwpx
}

struct ImportedReferenceDocument: Sendable, Equatable {
    let title: String
    let fileURL: URL
    let format: ImportedReferenceFormat
    let extractedText: String
    let chunks: [ReferenceChunk]

    init(
        title: String,
        fileURL: URL,
        format: ImportedReferenceFormat,
        extractedText: String,
        chunks: [ReferenceChunk] = []
    ) {
        self.title = title
        self.fileURL = fileURL
        self.format = format
        self.extractedText = extractedText
        self.chunks = chunks
    }
}

enum DocumentImportError: LocalizedError, Equatable {
    case unsupportedFormat(String)
    case couldNotReadFile
    case extractionFailed(String)

    var errorDescription: String? {
        switch self {
        case .unsupportedFormat(let ext):
            return "Unsupported reference format: \(ext)"
        case .couldNotReadFile:
            return "The selected file could not be read."
        case .extractionFailed(let message):
            return message
        }
    }
}

protocol ReferenceDocumentImporting: Sendable {
    @MainActor
    func pickDocumentURL() -> URL?

    func importDocument(at fileURL: URL) async throws -> ImportedReferenceDocument
}

struct DocumentImportService: ReferenceDocumentImporting {
    private struct ImportedReferenceSection {
        let title: String
        let sectionPath: [String]
        let text: String
    }

    private let chunkingService: any ReferenceChunking

    init(chunkingService: any ReferenceChunking = ReferenceChunkingService()) {
        self.chunkingService = chunkingService
    }

    @MainActor
    func pickDocumentURL() -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [
            .plainText,
            UTType(filenameExtension: "md") ?? .plainText,
            .pdf,
            UTType(filenameExtension: "docx") ?? .data,
            UTType(filenameExtension: "hwpx") ?? .data,
        ]
        panel.prompt = "Attach"
        return panel.runModal() == .OK ? panel.url : nil
    }

    func importDocument(at fileURL: URL) async throws -> ImportedReferenceDocument {
        let ext = fileURL.pathExtension.lowercased()
        let format = try resolveFormat(for: ext)
        let title = fileURL.lastPathComponent
        let sections: [ImportedReferenceSection]

        switch format {
        case .plainText:
            sections = try extractPlainTextSections(from: fileURL, title: title, fileExtension: ext)
        case .pdf:
            sections = try extractPDFSections(from: fileURL, title: title)
        case .docx:
            sections = try extractDOCXSections(from: fileURL, title: title)
        case .hwpx:
            sections = try extractHWPXSections(from: fileURL, title: title)
        }

        let normalized = normalizeExtractedText(
            sections
                .map(\.text)
                .joined(separator: "\n\n")
        )
        guard !normalized.isEmpty else {
            throw DocumentImportError.extractionFailed("The selected document did not contain extractable text.")
        }

        return ImportedReferenceDocument(
            title: title,
            fileURL: fileURL,
            format: format,
            extractedText: normalized,
            chunks: makeReferenceChunks(from: sections, title: title)
        )
    }

    private func resolveFormat(for ext: String) throws -> ImportedReferenceFormat {
        switch ext {
        case "txt", "md":
            return .plainText
        case "pdf":
            return .pdf
        case "docx":
            return .docx
        case "hwpx":
            return .hwpx
        default:
            throw DocumentImportError.unsupportedFormat(ext.isEmpty ? "unknown" : ext)
        }
    }

    private func extractPlainText(from fileURL: URL) throws -> String {
        let data = try Data(contentsOf: fileURL)
        if let text = String(data: data, encoding: .utf8) {
            return text
        }
        if let text = String(data: data, encoding: .unicode) {
            return text
        }
        throw DocumentImportError.couldNotReadFile
    }

    private func extractPlainTextSections(
        from fileURL: URL,
        title: String,
        fileExtension: String
    ) throws -> [ImportedReferenceSection] {
        let text = try extractPlainText(from: fileURL)
        if fileExtension == "md" {
            let markdownSections = markdownSections(from: text, title: title)
            if !markdownSections.isEmpty {
                return markdownSections
            }
        }
        return fallbackSections(from: text, title: title)
    }

    private func extractPDFSections(from fileURL: URL, title: String) throws -> [ImportedReferenceSection] {
        guard let document = PDFDocument(url: fileURL) else {
            throw DocumentImportError.couldNotReadFile
        }

        var sections: [ImportedReferenceSection] = []
        for index in 0..<document.pageCount {
            if let pageText = document.page(at: index)?.string,
               !normalizeExtractedText(pageText).isEmpty {
                sections.append(
                    ImportedReferenceSection(
                        title: title,
                        sectionPath: ["Page \(index + 1)"],
                        text: pageText
                    )
                )
            }
        }

        return sections
    }

    private func extractDOCXText(from fileURL: URL) throws -> String {
        let output = try runTool(
            executablePath: "/usr/bin/textutil",
            arguments: ["-convert", "txt", "-stdout", fileURL.path]
        )
        guard !output.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw DocumentImportError.extractionFailed("The DOCX file could not be converted to text.")
        }
        return output
    }

    private func extractDOCXSections(from fileURL: URL, title: String) throws -> [ImportedReferenceSection] {
        let htmlOutput = try? runTool(
            executablePath: "/usr/bin/textutil",
            arguments: ["-convert", "html", "-stdout", fileURL.path]
        )
        if let htmlOutput {
            let sections = sectionsFromHTML(htmlOutput, title: title)
            if !sections.isEmpty {
                return sections
            }
        }
        return fallbackSections(from: try extractDOCXText(from: fileURL), title: title)
    }

    private func extractHWPXSections(from fileURL: URL, title: String) throws -> [ImportedReferenceSection] {
        let entriesOutput = try runTool(
            executablePath: "/usr/bin/unzip",
            arguments: ["-Z1", fileURL.path]
        )
        let entries = entriesOutput
            .split(separator: "\n")
            .map(String.init)
            .filter { $0.hasPrefix("Contents/section") && $0.hasSuffix(".xml") }
            .sorted()

        guard !entries.isEmpty else {
            throw DocumentImportError.extractionFailed("The HWPX archive did not contain section XML.")
        }

        return try entries.enumerated().compactMap { index, entry in
            let xml = try runTool(
                executablePath: "/usr/bin/unzip",
                arguments: ["-p", fileURL.path, entry]
            )
            let text = textFromXML(xml)
            guard !text.isEmpty else { return nil }
            return ImportedReferenceSection(
                title: title,
                sectionPath: ["Section \(index + 1)"],
                text: text
            )
        }
    }

    private func textFromXML(_ xml: String) -> String {
        var text = xml
        let newlinePatterns = [
            #"<w:p[^>]*>"#,
            #"</w:p>"#,
            #"<w:br[^>]*/?>"#,
            #"<w:tab[^>]*/?>"#,
            #"<hp:p[^>]*>"#,
            #"</hp:p>"#,
            #"<hp:lineBreak[^>]*/?>"#
        ]
        newlinePatterns.forEach { pattern in
            text = text.replacingOccurrences(
                of: pattern,
                with: "\n",
                options: .regularExpression
            )
        }

        text = text.replacingOccurrences(
            of: #"<[^>]+>"#,
            with: " ",
            options: .regularExpression
        )
        text = text
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&apos;", with: "'")
        return normalizeExtractedText(text)
    }

    private func normalizeExtractedText(_ text: String) -> String {
        let lines = text
            .components(separatedBy: .newlines)
            .map {
                $0.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
            }

        var normalizedLines: [String] = []
        var previousWasEmpty = false
        for line in lines {
            if line.isEmpty {
                if !previousWasEmpty {
                    normalizedLines.append("")
                }
                previousWasEmpty = true
            } else {
                normalizedLines.append(line)
                previousWasEmpty = false
            }
        }

        return normalizedLines
            .joined(separator: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func fallbackSections(from text: String, title: String) -> [ImportedReferenceSection] {
        let normalized = normalizeExtractedText(text)
        guard !normalized.isEmpty else { return [] }
        return [
            ImportedReferenceSection(
                title: title,
                sectionPath: [],
                text: normalized
            )
        ]
    }

    private func markdownSections(from text: String, title: String) -> [ImportedReferenceSection] {
        let lines = text.components(separatedBy: .newlines)
        var sections: [ImportedReferenceSection] = []
        var headingStack: [String] = []
        var currentLines: [String] = []

        func flushCurrentLines() {
            let body = normalizeExtractedText(currentLines.joined(separator: "\n"))
            guard !body.isEmpty else {
                currentLines.removeAll(keepingCapacity: true)
                return
            }
            sections.append(
                ImportedReferenceSection(
                    title: title,
                    sectionPath: headingStack,
                    text: body
                )
            )
            currentLines.removeAll(keepingCapacity: true)
        }

        for rawLine in lines {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard let heading = markdownHeading(from: line) else {
                currentLines.append(rawLine)
                continue
            }

            flushCurrentLines()
            let level = heading.level
            while headingStack.count >= level {
                headingStack.removeLast()
            }
            headingStack.append(heading.title)
        }

        flushCurrentLines()
        return sections
    }

    private func sectionsFromHTML(_ html: String, title: String) -> [ImportedReferenceSection] {
        let pattern = #"<h([1-6])[^>]*>(.*?)</h\1>|<p[^>]*>(.*?)</p>"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive, .dotMatchesLineSeparators]) else {
            return []
        }

        let htmlRange = NSRange(html.startIndex..<html.endIndex, in: html)
        let matches = regex.matches(in: html, options: [], range: htmlRange)
        guard !matches.isEmpty else { return [] }

        var sections: [ImportedReferenceSection] = []
        var headingStack: [String] = []
        var paragraphBuffer: [String] = []

        func flushParagraphBuffer() {
            let body = normalizeExtractedText(paragraphBuffer.joined(separator: "\n\n"))
            guard !body.isEmpty else {
                paragraphBuffer.removeAll(keepingCapacity: true)
                return
            }
            sections.append(
                ImportedReferenceSection(
                    title: title,
                    sectionPath: headingStack,
                    text: body
                )
            )
            paragraphBuffer.removeAll(keepingCapacity: true)
        }

        for match in matches {
            let headingLevelRange = Range(match.range(at: 1), in: html)
            let headingTextRange = Range(match.range(at: 2), in: html)
            let paragraphRange = Range(match.range(at: 3), in: html)

            if let headingLevelRange, let headingTextRange {
                let level = Int(html[headingLevelRange]) ?? 1
                let headingText = htmlToText(String(html[headingTextRange]))
                guard !headingText.isEmpty else { continue }
                flushParagraphBuffer()
                while headingStack.count >= level {
                    headingStack.removeLast()
                }
                headingStack.append(headingText)
            } else if let paragraphRange {
                let paragraphText = htmlToText(String(html[paragraphRange]))
                if !paragraphText.isEmpty {
                    paragraphBuffer.append(paragraphText)
                }
            }
        }

        flushParagraphBuffer()
        return sections
    }

    private func makeReferenceChunks(from sections: [ImportedReferenceSection], title: String) -> [ReferenceChunk] {
        var chunks: [ReferenceChunk] = []
        for section in sections {
            let sectionText = normalizeExtractedText(section.text)
            guard !sectionText.isEmpty else { continue }
            let sectionChunks = chunkingService.makeChunks(
                from: sectionText,
                title: section.title,
                preferredSectionPath: section.sectionPath,
                maxChunkLength: 420
            )
            for chunk in sectionChunks {
                chunks.append(
                    ReferenceChunk(
                        title: chunk.title.isEmpty ? title : chunk.title,
                        text: chunk.text,
                        sectionPath: chunk.sectionPath,
                        order: chunks.count
                    )
                )
            }
        }
        return chunks
    }

    private func markdownHeading(from line: String) -> (level: Int, title: String)? {
        let scalars = Array(line)
        var level = 0
        while level < scalars.count, scalars[level] == "#" {
            level += 1
        }
        guard level > 0, level < scalars.count, scalars[level] == " " else { return nil }
        let title = String(scalars[(level + 1)...]).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return nil }
        return (level, title)
    }

    private func htmlToText(_ html: String) -> String {
        var text = html
        let replacements = [
            (#"<br\s*/?>"#, "\n"),
            (#"</p>"#, "\n"),
            (#"</div>"#, "\n"),
            (#"<[^>]+>"#, " ")
        ]
        for (pattern, replacement) in replacements {
            text = text.replacingOccurrences(
                of: pattern,
                with: replacement,
                options: [.regularExpression, .caseInsensitive]
            )
        }

        return normalizeExtractedText(
            text
                .replacingOccurrences(of: "&nbsp;", with: " ")
                .replacingOccurrences(of: "&lt;", with: "<")
                .replacingOccurrences(of: "&gt;", with: ">")
                .replacingOccurrences(of: "&amp;", with: "&")
                .replacingOccurrences(of: "&quot;", with: "\"")
                .replacingOccurrences(of: "&apos;", with: "'")
        )
    }

    private func runTool(executablePath: String, arguments: [String]) throws -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executablePath)
        process.arguments = arguments

        let stdout = Pipe()
        let stderr = Pipe()
        process.standardOutput = stdout
        process.standardError = stderr

        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            throw DocumentImportError.extractionFailed(error.localizedDescription)
        }

        let outputData = stdout.fileHandleForReading.readDataToEndOfFile()
        let errorData = stderr.fileHandleForReading.readDataToEndOfFile()
        let output = String(data: outputData, encoding: .utf8) ?? ""
        let errorOutput = String(data: errorData, encoding: .utf8) ?? ""

        guard process.terminationStatus == 0 else {
            let message = errorOutput.trimmingCharacters(in: .whitespacesAndNewlines)
            throw DocumentImportError.extractionFailed(
                message.isEmpty ? "Document import command failed." : message
            )
        }

        return output
    }
}
