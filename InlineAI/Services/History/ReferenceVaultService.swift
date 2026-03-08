import Foundation

protocol ReferenceVaultProviding: Sendable {
    func upsertInferredDocument(
        title: String,
        sourceApp: AppContext,
        sectionPath: [String],
        filePathHint: String?
    ) async -> ReferenceDocument
    func getAllDocuments(limit: Int) async -> [ReferenceDocument]
    func getRecentDocuments(limit: Int) async -> [ReferenceDocument]
    func getPinnedDocuments() async -> [ReferenceDocument]
    func resolveDocuments(
        matching bindings: [ReferenceFocusPreset.ReferenceBinding],
        limit: Int
    ) async -> [ReferenceDocument]
    func setPinned(_ pinned: Bool, for documentID: UUID) async
    func upsertImportedDocument(
        title: String,
        fileURL: URL,
        excerpt: String,
        chunks: [ReferenceChunk]
    ) async -> ReferenceDocument
}

actor ReferenceVaultService: ReferenceVaultProviding {
    private static let maxDocuments = 40

    private let storageURL: URL?
    private let fileManager: FileManager
    private let persistenceEnabled: Bool
    private let chunkingService: any ReferenceChunking
    private var documents: [ReferenceDocument]

    init(
        storageURL: URL? = nil,
        fileManager: FileManager = .default,
        chunkingService: any ReferenceChunking = ReferenceChunkingService(),
        persistenceEnabled: Bool = true
    ) {
        self.fileManager = fileManager
        self.chunkingService = chunkingService
        self.persistenceEnabled = persistenceEnabled
        self.storageURL = persistenceEnabled ? (storageURL ?? Self.defaultStorageURL(fileManager: fileManager)) : nil
        self.documents = Self.loadDocuments(from: self.storageURL, fileManager: fileManager)
    }

    func upsertInferredDocument(
        title: String,
        sourceApp: AppContext,
        sectionPath: [String],
        filePathHint: String?
    ) async -> ReferenceDocument {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let effectiveTitle = trimmedTitle.isEmpty ? (sourceApp.windowTitle ?? "Untitled Document") : trimmedTitle
        let normalizedWindowTitle = sourceApp.windowTitle?.trimmingCharacters(in: .whitespacesAndNewlines)
        let kind: ReferenceDocument.Kind = sourceApp.isLikelyHWPDocumentContext ? .activeDocument : .windowContext

        if let existingIndex = documents.firstIndex(where: {
            $0.displayTitle.caseInsensitiveCompare(effectiveTitle) == .orderedSame &&
            $0.sourceAppBundleID == sourceApp.bundleID
        }) {
            documents[existingIndex].windowTitle = normalizedWindowTitle
            documents[existingIndex].sectionPath = sectionPath
            documents[existingIndex].filePathHint = filePathHint ?? documents[existingIndex].filePathHint
            documents[existingIndex].chunks = documents[existingIndex].chunks.isEmpty
                ? chunkingService.makeChunks(
                    from: effectiveTitle,
                    title: effectiveTitle,
                    preferredSectionPath: sectionPath,
                    maxChunkLength: 220
                )
                : documents[existingIndex].chunks
            documents[existingIndex].lastUsedAt = Date()
            let updated = documents[existingIndex]
            persist()
            return updated
        }

        let document = ReferenceDocument(
            title: effectiveTitle,
            sourceAppBundleID: sourceApp.bundleID,
            windowTitle: normalizedWindowTitle,
            kind: kind,
            sectionPath: sectionPath,
            filePathHint: filePathHint,
            chunks: chunkingService.makeChunks(
                from: effectiveTitle,
                title: effectiveTitle,
                preferredSectionPath: sectionPath,
                maxChunkLength: 220
            )
        )
        documents.append(document)
        trimToCapacity()
        persist()
        return document
    }

    func getAllDocuments(limit: Int) async -> [ReferenceDocument] {
        documents
            .sorted(by: Self.sortOrder)
            .prefix(max(limit, 0))
            .map { $0 }
    }

    func getRecentDocuments(limit: Int = 5) async -> [ReferenceDocument] {
        documents
            .sorted(by: Self.sortOrder)
            .prefix(max(limit, 0))
            .map { $0 }
    }

    func getPinnedDocuments() async -> [ReferenceDocument] {
        documents
            .filter(\.isPinned)
            .sorted(by: Self.sortOrder)
    }

    func resolveDocuments(
        matching bindings: [ReferenceFocusPreset.ReferenceBinding],
        limit: Int
    ) async -> [ReferenceDocument] {
        guard limit > 0, !bindings.isEmpty else { return [] }

        var resolved: [ReferenceDocument] = []
        let now = Date()
        for binding in bindings {
            guard let index = documents.firstIndex(where: {
                let candidate = $0
                return !resolved.contains(where: { $0.id == candidate.id }) && binding.matches(candidate)
            }) else {
                continue
            }
            documents[index].lastUsedAt = now
            resolved.append(documents[index])
            if resolved.count >= limit {
                break
            }
        }

        if !resolved.isEmpty {
            persist()
        }
        return resolved
    }

    func setPinned(_ pinned: Bool, for documentID: UUID) async {
        guard let index = documents.firstIndex(where: { $0.id == documentID }) else { return }
        documents[index].isPinned = pinned
        documents[index].lastUsedAt = Date()
        persist()
    }

    func upsertImportedDocument(
        title: String,
        fileURL: URL,
        excerpt: String,
        chunks: [ReferenceChunk]
    ) async -> ReferenceDocument {
        let effectiveChunks = chunks.isEmpty
            ? chunkingService.makeChunks(
                from: excerpt,
                title: title,
                preferredSectionPath: [],
                maxChunkLength: 420
            )
            : chunks
        if let existingIndex = documents.firstIndex(where: {
            $0.filePathHint == fileURL.path
        }) {
            documents[existingIndex].title = title
            documents[existingIndex].excerpt = excerpt
            documents[existingIndex].sourceFileExtension = fileURL.pathExtension.lowercased()
            documents[existingIndex].kind = .importedFile
            documents[existingIndex].chunks = effectiveChunks
            documents[existingIndex].lastUsedAt = Date()
            let updated = documents[existingIndex]
            persist()
            return updated
        }

        let document = ReferenceDocument(
            title: title,
            sourceAppBundleID: "local.import",
            kind: .importedFile,
            filePathHint: fileURL.path,
            sourceFileExtension: fileURL.pathExtension.lowercased(),
            excerpt: excerpt,
            chunks: effectiveChunks
        )
        documents.append(document)
        trimToCapacity()
        persist()
        return document
    }

    private func trimToCapacity() {
        guard documents.count > Self.maxDocuments else { return }

        let pinned = documents.filter(\.isPinned)
        let recent = documents
            .filter { !$0.isPinned }
            .sorted(by: Self.sortOrder)
            .prefix(max(Self.maxDocuments - pinned.count, 0))

        documents = pinned + recent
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
            let data = try encoder.encode(documents)
            try data.write(to: storageURL, options: [.atomic])
        } catch {
            assertionFailure("Failed to persist reference vault: \(error)")
        }
    }

    private static func defaultStorageURL(fileManager: FileManager) -> URL {
        let baseURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        return baseURL
            .appendingPathComponent("InlineAI", isDirectory: true)
            .appendingPathComponent("reference-vault.json", isDirectory: false)
    }

    private static func loadDocuments(from url: URL?, fileManager: FileManager) -> [ReferenceDocument] {
        guard let url, fileManager.fileExists(atPath: url.path) else {
            return []
        }

        do {
            let data = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            return try decoder.decode([ReferenceDocument].self, from: data)
        } catch {
            return []
        }
    }

    private static func sortOrder(lhs: ReferenceDocument, rhs: ReferenceDocument) -> Bool {
        if lhs.isPinned != rhs.isPinned {
            return lhs.isPinned && !rhs.isPinned
        }
        return lhs.lastUsedAt > rhs.lastUsedAt
    }
}
