@preconcurrency import Foundation
import OSLog

// @MX:NOTE: Bridges InlineAI with external hwpx-mcp server (JSON-RPC 2.0 over stdio).
// @MX:TODO: LEGACY FALLBACK ONLY — .hwp 및 .hwpx 읽기/편집의 정본 경로는 rhwp-mcp + HwpBridgeRouter + RhwpMcpBridgeService.
// 이 서비스는 rhwp #196 (.hwpx 저장 차단) 때문에 .hwpx 쓰기 경로만 계속 유지한다.
// 업스트림 rhwp 가 .hwpx 저장을 해소하면 Services/HWPX/ 전체가 제거 대상이 된다.
// Phase A/C (2026-04-23): planner 알고리즘은 rhwp-mcp/src/planner/* (TS) 가 정본. Swift planner 파일들은
// 이 서비스가 쓰는 동안만 deprecated 상태로 유지.

protocol HWPXDirectEditing: Sendable {
    func replaceSelection(originalText: String, with transformedText: String, context: AppContext) async -> Bool
    func applyEdit(
        intent: HWPDocumentEditIntent,
        reference: HWPDocumentSelectionReference,
        text: String?,
        context: AppContext
    ) async -> Bool
    func undoLastEdit() async -> Bool
    func scanDocument(context: AppContext, options: HWPDocumentScanOptions) async -> HWPDocumentSnapshot?
    func shutdown() async
    func lastFailureMessage() async -> String?
}

enum HWPXMCPBridgeError: LocalizedError, Sendable {
    case commandNotFound(String)
    case processStartFailed(String)
    case invalidResponseFormat
    case requestTimedOut(seconds: Double)
    case rpcError(code: Int, message: String)
    case toolError(toolName: String, message: String)
    case writeFailed
    case missingDocumentPath(windowTitle: String)
    case missingRequiredTools([String])

    var errorDescription: String? {
        switch self {
        case .commandNotFound(let command):
            return "hwpx-mcp command not found: \(command)"
        case .processStartFailed(let message):
            return "Failed to start hwpx-mcp process: \(message)"
        case .invalidResponseFormat:
            return "Invalid MCP response format"
        case .requestTimedOut(let seconds):
            return "MCP request timed out after \(seconds)s"
        case .rpcError(_, let message):
            return "MCP RPC error: \(message)"
        case .toolError(let toolName, let message):
            return "MCP tool '\(toolName)' failed: \(message)"
        case .writeFailed:
            return "Failed to write MCP request to stdin"
        case .missingDocumentPath(let windowTitle):
            return "Unable to resolve target HWPX file path from window title: \(windowTitle)"
        case .missingRequiredTools(let names):
            return "Required MCP tools are missing: \(names.joined(separator: ", "))"
        }
    }
}

