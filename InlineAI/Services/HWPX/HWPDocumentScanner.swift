import Foundation

// @MX:NOTE: HWPDocumentSnapshotParser normalizes MCP payloads into an ordered block snapshot.

enum HWPDocumentSnapshotParser {
    static func parse(
        payload: [String: Any],
        documentPath: String,
        scannedAt: Date = Date(),
        options: HWPDocumentScanOptions = .default
    ) -> HWPDocumentSnapshot? {
        var workingPayload = payload
        if let nested = payload["document"] as? [String: Any] {
            workingPayload = nested
        } else if let nested = payload["result"] as? [String: Any] {
            workingPayload = nested
        }

        let documentTitle = URL(fileURLWithPath: documentPath).deletingPathExtension().lastPathComponent
        var state = ParseState(options: options)
        parseRootPayload(workingPayload, into: &state)

        let normalizedBlocks = state.blocks.filter { block in
            options.includeEmptyBlocks || !block.isEmpty
        }
        let limitedBlocks: [HWPDocumentBlock]
        if let maxBlocks = options.maxBlocks, maxBlocks >= 0 {
            limitedBlocks = Array(normalizedBlocks.prefix(maxBlocks))
        } else {
            limitedBlocks = normalizedBlocks
        }

        guard !limitedBlocks.isEmpty else { return nil }

        return HWPDocumentSnapshot(
            documentPath: documentPath,
            documentTitle: documentTitle,
            scannedAt: scannedAt,
            blocks: limitedBlocks
        )
    }

    private struct ParseState {
        let options: HWPDocumentScanOptions
        var blocks: [HWPDocumentBlock] = []
        var nextOrder: Int = 0

        mutating func append(
            kind: HWPDocumentBlockKind,
            text: String,
            headingPath: [String],
            anchor: HWPDocumentAnchor,
            parentID: String?,
            metadata: [String: String],
            explicitID: String? = nil
        ) -> String? {
            guard shouldInclude(kind: kind) else { return nil }
            let trimmedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
            let blockID = explicitID?.trimmingCharacters(in: .whitespacesAndNewlines)
            let resolvedID = (blockID?.isEmpty == false) ? blockID! : "block-\(nextOrder)"
            let block = HWPDocumentBlock(
                id: resolvedID,
                kind: kind,
                text: trimmedText,
                headingPath: headingPath,
                anchor: anchor,
                parentID: parentID,
                order: nextOrder,
                metadata: metadata
            )
            blocks.append(block)
            nextOrder += 1
            return resolvedID
        }

        private func shouldInclude(kind: HWPDocumentBlockKind) -> Bool {
            switch kind {
            case .table, .tableRow, .tableCell:
                return options.includeTables
            case .caption:
                return options.includeCaptions
            default:
                return true
            }
        }
    }

    private static func parseRootPayload(_ payload: [String: Any], into state: inout ParseState) {
        if let blocks = payload["blocks"] as? [Any] {
            parseEntries(blocks, headingPath: [], parentID: nil, into: &state)
            return
        }

        if let sections = payload["sections"] as? [Any] {
            parseSections(sections, inheritedHeadingPath: [], into: &state)
            return
        }

        if let paragraphs = payload["paragraphs"] as? [Any] {
            parseEntries(paragraphs, headingPath: [], parentID: nil, into: &state)
            return
        }

        if let content = payload["content"] as? [Any] {
            parseEntries(content, headingPath: [], parentID: nil, into: &state)
            return
        }

        if let text = firstString(in: payload, keys: ["text", "content", "value", "document_text"]) {
            parsePlainText(text, headingPath: [], parentID: nil, into: &state)
        }
    }

    private static func parseSections(
        _ sections: [Any],
        inheritedHeadingPath: [String],
        into state: inout ParseState
    ) {
        for (index, rawSection) in sections.enumerated() {
            guard let section = rawSection as? [String: Any] else { continue }
            let title = firstString(
                in: section,
                keys: ["title", "name", "heading", "section_title"]
            )?.trimmingCharacters(in: .whitespacesAndNewlines)
            let anchor = anchor(from: section, fallbackBlockIndex: index)
            let blockID: String?
            var nextHeadingPath = inheritedHeadingPath
            if let title, !title.isEmpty {
                blockID = state.append(
                    kind: .heading,
                    text: title,
                    headingPath: inheritedHeadingPath,
                    anchor: anchor,
                    parentID: nil,
                    metadata: metadata(from: section),
                    explicitID: firstString(in: section, keys: ["id", "section_id"])
                )
                nextHeadingPath.append(title)
            } else {
                blockID = nil
            }

            if let blocks = firstArray(in: section, keys: ["blocks", "elements", "paragraphs"]) {
                parseEntries(blocks, headingPath: nextHeadingPath, parentID: blockID, into: &state)
            }

            if let tables = section["tables"] as? [Any] {
                parseEntries(
                    tables,
                    headingPath: nextHeadingPath,
                    parentID: blockID,
                    into: &state,
                    insideTableContext: !state.options.includeTables
                )
            }

            if let nestedSections = section["sections"] as? [Any] {
                parseSections(nestedSections, inheritedHeadingPath: nextHeadingPath, into: &state)
            }
        }
    }

