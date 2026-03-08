import Foundation

protocol StructuredEditAuditProviding: Sendable {
    func add(_ record: StructuredEditAuditRecord) async
    func getRecent(limit: Int) async -> [StructuredEditAuditRecord]
    func clear() async
}

actor StructuredEditAuditService: StructuredEditAuditProviding {
    private static let maxSize = 20

    private let storageURL: URL?
    private let fileManager: FileManager
    private let persistenceEnabled: Bool
    private var records: [StructuredEditAuditRecord] = []

    init(
        storageURL: URL? = nil,
        fileManager: FileManager = .default,
        persistenceEnabled: Bool = true
    ) {
        self.fileManager = fileManager
        self.persistenceEnabled = persistenceEnabled
        self.storageURL = persistenceEnabled ? (storageURL ?? Self.defaultStorageURL(fileManager: fileManager)) : nil
        self.records = Self.trimmedRecords(Self.loadRecords(from: self.storageURL, fileManager: fileManager))
    }

    func add(_ record: StructuredEditAuditRecord) {
        if records.count >= Self.maxSize {
            records.removeFirst()
        }
        records.append(record)
        persist()
    }

    func getRecent(limit: Int = 5) -> [StructuredEditAuditRecord] {
        Array(records.suffix(max(limit, 0)).reversed())
    }

    func clear() {
        records = []
        persist()
    }

    private func persist() {
        guard persistenceEnabled, let storageURL else { return }

        do {
            try fileManager.createDirectory(
                at: storageURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(records)
            try data.write(to: storageURL, options: [.atomic])
        } catch {
            assertionFailure("Failed to persist structured edit audit trail: \(error)")
        }
    }

    private static func defaultStorageURL(fileManager: FileManager) -> URL {
        let baseURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        return baseURL
            .appendingPathComponent("InlineAI", isDirectory: true)
            .appendingPathComponent("structured-edit-audit.json", isDirectory: false)
    }

    private static func loadRecords(from url: URL?, fileManager: FileManager) -> [StructuredEditAuditRecord] {
        guard let url, fileManager.fileExists(atPath: url.path) else {
            return []
        }

        do {
            let data = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            return try decoder.decode([StructuredEditAuditRecord].self, from: data)
        } catch {
            return []
        }
    }

    private static func trimmedRecords(_ records: [StructuredEditAuditRecord]) -> [StructuredEditAuditRecord] {
        if records.count > maxSize {
            return Array(records.suffix(maxSize))
        }
        return records
    }
}
