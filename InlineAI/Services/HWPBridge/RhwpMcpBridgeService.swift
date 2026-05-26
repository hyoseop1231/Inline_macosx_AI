@preconcurrency import Foundation
import OSLog

// @MX:NOTE: RhwpMcpBridgeService bridges InlineAI with rhwp-mcp (Rust+WASM HWP/HWPX engine, JSON-RPC 2.0 over stdio).
// Parallel to HWPXMCPBridgeService (legacy hwpx-mcp path). Introduced in Stage 1+2 of RHWP_INTEGRATION_PLAN.md.
// @MX:REASON: HWPX#196 blocks .hwpx re-save via hwpx-mcp; rhwp-mcp (15 tools) covers .hwp editing end-to-end.

enum RhwpMcpBridgeError: LocalizedError, Sendable {
    case commandNotFound(String)
    case processStartFailed(String)
    case invalidResponseFormat
    case requestTimedOut(seconds: Double)
    case rpcError(code: Int, message: String)
    case toolError(toolName: String, message: String)
    case writeFailed
    case missingDocumentPath(windowTitle: String)
    case undoStackEmpty

    var errorDescription: String? {
        switch self {
        case .commandNotFound(let command):
            return "rhwp-mcp 실행 파일을 찾지 못했습니다: \(command)"
        case .processStartFailed(let message):
            return "rhwp-mcp 프로세스 시작 실패: \(message)"
        case .invalidResponseFormat:
            return "rhwp-mcp 응답 형식이 올바르지 않습니다"
        case .requestTimedOut(let seconds):
            return "rhwp-mcp 요청이 \(seconds)초 내 응답하지 않았습니다"
        case .rpcError(_, let message):
            return "rhwp-mcp RPC 오류: \(message)"
        case .toolError(let toolName, let message):
            return "rhwp-mcp 도구 '\(toolName)' 실패: \(message)"
        case .writeFailed:
            return "rhwp-mcp stdin 쓰기 실패"
        case .missingDocumentPath(let windowTitle):
            return "윈도우 제목에서 대상 문서 경로를 해석하지 못했습니다: \(windowTitle)"
        case .undoStackEmpty:
            return "되돌릴 변경사항이 없습니다"
        }
    }
}

