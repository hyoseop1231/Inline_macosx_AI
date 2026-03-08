import Foundation

// [AUTO] @MX:ANCHOR: TransformationHistoryService is the central history storage actor
// @MX:REASON: 3+ callers expected: InlinePopupViewModel, AppDelegate (history menu), AppEnvironment
// @MX:SPEC: SPEC-INLINE-002

/// Protocol for transformation history storage
/// Enables dependency injection and testability
protocol TransformationHistoryProviding: Sendable {
    /// Add a transformation record to history
    func add(_ record: TransformationRecord) async

    /// Get all transformation records (oldest first)
    func getAll() async -> [TransformationRecord]

    /// Clear all transformation history
    func clear() async
}

/// Actor-based transformation history service
/// REQ-E-013: Stores last 5 transformation results
/// Uses actor isolation for thread-safe access from multiple callers
actor TransformationHistoryService: TransformationHistoryProviding {
    // [AUTO] @MX:NOTE: maxSize is 5 per REQ-E-013 AC-E013-2 -- last 5 entries shown in menu bar
    private static let maxSize = 5
    private let storageURL: URL?
    private let fileManager: FileManager
    private let persistenceEnabled: Bool
    private var records: [TransformationRecord] = []

    init(
        storageURL: URL? = nil,
        fileManager: FileManager = .default,
        persistenceEnabled: Bool = true
    ) {
        self.fileManager = fileManager
        self.persistenceEnabled = persistenceEnabled
        self.storageURL = persistenceEnabled ? (storageURL ?? Self.defaultStorageURL(fileManager: fileManager)) : nil
        self.records = Self.trimmedRecords(
            Self.loadRecords(from: self.storageURL, fileManager: fileManager)
        )
    }

    // MARK: - TransformationHistoryProviding

    /// Add a record, evicting the oldest if at capacity
    func add(_ record: TransformationRecord) {
        if records.count >= Self.maxSize {
            records.removeFirst()
        }
        records.append(record)
        persist()
    }

    /// Return all records in insertion order (oldest first)
    func getAll() -> [TransformationRecord] {
        records
    }

    /// Remove all records
    func clear() {
        records = []
        persist()
    }

    private func trimToCapacity() {
        records = Self.trimmedRecords(records)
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
            assertionFailure("Failed to persist transformation history: \(error)")
        }
    }

    private static func defaultStorageURL(fileManager: FileManager) -> URL {
        let baseURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        return baseURL
            .appendingPathComponent("InlineAI", isDirectory: true)
            .appendingPathComponent("transformation-history.json", isDirectory: false)
    }

    private static func loadRecords(from url: URL?, fileManager: FileManager) -> [TransformationRecord] {
        guard let url, fileManager.fileExists(atPath: url.path) else {
            return []
        }

        do {
            let data = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            return try decoder.decode([TransformationRecord].self, from: data)
        } catch {
            return []
        }
    }

    private static func trimmedRecords(_ records: [TransformationRecord]) -> [TransformationRecord] {
        if records.count > maxSize {
            return Array(records.suffix(maxSize))
        }
        return records
    }
}