actor HWPXMCPBridgeService: HWPXDirectEditing {
    private static let logger = Logger(subsystem: "com.hyoseopkim.inline-ai", category: "HWPXMCPBridge")

    private struct ScanToolCandidate {
        let name: String
        let arguments: @Sendable (String) -> [String: Any]
    }

    private struct PendingRequest {
        let continuation: CheckedContinuation<Data, Error>
        let timeoutTask: Task<Void, Never>
    }

    private var process: Process?
    private var stdinHandle: FileHandle?
    private var stdoutHandle: FileHandle?
    private var stderrHandle: FileHandle?
    private var isInitialized = false
    private var nextRequestID = 1
    private var pendingRequests: [Int: PendingRequest] = [:]
    private var stdoutBuffer = Data()
    private var lastError: String?
    private var availableToolNames: Set<String>?
    private var fileNamePathCache: [String: String] = [:]
    private var undoStack: [HWPDocumentUndoRecord] = []

    func replaceSelection(originalText: String, with transformedText: String, context: AppContext) async -> Bool {
        await performEdit(
            intent: .replaceSelection,
            reference: HWPDocumentSelectionReference(selectedText: originalText),
            text: transformedText,
            context: context
        )
    }

    func applyEdit(
        intent: HWPDocumentEditIntent,
        reference: HWPDocumentSelectionReference,
        text: String?,
        context: AppContext
    ) async -> Bool {
        await performEdit(intent: intent, reference: reference, text: text, context: context)
    }

    func undoLastEdit() async -> Bool {
        guard let record = undoStack.last else {
            lastError = "No structured HWP edit is available to undo"
            return false
        }

        var openedDocID: String?
        let timeout = requestTimeoutSeconds()

        do {
            try await ensureInitialized()
            try await refreshToolCatalogIfNeeded()

            let openResult = try await callTool(
                named: "open_document",
                arguments: ["file_path": record.documentPath],
                timeout: timeout
            )

            let openPayload = try extractToolPayload(from: openResult)
            guard let docID = openPayload["doc_id"] as? String, !docID.isEmpty else {
                throw HWPXMCPBridgeError.invalidResponseFormat
            }
            openedDocID = docID

            try await executeDocumentActions(record.actions, docID: docID, timeout: timeout)

            _ = try await callTool(
                named: "save_document",
                arguments: [
                    "doc_id": docID,
                    "create_backup": true,
                    "verify_integrity": true,
                ],
                timeout: max(timeout, 15)
            )

            await closeDocumentSilently(docID: docID, timeout: timeout)
            undoStack.removeLast()
            lastError = nil
            Self.logger.info("HWPX MCP undo succeeded")
            return true
        } catch {
            if let openedDocID {
                await closeDocumentSilently(docID: openedDocID, timeout: timeout)
            }

            let message = (error as? LocalizedError)?.errorDescription ?? String(describing: error)
            lastError = message
            Self.logger.error("HWPX MCP undo failed: \(message, privacy: .public)")
            return false
        }
    }

    private func performEdit(
        intent: HWPDocumentEditIntent,
        reference: HWPDocumentSelectionReference,
        text: String?,
        context: AppContext
    ) async -> Bool {
        let normalizedReplaceSelectionText = intent == .replaceSelection
            ? normalizedSelectionText(from: reference)
            : nil

        if intent == .replaceSelection,
           (normalizedReplaceSelectionText == nil ||
            text?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty != false) {
            lastError = "Replace operations require both selectedText and replacement text"
            return false
        }

        var openedDocID: String?
        let timeout = requestTimeoutSeconds()

        do {
            try await ensureInitialized()
            try await refreshToolCatalogIfNeeded()

            let targetPath = try resolveTargetDocumentPath(for: context)
            let openResult = try await callTool(
                named: "open_document",
                arguments: ["file_path": targetPath],
                timeout: timeout
            )

            let openPayload = try extractToolPayload(from: openResult)
            guard let docID = openPayload["doc_id"] as? String, !docID.isEmpty else {
                throw HWPXMCPBridgeError.invalidResponseFormat
            }
            openedDocID = docID
            let pendingUndoRecord: HWPDocumentUndoRecord

            switch intent {
            case .replaceSelection:
                let replacementText = text ?? ""
                let normalizedReference = HWPDocumentSelectionReference(
                    preferredBlockID: reference.preferredBlockID,
                    anchor: reference.anchor,
                    range: reference.range,
                    selectedText: normalizedReplaceSelectionText,
                    preferredSectionPath: reference.preferredSectionPath,
                    contextRadius: reference.contextRadius
                )

                pendingUndoRecord = try await updateDocumentContent(
                    docID: docID,
                    documentPath: targetPath,
                    reference: normalizedReference,
                    transformedText: replacementText,
                    timeout: timeout
                )

            default:
                guard let snapshot = await scanDocumentSnapshot(
                    docID: docID,
                    documentPath: targetPath,
                    options: .default,
                    timeout: timeout
                ) else {
                    throw HWPXMCPBridgeError.toolError(
                        toolName: "scan_document",
                        message: "Could not load structured document snapshot before editing"
                    )
                }

                let mutationPlanner = HWPDocumentMutationPlanner(snapshot: snapshot)
                guard let mutationPlan = mutationPlanner.plan(intent: intent, reference: reference, text: text) else {
                    throw HWPXMCPBridgeError.toolError(
                        toolName: "plan_edit",
                        message: "Could not resolve a concrete edit plan for the requested selection"
                    )
                }

                let commandActions = commandActions(from: mutationPlan.actions)
                try await executeDocumentActions(commandActions, docID: docID, timeout: timeout)
                pendingUndoRecord = makeUndoRecord(for: mutationPlan, documentPath: targetPath)
            }

            _ = try await callTool(
                named: "save_document",
                arguments: [
                    "doc_id": docID,
                    "create_backup": true,
                    "verify_integrity": true,
                ],
                timeout: max(timeout, 15)
            )

            await closeDocumentSilently(docID: docID, timeout: timeout)
            undoStack.append(pendingUndoRecord)
            lastError = nil
            Self.logger.info("HWPX MCP structured edit succeeded for \(intent.rawValue, privacy: .public)")
            return true
        } catch {
            if let openedDocID {
                await closeDocumentSilently(docID: openedDocID, timeout: timeout)
            }

            let message = (error as? LocalizedError)?.errorDescription ?? String(describing: error)
            lastError = message
            Self.logger.error("HWPX MCP edit failed for \(intent.rawValue, privacy: .public): \(message, privacy: .public)")
            return false
        }
    }

    func lastFailureMessage() async -> String? {
        lastError
    }

    func scanDocument(
        context: AppContext,
        options: HWPDocumentScanOptions = .default
    ) async -> HWPDocumentSnapshot? {
        var openedDocID: String?
        let timeout = requestTimeoutSeconds()

        do {
            try await ensureInitialized()
            try await refreshToolCatalogIfNeeded()

            let targetPath = try resolveTargetDocumentPath(for: context)
            let openResult = try await callTool(
                named: "open_document",
                arguments: ["file_path": targetPath],
                timeout: timeout
            )

            let openPayload = try extractToolPayload(from: openResult)
            guard let docID = openPayload["doc_id"] as? String, !docID.isEmpty else {
                throw HWPXMCPBridgeError.invalidResponseFormat
            }
            openedDocID = docID

            for candidate in documentScanToolCandidates(options: options) where hasTool(candidate.name) {
                do {
                    let scanResult = try await callTool(
                        named: candidate.name,
                        arguments: candidate.arguments(docID),
                        timeout: timeout
                    )
                    let scanPayload = try extractToolPayload(from: scanResult)
                    if let snapshot = HWPDocumentSnapshotParser.parse(
                        payload: scanPayload,
                        documentPath: targetPath,
                        options: options
                    ) {
                        await closeDocumentSilently(docID: docID, timeout: timeout)
                        lastError = nil
                        Self.logger.info("HWPX document scan succeeded using \(candidate.name, privacy: .public)")
                        return snapshot
                    }
                } catch {
                    let message = (error as? LocalizedError)?.errorDescription ?? String(describing: error)
                    Self.logger.debug("Document scan tool \(candidate.name, privacy: .public) failed: \(message, privacy: .public)")
                }
            }

            await closeDocumentSilently(docID: docID, timeout: timeout)
            lastError = "No supported MCP scan tool returned a structured document payload"
            return nil
        } catch {
            if let openedDocID {
                await closeDocumentSilently(docID: openedDocID, timeout: timeout)
            }

            let message = (error as? LocalizedError)?.errorDescription ?? String(describing: error)
            lastError = message
            Self.logger.error("HWPX document scan failed: \(message, privacy: .public)")
            return nil
        }
    }

    func shutdown() async {
        cleanupProcess(reason: "shutdown")
        Self.logger.info("HWPX MCP bridge shutdown complete")
    }

    // MARK: - Document Update Flow

    private func updateDocumentContent(
        docID: String,
        documentPath: String,
        reference: HWPDocumentSelectionReference,
        transformedText: String,
        timeout: Double
    ) async throws -> HWPDocumentUndoRecord {
        let normalizedTransformed = transformedText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let normalizedOriginal = normalizedSelectionText(from: reference),
              !normalizedTransformed.isEmpty else {
            throw HWPXMCPBridgeError.toolError(
                toolName: "update",
                message: "Replace operations require both original and transformed text"
            )
        }

        let replacementAction = await plannedReplacementAction(
            docID: docID,
            documentPath: documentPath,
            reference: HWPDocumentSelectionReference(
                preferredBlockID: reference.preferredBlockID,
                anchor: reference.anchor,
                range: reference.range,
                selectedText: normalizedOriginal,
                preferredSectionPath: reference.preferredSectionPath,
                contextRadius: reference.contextRadius
            ),
            timeout: timeout
        )
        let searchSourceText = replacementAction?.oldText ?? normalizedOriginal
        let fallbackUndoRecord = HWPDocumentUndoRecord(
            documentPath: documentPath,
            actions: [.replaceText(oldText: transformedText, newText: searchSourceText)]
        )

        switch replacementAction {
        case .updateParagraph(let sectionIndex, let paragraphIndex, let runIndex, let oldText) where hasTool("update_paragraph_text"):
            do {
                _ = try await callTool(
                    named: "update_paragraph_text",
                    arguments: [
                        "doc_id": docID,
                        "section_index": sectionIndex,
                        "paragraph_index": paragraphIndex,
                        "run_index": runIndex,
                        "text": transformedText,
                    ],
                    timeout: timeout
                )
                return HWPDocumentUndoRecord(
                    documentPath: documentPath,
                    actions: [
                        .updateParagraph(
                            sectionIndex: sectionIndex,
                            paragraphIndex: paragraphIndex,
                            runIndex: runIndex,
                            text: oldText
                        )
                    ]
                )
            } catch {
                let message = (error as? LocalizedError)?.errorDescription ?? String(describing: error)
                Self.logger.debug("Structured paragraph update failed, falling back: \(message, privacy: .public)")
            }

        case .updateParagraphPreservingStyles(let sectionIndex, let paragraphIndex, let oldText) where hasTool("update_paragraph_text_preserve_styles"):
            do {
                _ = try await callTool(
                    named: "update_paragraph_text_preserve_styles",
                    arguments: [
                        "doc_id": docID,
                        "section_index": sectionIndex,
                        "paragraph_index": paragraphIndex,
                        "text": transformedText,
                    ],
                    timeout: timeout
                )
                return HWPDocumentUndoRecord(
                    documentPath: documentPath,
                    actions: [
                        .updateParagraphPreservingStyles(
                            sectionIndex: sectionIndex,
                            paragraphIndex: paragraphIndex,
                            text: oldText
                        )
                    ]
                )
            } catch {
                let message = (error as? LocalizedError)?.errorDescription ?? String(describing: error)
                Self.logger.debug("Preserve-styles paragraph update failed, falling back: \(message, privacy: .public)")
            }

        default:
            break
        }

        if hasTool("search_text") && hasTool("update_paragraph_text") && (replacementAction?.shouldUseSearchTextPhase ?? true) {
            let searchResult = try await callTool(
                named: "search_text",
                arguments: [
                    "doc_id": docID,
                    "query": searchSourceText,
                    "case_sensitive": true,
                    "regex": false,
                    "include_tables": true,
                ],
                timeout: timeout
            )

            if let searchPayload = try? extractToolPayload(from: searchResult),
               let location = extractFirstSearchLocation(from: searchPayload),
               let sectionIndex = location.sectionIndex,
               let paragraphIndex = location.paragraphIndex {
                _ = try await callTool(
                    named: "update_paragraph_text",
                    arguments: [
                        "doc_id": docID,
                        "section_index": sectionIndex,
                        "paragraph_index": paragraphIndex,
                        "run_index": location.runIndex ?? 0,
                        "text": transformedText,
                    ],
                    timeout: timeout
                )
                return HWPDocumentUndoRecord(
                    documentPath: documentPath,
                    actions: [
                        .updateParagraph(
                            sectionIndex: sectionIndex,
                            paragraphIndex: paragraphIndex,
                            runIndex: location.runIndex ?? 0,
                            text: searchSourceText
                        )
                    ]
                )
            }
        }

        guard hasTool("replace_text") else {
            throw HWPXMCPBridgeError.missingRequiredTools(["replace_text"])
        }

        let replaceResult = try await callTool(
            named: "replace_text",
            arguments: [
                "doc_id": docID,
                "old_text": searchSourceText,
                "new_text": transformedText,
                "case_sensitive": true,
                "regex": false,
                "replace_all": false,
            ],
            timeout: timeout
        )

        if let payload = try? extractToolPayload(from: replaceResult),
           let count = extractReplacementCount(from: payload) {
            guard count > 0 else {
                throw HWPXMCPBridgeError.toolError(
                    toolName: "replace_text",
                    message: "No matching paragraph/text found to update"
                )
            }
        }

        // Some server versions may not provide a reliable count field.
        return fallbackUndoRecord
    }

    private func commandActions(from actions: [HWPDocumentMutationAction]) -> [HWPDocumentCommandAction] {
        actions.map { action in
            switch action {
            case .insertParagraph(let sectionIndex, let afterIndex, let text):
                return .insertParagraph(sectionIndex: sectionIndex, afterIndex: afterIndex, text: text)
            case .deleteParagraph(let sectionIndex, let paragraphIndex):
                return .deleteParagraph(sectionIndex: sectionIndex, paragraphIndex: paragraphIndex)
            }
        }
    }

    private func makeUndoRecord(
        for mutationPlan: HWPDocumentMutationPlan,
        documentPath: String
    ) -> HWPDocumentUndoRecord {
        let undoActions: [HWPDocumentCommandAction]

        switch mutationPlan.editPlan.operation {
        case .insertBeforeBlock, .insertAfterBlock, .appendAfterBlock:
            let insertedTargets = mutationPlan.actions.compactMap { action -> (sectionIndex: Int, paragraphIndex: Int)? in
                guard case .insertParagraph(let sectionIndex, let afterIndex, _) = action else {
                    return nil
                }
                return (sectionIndex: sectionIndex, paragraphIndex: afterIndex + 1)
            }

            undoActions = insertedTargets
                .sorted { lhs, rhs in
                    if lhs.sectionIndex != rhs.sectionIndex {
                        return lhs.sectionIndex > rhs.sectionIndex
                    }
                    return lhs.paragraphIndex > rhs.paragraphIndex
                }
                .map { target in
                    .deleteParagraph(sectionIndex: target.sectionIndex, paragraphIndex: target.paragraphIndex)
                }

        case .deleteBlocks:
            let restoredParagraphs = mutationPlan.resolvedSelection.matchedBlocks.reduce(into: [(sectionIndex: Int, paragraphIndex: Int, text: String)]()) { result, block in
                guard let sectionIndex = block.anchor.sectionIndex,
                      let paragraphIndex = block.anchor.paragraphIndex,
                      !block.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                      !result.contains(where: { $0.sectionIndex == sectionIndex && $0.paragraphIndex == paragraphIndex }) else {
                    return
                }
                result.append((sectionIndex: sectionIndex, paragraphIndex: paragraphIndex, text: block.text))
            }

            undoActions = restoredParagraphs
                .sorted { lhs, rhs in
                    if lhs.sectionIndex != rhs.sectionIndex {
                        return lhs.sectionIndex < rhs.sectionIndex
                    }
                    return lhs.paragraphIndex < rhs.paragraphIndex
                }
                .map { paragraph in
                    .insertParagraph(
                        sectionIndex: paragraph.sectionIndex,
                        afterIndex: paragraph.paragraphIndex - 1,
                        text: paragraph.text
                    )
                }

        case .replaceBlocks:
            undoActions = []
        }

        return HWPDocumentUndoRecord(documentPath: documentPath, actions: undoActions)
    }

    private func plannedReplacementAction(
        docID: String,
        documentPath: String,
        reference: HWPDocumentSelectionReference,
        timeout: Double
    ) async -> HWPDocumentReplacementAction? {
        guard let snapshot = await scanDocumentSnapshot(
            docID: docID,
            documentPath: documentPath,
            options: .default,
            timeout: timeout
        ) else {
            return nil
        }

        let planner = HWPDocumentReplacementPlanner(snapshot: snapshot)
        return planner.planReplaceSelection(reference: reference)
    }

    private func normalizedSelectionText(from reference: HWPDocumentSelectionReference) -> String? {
        let normalized = reference.selectedText?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard let normalized, !normalized.isEmpty else {
            return nil
        }
        return normalized
    }

    private func executeDocumentActions(
        _ actions: [HWPDocumentCommandAction],
        docID: String,
        timeout: Double
    ) async throws {
        for action in actions {
            switch action {
            case .insertParagraph(let sectionIndex, let afterIndex, let text):
                guard hasTool("insert_paragraph") else {
                    throw HWPXMCPBridgeError.missingRequiredTools(["insert_paragraph"])
                }
                do {
                    _ = try await callTool(
                        named: "insert_paragraph",
                        arguments: [
                            "doc_id": docID,
                            "section_index": sectionIndex,
                            "after_index": afterIndex,
                            "text": text,
                            "auto_hanging_indent": true,
                        ],
                        timeout: timeout
                    )
                } catch {
                    let message = (error as? LocalizedError)?.errorDescription ?? String(describing: error)
                    Self.logger.debug("insert_paragraph with auto hanging indent failed, retrying without indent: \(message, privacy: .public)")
                    _ = try await callTool(
                        named: "insert_paragraph",
                        arguments: [
                            "doc_id": docID,
                            "section_index": sectionIndex,
                            "after_index": afterIndex,
                            "text": text,
                            "auto_hanging_indent": false,
                        ],
                        timeout: timeout
                    )
                }

            case .deleteParagraph(let sectionIndex, let paragraphIndex):
                guard hasTool("delete_paragraph") else {
                    throw HWPXMCPBridgeError.missingRequiredTools(["delete_paragraph"])
                }
                _ = try await callTool(
                    named: "delete_paragraph",
                    arguments: [
                        "doc_id": docID,
                        "section_index": sectionIndex,
                        "paragraph_index": paragraphIndex,
                    ],
                    timeout: timeout
                )

            case .updateParagraph(let sectionIndex, let paragraphIndex, let runIndex, let text):
                guard hasTool("update_paragraph_text") else {
                    throw HWPXMCPBridgeError.missingRequiredTools(["update_paragraph_text"])
                }
                _ = try await callTool(
                    named: "update_paragraph_text",
                    arguments: [
                        "doc_id": docID,
                        "section_index": sectionIndex,
                        "paragraph_index": paragraphIndex,
                        "run_index": runIndex,
                        "text": text,
                    ],
                    timeout: timeout
                )

            case .updateParagraphPreservingStyles(let sectionIndex, let paragraphIndex, let text):
                guard hasTool("update_paragraph_text_preserve_styles") else {
                    throw HWPXMCPBridgeError.missingRequiredTools(["update_paragraph_text_preserve_styles"])
                }
                _ = try await callTool(
                    named: "update_paragraph_text_preserve_styles",
                    arguments: [
                        "doc_id": docID,
                        "section_index": sectionIndex,
                        "paragraph_index": paragraphIndex,
                        "text": text,
                    ],
                    timeout: timeout
                )

            case .replaceText(let oldText, let newText):
                guard hasTool("replace_text") else {
                    throw HWPXMCPBridgeError.missingRequiredTools(["replace_text"])
                }
                let replaceResult = try await callTool(
                    named: "replace_text",
                    arguments: [
                        "doc_id": docID,
                        "old_text": oldText,
                        "new_text": newText,
                        "case_sensitive": true,
                        "regex": false,
                        "replace_all": false,
                    ],
                    timeout: timeout
                )

                if let payload = try? extractToolPayload(from: replaceResult),
                   let count = extractReplacementCount(from: payload),
                   count <= 0 {
                    throw HWPXMCPBridgeError.toolError(
                        toolName: "replace_text",
                        message: "No matching paragraph/text found to update"
                    )
                }
            }
        }
    }

    private func scanDocumentSnapshot(
        docID: String,
        documentPath: String,
        options: HWPDocumentScanOptions,
        timeout: Double
    ) async -> HWPDocumentSnapshot? {
        for candidate in documentScanToolCandidates(options: options) where hasTool(candidate.name) {
            do {
                let scanResult = try await callTool(
                    named: candidate.name,
                    arguments: candidate.arguments(docID),
                    timeout: timeout
                )
                let scanPayload = try extractToolPayload(from: scanResult)
                if let snapshot = HWPDocumentSnapshotParser.parse(
                    payload: scanPayload,
                    documentPath: documentPath,
                    options: options
                ) {
                    return snapshot
                }
            } catch {
                let message = (error as? LocalizedError)?.errorDescription ?? String(describing: error)
                Self.logger.debug("Inline scan during replacement failed for \(candidate.name, privacy: .public): \(message, privacy: .public)")
            }
        }

        return nil
    }

    private func closeDocumentSilently(docID: String, timeout: Double) async {
        guard hasTool("close_document") else { return }
        _ = try? await callTool(
            named: "close_document",
            arguments: ["doc_id": docID],
            timeout: timeout
        )
    }

    // MARK: - Process Lifecycle

    private func ensureInitialized() async throws {
        try ensureProcessRunning()
        guard !isInitialized else { return }

        let initializeParams: [String: Any] = [
            "protocolVersion": "2024-11-05",
            "capabilities": [:],
            "clientInfo": [
                "name": "InlineAI",
                "version": "0.1.0",
            ],
        ]

        _ = try await sendRequest(
            method: "initialize",
            params: initializeParams,
            timeoutSeconds: min(requestTimeoutSeconds(), 8.0)
        )

        try sendNotification(method: "notifications/initialized", params: [:])
        isInitialized = true
        availableToolNames = nil
        Self.logger.info("HWPX MCP bridge initialized")
    }

    private func ensureProcessRunning() throws {
        if let process, process.isRunning {
            return
        }

        if process != nil {
            cleanupProcess(reason: "restart")
        }

        let commandAndArgs = resolveCommandAndArguments()
        let command = commandAndArgs.command
        let arguments = commandAndArgs.arguments

        guard let executablePath = resolveExecutablePath(command: command) else {
            throw HWPXMCPBridgeError.commandNotFound(command)
        }

        let newProcess = Process()
        let stdinPipe = Pipe()
        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()

        newProcess.executableURL = URL(fileURLWithPath: executablePath)
        newProcess.arguments = arguments
        newProcess.standardInput = stdinPipe
        newProcess.standardOutput = stdoutPipe
        newProcess.standardError = stderrPipe

        newProcess.terminationHandler = { [weak self] proc in
            let status = proc.terminationStatus
            Task { await self?.handleTermination(status: status) }
        }

        do {
            try newProcess.run()
        } catch {
            throw HWPXMCPBridgeError.processStartFailed(error.localizedDescription)
        }

        process = newProcess
        stdinHandle = stdinPipe.fileHandleForWriting
        stdoutHandle = stdoutPipe.fileHandleForReading
        stderrHandle = stderrPipe.fileHandleForReading
        isInitialized = false
        availableToolNames = nil
        stdoutBuffer.removeAll(keepingCapacity: true)

        stdoutPipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard !data.isEmpty else { return }
            Task { await self?.consumeStdoutChunk(data) }
        }

        stderrPipe.fileHandleForReading.readabilityHandler = { handle in
            let data = handle.availableData
            guard !data.isEmpty,
                  let line = String(data: data, encoding: .utf8)?
                    .trimmingCharacters(in: .whitespacesAndNewlines),
                  !line.isEmpty else { return }
            Self.logger.debug("hwpx-mcp stderr: \(line, privacy: .public)")
        }

        Self.logger.info("Started hwpx-mcp process: \(command, privacy: .public)")
    }

    private func handleTermination(status: Int32) {
        let message = "hwpx-mcp process terminated (\(status))"
        lastError = message
        cleanupProcess(reason: message)
    }

    private func cleanupProcess(reason: String) {
        rejectAllPending(with: HWPXMCPBridgeError.processStartFailed(reason))

        stdoutHandle?.readabilityHandler = nil
        stderrHandle?.readabilityHandler = nil

        if let process, process.isRunning {
            process.terminate()
        }

        process = nil
        stdinHandle = nil
        stdoutHandle = nil
        stderrHandle = nil
        isInitialized = false
        availableToolNames = nil
        stdoutBuffer.removeAll(keepingCapacity: true)
    }

    // MARK: - Tool Catalog

    private func refreshToolCatalogIfNeeded() async throws {
        if availableToolNames != nil {
            return
        }

        let resultData = try await sendRequest(
            method: "tools/list",
            params: [:],
            timeoutSeconds: requestTimeoutSeconds()
        )

        guard let object = try? JSONSerialization.jsonObject(with: resultData, options: [.fragmentsAllowed]),
              let dictionary = object as? [String: Any] else {
            throw HWPXMCPBridgeError.invalidResponseFormat
        }

        let tools = dictionary["tools"] as? [Any] ?? []
        let names = tools.compactMap { ($0 as? [String: Any])?["name"] as? String }
        availableToolNames = Set(names)

        Self.logger.info("Discovered \(names.count) MCP tools")
    }

    private func hasTool(_ name: String) -> Bool {
        guard let availableToolNames else { return true }
        return availableToolNames.contains(name)
    }

    private func documentScanToolCandidates(options: HWPDocumentScanOptions) -> [ScanToolCandidate] {
        [
            ScanToolCandidate(name: "get_document_structure") { docID in
                [
                    "doc_id": docID,
                    "include_tables": options.includeTables,
                    "include_captions": options.includeCaptions,
                ]
            },
            ScanToolCandidate(name: "get_paragraphs") { docID in
                ["doc_id": docID]
            },
            ScanToolCandidate(name: "get_document_outline") { docID in
                ["doc_id": docID]
            },
            ScanToolCandidate(name: "export_document_json") { docID in
                ["doc_id": docID]
            },
            ScanToolCandidate(name: "get_document_text") { docID in
                ["doc_id": docID]
            },
            ScanToolCandidate(name: "extract_text") { docID in
                ["doc_id": docID]
            },
        ]
    }

    // MARK: - JSON-RPC

    private func callTool(
        named toolName: String,
        arguments: [String: Any],
        timeout: Double
    ) async throws -> [String: Any] {
        let params: [String: Any] = [
            "name": toolName,
            "arguments": arguments,
        ]

        let resultData = try await sendRequest(method: "tools/call", params: params, timeoutSeconds: timeout)
        guard let object = try? JSONSerialization.jsonObject(with: resultData, options: [.fragmentsAllowed]),
              let dictionary = object as? [String: Any] else {
            throw HWPXMCPBridgeError.invalidResponseFormat
        }

        if let isError = dictionary["isError"] as? Bool, isError {
            let message = extractToolErrorMessage(from: dictionary) ?? "Unknown tool error"
            throw HWPXMCPBridgeError.toolError(toolName: toolName, message: message)
        }

        return dictionary
    }

    private func sendRequest(method: String, params: [String: Any], timeoutSeconds: Double) async throws -> Data {
        try ensureProcessRunning()

        let requestID = nextRequestID
        nextRequestID += 1

        let payload: [String: Any] = [
            "jsonrpc": "2.0",
            "id": requestID,
            "method": method,
            "params": params,
        ]

        guard let stdinHandle else { throw HWPXMCPBridgeError.writeFailed }
        let serialized = try JSONSerialization.data(withJSONObject: payload)

        return try await withCheckedThrowingContinuation { continuation in
            let timeoutTask = Task { [weak self] in
                let ns = UInt64(max(0.1, timeoutSeconds) * 1_000_000_000)
                try? await Task.sleep(nanoseconds: ns)
                await self?.timeoutRequest(id: requestID, seconds: timeoutSeconds)
            }

            pendingRequests[requestID] = PendingRequest(continuation: continuation, timeoutTask: timeoutTask)

            do {
                try stdinHandle.write(contentsOf: serialized)
                try stdinHandle.write(contentsOf: Data([0x0A]))
            } catch {
                timeoutTask.cancel()
                pendingRequests.removeValue(forKey: requestID)
                continuation.resume(throwing: HWPXMCPBridgeError.writeFailed)
            }
        }
    }

    private func sendNotification(method: String, params: [String: Any]) throws {
        try ensureProcessRunning()

        let payload: [String: Any] = [
            "jsonrpc": "2.0",
            "method": method,
            "params": params,
        ]

        guard let stdinHandle else { throw HWPXMCPBridgeError.writeFailed }
        let serialized = try JSONSerialization.data(withJSONObject: payload)

        do {
            try stdinHandle.write(contentsOf: serialized)
            try stdinHandle.write(contentsOf: Data([0x0A]))
        } catch {
            throw HWPXMCPBridgeError.writeFailed
        }
    }

    private func timeoutRequest(id: Int, seconds: Double) {
        guard let pending = pendingRequests.removeValue(forKey: id) else { return }
        pending.timeoutTask.cancel()
        pending.continuation.resume(throwing: HWPXMCPBridgeError.requestTimedOut(seconds: seconds))
    }

    private func rejectAllPending(with error: Error) {
        let requests = pendingRequests
        pendingRequests.removeAll()

        for (_, pending) in requests {
            pending.timeoutTask.cancel()
            pending.continuation.resume(throwing: error)
        }
    }

    private func consumeStdoutChunk(_ chunk: Data) {
        stdoutBuffer.append(chunk)

        while let newlineIndex = stdoutBuffer.firstIndex(of: 0x0A) {
            let lineData = stdoutBuffer.prefix(upTo: newlineIndex)
            stdoutBuffer.removeSubrange(...newlineIndex)

            guard !lineData.isEmpty,
                  let line = String(data: lineData, encoding: .utf8)?
                    .trimmingCharacters(in: .whitespacesAndNewlines),
                  !line.isEmpty else {
                continue
            }

            handleResponseLine(line)
        }
    }

    private func handleResponseLine(_ line: String) {
        guard let data = line.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data),
              let dictionary = object as? [String: Any] else {
            Self.logger.debug("Skipping non-JSON MCP line: \(line, privacy: .public)")
            return
        }

        guard let id = parseResponseID(dictionary["id"]),
              let pending = pendingRequests.removeValue(forKey: id) else {
            return
        }

        pending.timeoutTask.cancel()

        if let errorPayload = dictionary["error"] as? [String: Any] {
            let code = (errorPayload["code"] as? NSNumber)?.intValue ?? -1
            let message = errorPayload["message"] as? String ?? "Unknown MCP error"
            pending.continuation.resume(throwing: HWPXMCPBridgeError.rpcError(code: code, message: message))
            return
        }

        let resultObject = dictionary["result"] ?? [:]
        let encoded = (try? JSONSerialization.data(withJSONObject: resultObject, options: [.fragmentsAllowed])) ?? Data("{}".utf8)
        pending.continuation.resume(returning: encoded)
    }

    private func parseResponseID(_ rawID: Any?) -> Int? {
        if let id = rawID as? Int { return id }
        if let number = rawID as? NSNumber { return number.intValue }
        if let text = rawID as? String { return Int(text) }
        return nil
    }

    // MARK: - Payload Parsing

    private func extractToolPayload(from toolResult: [String: Any]) throws -> [String: Any] {
        guard let content = toolResult["content"] as? [Any], !content.isEmpty else {
            return toolResult
        }

        guard let firstContent = content.first as? [String: Any],
              let text = firstContent["text"] as? String else {
            return toolResult
        }

        if let data = text.data(using: .utf8),
           let object = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]),
           let dictionary = object as? [String: Any] {
            return dictionary
        }

        return ["message": text]
    }

    private func extractToolErrorMessage(from toolResult: [String: Any]) -> String? {
        guard let content = toolResult["content"] as? [Any],
              let firstContent = content.first as? [String: Any],
              let text = firstContent["text"] as? String else {
            return nil
        }

        if let data = text.data(using: .utf8),
           let object = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]),
           let dictionary = object as? [String: Any],
           let error = dictionary["error"] as? String {
            return error
        }

        return text
    }

    private func extractReplacementCount(from payload: [String: Any]) -> Int? {
        if let count = payload["count"] as? Int {
            return count
        }
        if let count = payload["count"] as? NSNumber {
            return count.intValue
        }
        if let countObject = payload["count"] as? [String: Any] {
            if let inner = countObject["count"] as? Int {
                return inner
            }
            if let inner = countObject["count"] as? NSNumber {
                return inner.intValue
            }
        }
        return nil
    }

    private func extractFirstSearchLocation(from payload: [String: Any]) -> (sectionIndex: Int?, paragraphIndex: Int?, runIndex: Int?)? {
        guard let locations = payload["locations"] as? [Any], !locations.isEmpty else {
            return nil
        }
        guard let first = locations.first as? [String: Any] else {
            return nil
        }

        let sectionIndex = intValue(first["sectionIndex"] ?? first["section_index"])
        let paragraphIndex = intValue(first["elementIndex"] ?? first["paragraphIndex"] ?? first["paragraph_index"])
        let runIndex = intValue(first["runIndex"] ?? first["run_index"])
        return (sectionIndex, paragraphIndex, runIndex)
    }

    private func intValue(_ any: Any?) -> Int? {
        if let value = any as? Int { return value }
        if let value = any as? NSNumber { return value.intValue }
        if let value = any as? Double { return Int(value) }
        if let value = any as? String { return Int(value) }
        return nil
    }

    // MARK: - Document Path Resolution

    private func resolveTargetDocumentPath(for context: AppContext) throws -> String {
        if let hinted = UserDefaults.standard.string(forKey: SettingsStorageKey.hwpxMCPDocumentPathHint.rawValue)?
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !hinted.isEmpty,
           FileManager.default.fileExists(atPath: hinted) {
            return hinted
        }

        if let windowTitle = context.windowTitle {
            if let absolutePath = extractAbsoluteDocumentPath(from: windowTitle),
               FileManager.default.fileExists(atPath: absolutePath) {
                return absolutePath
            }

            if let fileName = extractDocumentFileName(from: windowTitle),
               let resolved = findDocumentPath(named: fileName) {
                return resolved
            }
        }

        throw HWPXMCPBridgeError.missingDocumentPath(windowTitle: context.windowTitle ?? "unknown")
    }

    private func extractAbsoluteDocumentPath(from value: String) -> String? {
        let pattern = #"(\/[^\n\r:]+?\.(?:hwpx|hwp))"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return nil
        }

        let range = NSRange(value.startIndex..<value.endIndex, in: value)
        guard let match = regex.firstMatch(in: value, options: [], range: range),
              let matchRange = Range(match.range(at: 1), in: value) else {
            return nil
        }

        return String(value[matchRange])
    }

    private func extractDocumentFileName(from value: String) -> String? {
        let pattern = #"([^\n\r\/:]+?\.(?:hwpx|hwp))"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return nil
        }

        let range = NSRange(value.startIndex..<value.endIndex, in: value)
        guard let match = regex.firstMatch(in: value, options: [], range: range),
              let matchRange = Range(match.range(at: 1), in: value) else {
            return nil
        }

        return String(value[matchRange]).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func findDocumentPath(named fileName: String) -> String? {
        if let cached = fileNamePathCache[fileName], FileManager.default.fileExists(atPath: cached) {
            return cached
        }

        let roots = documentSearchRoots()
        let manager = FileManager.default
        let maxVisited = 35_000
        var visited = 0

        for root in roots {
            let direct = root.appendingPathComponent(fileName).path
            if manager.fileExists(atPath: direct) {
                fileNamePathCache[fileName] = direct
                return direct
            }

            guard let enumerator = manager.enumerator(
                at: root,
                includingPropertiesForKeys: [.isRegularFileKey],
                options: [.skipsHiddenFiles, .skipsPackageDescendants]
            ) else {
                continue
            }

            for case let url as URL in enumerator {
                visited += 1
                if visited > maxVisited {
                    return nil
                }

                if url.lastPathComponent.caseInsensitiveCompare(fileName) == .orderedSame {
                    fileNamePathCache[fileName] = url.path
                    return url.path
                }
            }
        }

        return nil
    }

    private func documentSearchRoots() -> [URL] {
        let configured = UserDefaults.standard.string(forKey: SettingsStorageKey.hwpxMCPDocumentSearchRoots.rawValue) ?? ""
        let separators = CharacterSet(charactersIn: ",;\n")
        let configuredRoots = configured
            .components(separatedBy: separators)
            .map { $0.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .map { URL(fileURLWithPath: ($0 as NSString).expandingTildeInPath) }

        let home = URL(fileURLWithPath: NSHomeDirectory())
        let defaults = [
            home.appendingPathComponent("Documents"),
            home.appendingPathComponent("Desktop"),
            home.appendingPathComponent("Downloads"),
            home.appendingPathComponent("Development"),
        ]

        var deduped: [URL] = []
        var seen = Set<String>()

        for root in configuredRoots + defaults {
            let standardized = root.standardizedFileURL
            let key = standardized.path
            if seen.contains(key) { continue }
            seen.insert(key)
            deduped.append(standardized)
        }

        return deduped
    }

    // MARK: - Configuration

    private func resolveCommandAndArguments() -> (command: String, arguments: [String]) {
        let configuredCommand = (UserDefaults.standard.string(forKey: SettingsStorageKey.hwpxMCPCommand.rawValue) ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let configuredArgs = parseArguments(
            UserDefaults.standard.string(forKey: SettingsStorageKey.hwpxMCPArguments.rawValue) ?? ""
        )

        if !configuredCommand.isEmpty {
            return (configuredCommand, configuredArgs)
        }

        if let envCommand = ProcessInfo.processInfo.environment["INLINEAI_HWPX_MCP_COMMAND"],
           !envCommand.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let envArgs = parseArguments(ProcessInfo.processInfo.environment["INLINEAI_HWPX_MCP_ARGS"] ?? "")
            return (envCommand, envArgs)
        }

        if let entrypoint = autodetectedServerEntrypoint() {
            return ("node", [entrypoint])
        }

        return ("hwpx-mcp", [])
    }

    private func parseArguments(_ raw: String) -> [String] {
        raw
            .split(whereSeparator: \.isWhitespace)
            .map(String.init)
    }

    private func requestTimeoutSeconds() -> Double {
        let key = SettingsStorageKey.hwpxMCPRequestTimeoutSeconds.rawValue
        let stored = UserDefaults.standard.object(forKey: key) as? Double
        if let stored, stored >= 1, stored <= 120 {
            return stored
        }
        return 10
    }

    private func resolveExecutablePath(command: String) -> String? {
        if command.contains("/") {
            return FileManager.default.isExecutableFile(atPath: command) ? command : nil
        }

        let path = ProcessInfo.processInfo.environment["PATH"] ?? ""
        for directory in path.split(separator: ":") {
            let candidate = String(directory) + "/" + command
            if FileManager.default.isExecutableFile(atPath: candidate) {
                return candidate
            }
        }
        return nil
    }

    private func autodetectedServerEntrypoint() -> String? {
        let home = NSHomeDirectory()
        let candidates = [
            "\(home)/Development/hwpx-mcp/mcp-server/dist/index.js",
            "\(home)/Development/hwpx-mcp/out/mcp-server.js",
            "\(home)/Development/hwpx-mcp-table-editing/mcp-server/dist/index.js",
            "\(home)/Development/hwpx-mcp-table-editing/out/mcp-server.js",
        ]

        for candidate in candidates where FileManager.default.fileExists(atPath: candidate) {
            return candidate
        }
        return nil
    }
}
