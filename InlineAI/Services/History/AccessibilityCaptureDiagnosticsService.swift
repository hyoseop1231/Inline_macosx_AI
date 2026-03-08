import Foundation

protocol AccessibilityCaptureDiagnosticsProviding: Sendable {
    func record(_ diagnostic: AccessibilityCaptureDiagnostic) async
    func getRecent(limit: Int) async -> [AccessibilityCaptureDiagnostic]
    func exportJSONLines(limit: Int?) async throws -> String
    func logFileURL() async -> URL
    func clear() async
}

actor AccessibilityCaptureDiagnosticsService: AccessibilityCaptureDiagnosticsProviding {
    static let shared = AccessibilityCaptureDiagnosticsService()

    private let maxRecords: Int
    private let logFileURLValue: URL
    private let encoder: JSONEncoder
    private var diagnostics: [AccessibilityCaptureDiagnostic] = []

    init(
        maxRecords: Int = 20,
        logDirectoryURL: URL? = nil
    ) {
        self.maxRecords = max(1, maxRecords)
        let resolvedDirectoryURL = logDirectoryURL ?? Self.defaultLogDirectoryURL()
        self.logFileURLValue = resolvedDirectoryURL.appendingPathComponent("accessibility-captures.jsonl", isDirectory: false)
        self.encoder = JSONEncoder()
        self.encoder.dateEncodingStrategy = .iso8601
        try? FileManager.default.createDirectory(
            at: resolvedDirectoryURL,
            withIntermediateDirectories: true,
            attributes: nil
        )
        if !FileManager.default.fileExists(atPath: logFileURLValue.path) {
            _ = FileManager.default.createFile(atPath: logFileURLValue.path, contents: nil)
        }
    }

    func record(_ diagnostic: AccessibilityCaptureDiagnostic) async {
        diagnostics.append(diagnostic)
        if diagnostics.count > maxRecords {
            diagnostics.removeFirst(diagnostics.count - maxRecords)
        }
        appendToLogFile(diagnostic)
    }

    func getRecent(limit: Int) async -> [AccessibilityCaptureDiagnostic] {
        let resolvedLimit = max(1, limit)
        return Array(diagnostics.suffix(resolvedLimit)).reversed()
    }

    func exportJSONLines(limit: Int?) async throws -> String {
        if let limit {
            let resolvedLimit = max(1, limit)
            return try diagnostics
                .suffix(resolvedLimit)
                .map(encodedLine(for:))
                .joined(separator: "\n")
        }

        let data = try Data(contentsOf: logFileURLValue)
        return String(decoding: data, as: UTF8.self)
    }

    func logFileURL() async -> URL {
        logFileURLValue
    }

    func clear() async {
        diagnostics.removeAll()
        try? Data().write(to: logFileURLValue, options: .atomic)
    }

    private func appendToLogFile(_ diagnostic: AccessibilityCaptureDiagnostic) {
        guard let handle = try? FileHandle(forWritingTo: logFileURLValue) else { return }
        defer {
            try? handle.close()
        }

        do {
            try handle.seekToEnd()
            if let data = try encodedLine(for: diagnostic).appending("\n").data(using: .utf8) {
                try handle.write(contentsOf: data)
            }
        } catch {
            return
        }
    }

    private func encodedLine(for diagnostic: AccessibilityCaptureDiagnostic) throws -> String {
        let data = try encoder.encode(diagnostic.exportRecord)
        return String(decoding: data, as: UTF8.self)
    }

    private static func defaultLogDirectoryURL() -> URL {
        let baseURL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return baseURL
            .appendingPathComponent("InlineAI", isDirectory: true)
            .appendingPathComponent("Diagnostics", isDirectory: true)
    }
}