actor RhwpMcpBridgeService: HWPXDirectEditing {
    private static let logger = Logger(subsystem: "com.hyoseopkim.inline-ai", category: "RhwpMcpBridge")
    private static let maxUndoDepth = 10

    private struct PendingRequest {
        let continuation: CheckedContinuation<Data, Error>
        let timeoutTask: Task<Void, Never>
    }

    private struct UndoSnapshot {
        let path: String
        let data: Data
    }

    private struct RhwpParagraphSummary {
        let section: Int
        let paraIdx: Int
        let length: Int
        let textPreview: String
    }

    private struct RhwpTableSummary {
        let section: Int
        let paraIdx: Int
        let controlIdx: Int
        let rows: Int
        let cols: Int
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
    private var undoStack: [UndoSnapshot] = []

    init() {}

    // MARK: - HWPXDirectEditing

    func replaceSelection(originalText: String, with transformedText: String, context: AppContext) async -> Bool {
        // Phase C 편평화: rhwp_apply_edit (상위 의미 tool) 에 위임. Planner 는 TS 포팅본이 정본.
        let reference = HWPDocumentSelectionReference(selectedText: originalText)
        return await callApplyEdit(
            intent: .replaceSelection,
            reference: reference,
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
        // Phase C 편평화: 5-case switch 제거, rhwp_apply_edit 단일 tool 호출로 위임.
        return await callApplyEdit(intent: intent, reference: reference, text: text, context: context)
    }

    /// rhwp_apply_edit tool 로 상위 의미 편집을 위임하는 공용 경로.
    /// Swift 에서 intent 분기 로직을 내장하지 않고 planner 책임을 TS 포팅본에 일임한다.
    private func callApplyEdit(
        intent: HWPDocumentEditIntent,
        reference: HWPDocumentSelectionReference,
        text: String?,
        context: AppContext
    ) async -> Bool {
        do {
            let path = try resolveTargetDocumentPath(for: context)
            try captureSnapshotIfPossible(path: path)
            try await ensureInitialized()
            try await refreshToolCatalogIfNeeded()

            var args: [String: Any] = [
                "path": path,
                "intent": intent.rawValue,
                "reference": buildReferenceDict(reference),
                "save": true,
            ]
            if let text { args["text"] = text }

            let timeout = min(max(requestTimeoutSeconds() * 3, 30), 90)
            let result = try await callTool(named: "rhwp_apply_edit", arguments: args, timeout: timeout)
            let payload = try extractToolPayload(from: result)

            let applied = (payload["applied"] as? Bool) ?? false
            if !applied {
                let message = (payload["message"] as? String) ?? "rhwp_apply_edit 가 적용되지 않았습니다"
                lastError = message
                return false
            }

            if (payload["degradedAppend"] as? Bool) == true {
                Self.logger.notice("rhwp_apply_edit: appendToSection 이 rhwp WASM 한계로 degrade 됨")
            }
            return true
        } catch {
            recordError(error)
            return false
        }
    }

    private func buildReferenceDict(_ reference: HWPDocumentSelectionReference) -> [String: Any] {
        var dict: [String: Any] = [:]
        if let id = reference.preferredBlockID { dict["preferredBlockId"] = id }
        if let anchor = reference.anchor {
            var a: [String: Any] = [:]
            if let s = anchor.sectionIndex { a["section"] = s }
            if let p = anchor.paragraphIndex { a["paraIdx"] = p }
            if !a.isEmpty { dict["anchor"] = a }
        }
        if let selected = reference.selectedText { dict["selectedText"] = selected }
        if let first = reference.preferredSectionPath.first, let section = Int(first) {
            dict["preferredSection"] = section
        }
        return dict
    }

    func undoLastEdit() async -> Bool {
        guard let snapshot = undoStack.popLast() else {
            lastError = RhwpMcpBridgeError.undoStackEmpty.errorDescription
            return false
        }
        do {
            try snapshot.data.write(to: URL(fileURLWithPath: snapshot.path), options: .atomic)
            Self.logger.info("Undo 적용 완료: \(snapshot.path, privacy: .public)")
            return true
        } catch {
            lastError = "Undo 실패: \(error.localizedDescription)"
            // 복원 실패 시 snapshot 을 되돌려 놓는다
            undoStack.append(snapshot)
            return false
        }
    }

    func scanDocument(context: AppContext, options: HWPDocumentScanOptions) async -> HWPDocumentSnapshot? {
        do {
            let path = try resolveTargetDocumentPath(for: context)
            let docId = try await openDocument(path: path)

            let limit = options.maxBlocks ?? 400
            let paragraphs = try await listParagraphs(docId: docId, section: nil, limit: limit)

            var blocks: [HWPDocumentBlock] = []
            blocks.reserveCapacity(paragraphs.count)
            var order = 0

            for para in paragraphs {
                let trimmed = para.textPreview.trimmingCharacters(in: .whitespacesAndNewlines)
                if !options.includeEmptyBlocks && trimmed.isEmpty {
                    continue
                }
                let anchor = HWPDocumentAnchor(
                    sectionIndex: para.section,
                    paragraphIndex: para.paraIdx,
                    runIndex: nil,
                    blockIndex: order
                )
                let block = HWPDocumentBlock(
                    id: "rhwp-p-\(para.section)-\(para.paraIdx)",
                    kind: .paragraph,
                    text: para.textPreview,
                    headingPath: [],
                    anchor: anchor,
                    parentID: nil,
                    order: order,
                    metadata: ["length": String(para.length)]
                )
                blocks.append(block)
                order += 1
            }

            if options.includeTables {
                let tables = (try? await listTables(docId: docId, section: nil)) ?? []
                for table in tables {
                    let anchor = HWPDocumentAnchor(
                        sectionIndex: table.section,
                        paragraphIndex: table.paraIdx,
                        runIndex: nil,
                        blockIndex: order
                    )
                    let block = HWPDocumentBlock(
                        id: "rhwp-t-\(table.section)-\(table.paraIdx)-\(table.controlIdx)",
                        kind: .table,
                        text: "[table \(table.rows)x\(table.cols)]",
                        headingPath: [],
                        anchor: anchor,
                        parentID: nil,
                        order: order,
                        metadata: ["rows": String(table.rows), "cols": String(table.cols)]
                    )
                    blocks.append(block)
                    order += 1
                }
            }

            let title = (path as NSString).lastPathComponent
            return HWPDocumentSnapshot(
                documentPath: path,
                documentTitle: title,
                scannedAt: Date(),
                blocks: blocks
            )
        } catch {
            recordError(error)
            return nil
        }
    }

    func shutdown() async {
        cleanupProcess(reason: "shutdown requested")
    }

    func lastFailureMessage() async -> String? {
        lastError
    }

    // MARK: - rhwp-mcp Tool Wrappers

    private func openDocument(path: String) async throws -> String {
        try await ensureInitialized()
        try await refreshToolCatalogIfNeeded()
        let result = try await callTool(
            named: "rhwp_open_document",
            arguments: ["path": path],
            timeout: requestTimeoutSeconds()
        )
        let payload = try extractToolPayload(from: result)
        guard let docId = payload["docId"] as? String, !docId.isEmpty else {
            throw RhwpMcpBridgeError.invalidResponseFormat
        }
        return docId
    }

    private func saveDocument(docId: String, format: String = "auto", targetPath: String? = nil) async throws {
        var args: [String: Any] = ["docId": docId, "format": format]
        if let targetPath {
            args["targetPath"] = targetPath
        }
        _ = try await callTool(
            named: "rhwp_save_document",
            arguments: args,
            timeout: min(max(requestTimeoutSeconds() * 2, 15), 60)
        )
    }

    // @MX:NOTE: Phase C 편평화 후, 저수준 replaceText / insertParagraph 호출 경로는
    // 더 이상 Swift 쪽에 필요하지 않다. rhwp-mcp 의 rhwp_apply_edit 이 all=true 강제
    // 워크어라운드를 포함해 동일한 의미론을 수행한다 (TS 포팅본이 정본).

    private func listParagraphs(
        docId: String,
        section: Int?,
        limit: Int
    ) async throws -> [RhwpParagraphSummary] {
        var args: [String: Any] = ["docId": docId, "limit": max(1, min(limit, 1000))]
        if let section { args["section"] = section }
        let result = try await callTool(
            named: "rhwp_list_paragraphs",
            arguments: args,
            timeout: requestTimeoutSeconds()
        )
        let payload = try extractToolPayload(from: result)
        guard let entries = payload["paragraphs"] as? [[String: Any]] else { return [] }
        return entries.compactMap { entry in
            guard let section = intValue(entry["section"]),
                  let paraIdx = intValue(entry["paraIdx"]),
                  let length = intValue(entry["length"]),
                  let preview = entry["textPreview"] as? String else {
                return nil
            }
            return RhwpParagraphSummary(section: section, paraIdx: paraIdx, length: length, textPreview: preview)
        }
    }

    private func listTables(docId: String, section: Int?) async throws -> [RhwpTableSummary] {
        var args: [String: Any] = ["docId": docId]
        if let section { args["section"] = section }
        let result = try await callTool(
            named: "rhwp_list_tables",
            arguments: args,
            timeout: requestTimeoutSeconds()
        )
        let payload = try extractToolPayload(from: result)
        guard let entries = payload["tables"] as? [[String: Any]] else { return [] }
        return entries.compactMap { entry in
            guard let section = intValue(entry["section"]),
                  let paraIdx = intValue(entry["paraIdx"]),
                  let controlIdx = intValue(entry["controlIdx"]),
                  let rows = intValue(entry["rows"]),
                  let cols = intValue(entry["cols"]) else {
                return nil
            }
            return RhwpTableSummary(
                section: section,
                paraIdx: paraIdx,
                controlIdx: controlIdx,
                rows: rows,
                cols: cols
            )
        }
    }

    // MARK: - Helpers

    private func captureSnapshotIfPossible(path: String) throws {
        guard FileManager.default.fileExists(atPath: path) else { return }
        let data = try Data(contentsOf: URL(fileURLWithPath: path))
        undoStack.append(UndoSnapshot(path: path, data: data))
        if undoStack.count > Self.maxUndoDepth {
            undoStack.removeFirst(undoStack.count - Self.maxUndoDepth)
        }
    }

    private func recordError(_ error: Error) {
        let message = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        lastError = message
        Self.logger.error("rhwp-mcp 오류: \(message, privacy: .public)")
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
        Self.logger.info("rhwp-mcp bridge initialized")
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
            throw RhwpMcpBridgeError.commandNotFound(command)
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
            throw RhwpMcpBridgeError.processStartFailed(error.localizedDescription)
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
            Self.logger.debug("rhwp-mcp stderr: \(line, privacy: .public)")
        }

        Self.logger.info("Started rhwp-mcp process: \(command, privacy: .public) \(arguments.joined(separator: " "), privacy: .public)")
    }

    private func handleTermination(status: Int32) {
        let message = "rhwp-mcp process terminated (\(status))"
        lastError = message
        cleanupProcess(reason: message)
    }

    private func cleanupProcess(reason: String) {
        rejectAllPending(with: RhwpMcpBridgeError.processStartFailed(reason))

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
            throw RhwpMcpBridgeError.invalidResponseFormat
        }

        let tools = dictionary["tools"] as? [Any] ?? []
        let names = tools.compactMap { ($0 as? [String: Any])?["name"] as? String }
        availableToolNames = Set(names)
        Self.logger.info("rhwp-mcp 발견된 도구: \(names.count, privacy: .public)")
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
            throw RhwpMcpBridgeError.invalidResponseFormat
        }

        if let isError = dictionary["isError"] as? Bool, isError {
            let message = extractToolErrorMessage(from: dictionary) ?? "Unknown tool error"
            throw RhwpMcpBridgeError.toolError(toolName: toolName, message: message)
        }

        return dictionary
    }

    private func sendRequest(
        method: String,
        params: [String: Any],
        timeoutSeconds: Double
    ) async throws -> Data {
        try ensureProcessRunning()

        let requestID = nextRequestID
        nextRequestID += 1

        let payload: [String: Any] = [
            "jsonrpc": "2.0",
            "id": requestID,
            "method": method,
            "params": params,
        ]

        guard let stdinHandle else { throw RhwpMcpBridgeError.writeFailed }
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
                continuation.resume(throwing: RhwpMcpBridgeError.writeFailed)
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

        guard let stdinHandle else { throw RhwpMcpBridgeError.writeFailed }
        let serialized = try JSONSerialization.data(withJSONObject: payload)

        do {
            try stdinHandle.write(contentsOf: serialized)
            try stdinHandle.write(contentsOf: Data([0x0A]))
        } catch {
            throw RhwpMcpBridgeError.writeFailed
        }
    }

    private func timeoutRequest(id: Int, seconds: Double) {
        guard let pending = pendingRequests.removeValue(forKey: id) else { return }
        pending.timeoutTask.cancel()
        pending.continuation.resume(throwing: RhwpMcpBridgeError.requestTimedOut(seconds: seconds))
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
            Self.logger.debug("Skipping non-JSON rhwp-mcp line: \(line, privacy: .public)")
            return
        }

        guard let id = parseResponseID(dictionary["id"]),
              let pending = pendingRequests.removeValue(forKey: id) else {
            return
        }

        pending.timeoutTask.cancel()

        if let errorPayload = dictionary["error"] as? [String: Any] {
            let code = (errorPayload["code"] as? NSNumber)?.intValue ?? -1
            let message = errorPayload["message"] as? String ?? "Unknown rhwp-mcp error"
            pending.continuation.resume(throwing: RhwpMcpBridgeError.rpcError(code: code, message: message))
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

    private func intValue(_ any: Any?) -> Int? {
        if let value = any as? Int { return value }
        if let value = any as? NSNumber { return value.intValue }
        if let value = any as? Double { return Int(value) }
        if let value = any as? String { return Int(value) }
        return nil
    }

    // MARK: - Document Path Resolution

    private func resolveTargetDocumentPath(for context: AppContext) throws -> String {
        if let hinted = UserDefaults.standard.string(forKey: "rhwpMCPDocumentPathHint")?
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !hinted.isEmpty,
           FileManager.default.fileExists(atPath: hinted) {
            return hinted
        }

        if let hwpxHinted = UserDefaults.standard.string(forKey: "hwpxMCPDocumentPathHint")?
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !hwpxHinted.isEmpty,
           FileManager.default.fileExists(atPath: hwpxHinted) {
            return hwpxHinted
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

        throw RhwpMcpBridgeError.missingDocumentPath(windowTitle: context.windowTitle ?? "unknown")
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
        let key = "rhwpMCPDocumentSearchRoots"
        let configured = UserDefaults.standard.string(forKey: key)
            ?? UserDefaults.standard.string(forKey: "hwpxMCPDocumentSearchRoots")
            ?? ""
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
            let keyPath = standardized.path
            if seen.contains(keyPath) { continue }
            seen.insert(keyPath)
            deduped.append(standardized)
        }

        return deduped
    }

    // MARK: - Configuration

    private func resolveCommandAndArguments() -> (command: String, arguments: [String]) {
        let configuredCommand = (UserDefaults.standard.string(forKey: "rhwpMCPCommand") ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let configuredArgs = parseArguments(
            UserDefaults.standard.string(forKey: "rhwpMCPArguments") ?? ""
        )

        if !configuredCommand.isEmpty {
            return (configuredCommand, configuredArgs)
        }

        if let envCommand = ProcessInfo.processInfo.environment["INLINEAI_RHWP_MCP_COMMAND"],
           !envCommand.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let envArgs = parseArguments(ProcessInfo.processInfo.environment["INLINEAI_RHWP_MCP_ARGS"] ?? "")
            return (envCommand, envArgs)
        }

        if let entrypoint = autodetectedServerEntrypoint() {
            return ("node", [entrypoint])
        }

        return ("rhwp-mcp", [])
    }

    private func parseArguments(_ raw: String) -> [String] {
        raw
            .split(whereSeparator: \.isWhitespace)
            .map(String.init)
    }

    private func requestTimeoutSeconds() -> Double {
        let key = "rhwpMCPRequestTimeoutSeconds"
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
            "\(home)/Development/rhwp-mcp/dist/server.js",
            "/Volumes/data_Ssd/Development/rhwp-mcp/dist/server.js",
            "/Volumes/DATA_SSD/Development/rhwp-mcp/dist/server.js",
        ]

        for candidate in candidates where FileManager.default.fileExists(atPath: candidate) {
            return candidate
        }
        return nil
    }
}