    private static func parseEntries(
        _ entries: [Any],
        headingPath: [String],
        parentID: String?,
        into state: inout ParseState,
        insideTableContext: Bool = false
    ) {
        var currentHeadingPath = headingPath
        for (index, rawEntry) in entries.enumerated() {
            if insideTableContext && !state.options.includeTables {
                continue
            }

            guard let entry = rawEntry as? [String: Any] else {
                if let text = rawEntry as? String {
                    parsePlainText(text, headingPath: currentHeadingPath, parentID: parentID, into: &state)
                }
                continue
            }

            let kind = blockKind(from: entry)
            let anchor = anchor(from: entry, fallbackBlockIndex: index)
            let explicitID = firstString(in: entry, keys: ["id", "block_id", "element_id"])
            let text = resolvedText(from: entry, kind: kind)
            let metadata = metadata(from: entry)
            let entryHeadingPath = kind == .heading ? headingPath : currentHeadingPath
            let blockID = state.append(
                kind: kind,
                text: text,
                headingPath: entryHeadingPath,
                anchor: anchor,
                parentID: parentID,
                metadata: metadata,
                explicitID: explicitID
            )

            var nextHeadingPath = currentHeadingPath
            if kind == .heading {
                let headingText = text.trimmingCharacters(in: .whitespacesAndNewlines)
                if !headingText.isEmpty {
                    nextHeadingPath = resolvedHeadingPath(
                        for: entry,
                        currentHeadingPath: currentHeadingPath,
                        baseHeadingPath: headingPath,
                        newTitle: headingText
                    )
                    currentHeadingPath = nextHeadingPath
                }
            }

            if let sections = entry["sections"] as? [Any] {
                parseSections(sections, inheritedHeadingPath: nextHeadingPath, into: &state)
            }

            let childInsideTableContext = insideTableContext || isTableKind(kind)
            if let nested = firstArray(in: entry, keys: ["children", "blocks", "elements", "paragraphs", "rows", "cells"]) {
                parseEntries(
                    nested,
                    headingPath: nextHeadingPath,
                    parentID: blockID ?? parentID,
                    into: &state,
                    insideTableContext: childInsideTableContext
                )
            }

            if blockID == nil,
               let plainText = firstString(in: entry, keys: ["text", "content", "value"]),
               kind == .unknown {
                parsePlainText(plainText, headingPath: currentHeadingPath, parentID: parentID, into: &state)
            }
        }
    }

    private static func parsePlainText(
        _ text: String,
        headingPath: [String],
        parentID: String?,
        into state: inout ParseState
    ) {
        let normalized = text.replacingOccurrences(of: "\r\n", with: "\n")
        let paragraphs = normalized
            .components(separatedBy: "\n\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        for (index, paragraph) in paragraphs.enumerated() {
            _ = state.append(
                kind: .paragraph,
                text: paragraph,
                headingPath: headingPath,
                anchor: HWPDocumentAnchor(blockIndex: index),
                parentID: parentID,
                metadata: [:]
            )
        }
    }

    private static func blockKind(from entry: [String: Any]) -> HWPDocumentBlockKind {
        let rawKind = firstString(in: entry, keys: ["type", "kind", "block_type", "node_type"])?
            .lowercased() ?? ""
        if rawKind.contains("heading") || rawKind.contains("title") || rawKind.contains("section") {
            return .heading
        }
        if rawKind.contains("tablecell") || rawKind == "cell" || rawKind.contains("table_cell") {
            return .tableCell
        }
        if rawKind.contains("tablerow") || rawKind == "row" || rawKind.contains("table_row") {
            return .tableRow
        }
        if rawKind.contains("table") {
            return .table
        }
        if rawKind.contains("list") || rawKind.contains("bullet") || rawKind.contains("item") {
            return .listItem
        }
        if rawKind.contains("caption") {
            return .caption
        }
        if rawKind.contains("paragraph") || rawKind.contains("para") || rawKind.contains("text") {
            return .paragraph
        }
        if firstString(in: entry, keys: ["text", "content", "value"]) != nil,
           entry["index"] != nil || entry["paragraph_index"] != nil || entry["paragraphIndex"] != nil
            || entry["elementIndex"] != nil || entry["element_index"] != nil {
            return .paragraph
        }
        return .unknown
    }

    private static func resolvedText(from entry: [String: Any], kind: HWPDocumentBlockKind) -> String {
        if let text = firstString(in: entry, keys: ["text", "content", "value"]) {
            return text
        }

        if let title = firstString(in: entry, keys: ["title", "name", "heading"]) {
            return title
        }

        if kind == .table,
           let rows = entry["rows"] as? [Any] {
            return summarizeTable(rows)
        }

        if let children = firstArray(in: entry, keys: ["children", "cells"]),
           !children.isEmpty {
            let flattened = children.compactMap { child -> String? in
                guard let dictionary = child as? [String: Any] else { return child as? String }
                return firstString(in: dictionary, keys: ["text", "content", "value", "title"])
            }
            return flattened.joined(separator: " | ")
        }

        return ""
    }

    private static func summarizeTable(_ rows: [Any]) -> String {
        rows.compactMap { row -> String? in
            guard let dictionary = row as? [String: Any] else { return nil }
            let cells = firstArray(in: dictionary, keys: ["cells", "children"]) ?? []
            let values = cells.compactMap { cell -> String? in
                guard let cellDictionary = cell as? [String: Any] else { return cell as? String }
                return firstString(in: cellDictionary, keys: ["text", "content", "value"])
            }
            guard !values.isEmpty else { return nil }
            return values.joined(separator: " | ")
        }
        .joined(separator: "\n")
    }

    private static func anchor(from entry: [String: Any], fallbackBlockIndex: Int?) -> HWPDocumentAnchor {
        HWPDocumentAnchor(
            sectionIndex: intValue(entry["sectionIndex"] ?? entry["section_index"] ?? entry["section"]),
            paragraphIndex: intValue(entry["paragraphIndex"] ?? entry["paragraph_index"] ?? entry["elementIndex"] ?? entry["element_index"] ?? entry["index"]),
            runIndex: intValue(entry["runIndex"] ?? entry["run_index"]),
            blockIndex: intValue(entry["blockIndex"] ?? entry["block_index"]) ?? fallbackBlockIndex
        )
    }

    private static func metadata(from entry: [String: Any]) -> [String: String] {
        var metadata: [String: String] = [:]
        let keys = ["type", "kind", "style", "level", "role", "page", "doc_id", "section_id"]
        for key in keys {
            if let value = stringValue(entry[key])?.trimmingCharacters(in: .whitespacesAndNewlines),
               !value.isEmpty {
                metadata[key] = value
            }
        }
        if let runs = entry["runs"] as? [Any] {
            metadata["run_count"] = String(runs.count)
        }
        if let rows = entry["rows"] as? [Any] {
            metadata["row_count"] = String(rows.count)
        }
        if let cells = entry["cells"] as? [Any] {
            metadata["cell_count"] = String(cells.count)
        }
        return metadata
    }

    private static func isTableKind(_ kind: HWPDocumentBlockKind) -> Bool {
        switch kind {
        case .table, .tableRow, .tableCell:
            return true
        default:
            return false
        }
    }

    private static func resolvedHeadingPath(
        for entry: [String: Any],
        currentHeadingPath: [String],
        baseHeadingPath: [String],
        newTitle: String
    ) -> [String] {
        if let level = intValue(entry["level"]), level > 0 {
            let prefixCount = max(0, level - 1)
            let prefix = Array(currentHeadingPath.prefix(prefixCount))
            return prefix + [newTitle]
        }

        if currentHeadingPath.count > baseHeadingPath.count {
            return Array(currentHeadingPath.dropLast()) + [newTitle]
        }

        return baseHeadingPath + [newTitle]
    }

    private static func firstString(in dictionary: [String: Any], keys: [String]) -> String? {
        for key in keys {
            if let value = stringValue(dictionary[key]) {
                return value
            }
        }
        return nil
    }

    private static func firstArray(in dictionary: [String: Any], keys: [String]) -> [Any]? {
        for key in keys {
            if let value = dictionary[key] as? [Any] {
                return value
            }
        }
        return nil
    }

    private static func stringValue(_ value: Any?) -> String? {
        switch value {
        case let value as String:
            return value
        case let value as NSNumber:
            return value.stringValue
        case let value as [String]:
            return value.joined(separator: " > ")
        default:
            return nil
        }
    }

    private static func intValue(_ value: Any?) -> Int? {
        switch value {
        case let value as Int:
            return value
        case let value as NSNumber:
            return value.intValue
        case let value as String:
            return Int(value)
        default:
            return nil
        }
    }
}
