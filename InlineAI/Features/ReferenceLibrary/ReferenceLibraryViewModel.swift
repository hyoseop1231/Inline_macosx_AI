import AppKit
import Foundation
import Observation

@MainActor
@Observable
final class ReferenceLibraryViewModel {
    typealias HandleCopyAction = @MainActor (String) -> Void

    enum PresetSortOrder: String, CaseIterable, Identifiable {
        case recent
        case alphabetical
        case referenceCount

        var id: String { rawValue }

        var displayName: String {
            switch self {
            case .recent:
                return "Recent"
            case .alphabetical:
                return "A-Z"
            case .referenceCount:
                return "Ref Count"
            }
        }
    }

    struct RowModel: Identifiable, Equatable {
        let id: UUID
        let title: String
        let subtitle: String
        let handle: String
        let kindLabel: String
        let isPinned: Bool
        let lastUsedLabel: String
        let sourcePath: String?
        fileprivate let document: ReferenceDocument
    }

    private let referenceVaultService: any ReferenceVaultProviding
    private let documentImportService: any ReferenceDocumentImporting
    private let pendingReferenceHandoffService: any PendingReferenceHandoffProviding
    private let copyHandleAction: HandleCopyAction
    private let userDefaults: UserDefaults
    private let relativeDateFormatter: RelativeDateTimeFormatter

    var isLoading: Bool = false
    var isImporting: Bool = false
    var pinnedRows: [RowModel] = []
    var importedRows: [RowModel] = []
    var recentRows: [RowModel] = []
    var selectedReferenceIDs: Set<UUID> = []
    var draftFocusQuery: String = ""
    var draftPresetName: String = ""
    var presetSearchText: String = ""
    var presetSortOrder: PresetSortOrder = .recent
    var savedReferenceFocusPresets: [ReferenceFocusPreset]
    var actionMessage: String?

    init(
        referenceVaultService: any ReferenceVaultProviding,
        documentImportService: any ReferenceDocumentImporting = DocumentImportService(),
        pendingReferenceHandoffService: any PendingReferenceHandoffProviding = PendingReferenceHandoffService(),
        copyHandleAction: @escaping HandleCopyAction = { handle in
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(handle, forType: .string)
        },
        userDefaults: UserDefaults = .standard,
        relativeDateFormatter: RelativeDateTimeFormatter = {
            let formatter = RelativeDateTimeFormatter()
            formatter.unitsStyle = .short
            return formatter
        }()
    ) {
        self.referenceVaultService = referenceVaultService
        self.documentImportService = documentImportService
        self.pendingReferenceHandoffService = pendingReferenceHandoffService
        self.copyHandleAction = copyHandleAction
        self.userDefaults = userDefaults
        self.relativeDateFormatter = relativeDateFormatter
        self.savedReferenceFocusPresets = ReferenceFocusPresetStore.load(from: userDefaults)
    }

    var hasDocuments: Bool {
        !pinnedRows.isEmpty || !importedRows.isEmpty || !recentRows.isEmpty
    }

    var selectedRows: [RowModel] {
        allRows.filter { selectedReferenceIDs.contains($0.id) }
    }

    var canPreparePopup: Bool {
        !selectedRows.isEmpty
    }

    var canSavePreset: Bool {
        !selectedRows.isEmpty &&
        !draftPresetName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var filteredSavedReferenceFocusPresets: [ReferenceFocusPreset] {
        let trimmedSearch = presetSearchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let filtered = savedReferenceFocusPresets.filter { preset in
            guard !trimmedSearch.isEmpty else { return true }
            let haystacks = [
                preset.name.lowercased(),
                preset.query.lowercased(),
                preset.references.map(\.handle).joined(separator: " ").lowercased()
            ]
            return haystacks.contains { $0.contains(trimmedSearch) }
        }

        switch presetSortOrder {
        case .recent:
            return filtered.sorted { $0.createdAt > $1.createdAt }
        case .alphabetical:
            return filtered.sorted {
                $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }
        case .referenceCount:
            return filtered.sorted {
                if $0.references.count == $1.references.count {
                    return $0.createdAt > $1.createdAt
                }
                return $0.references.count > $1.references.count
            }
        }
    }

    func reload() {
        isLoading = true

        Task {
            await reloadDocuments()
            reloadSavedPresets()
            isLoading = false
        }
    }

    func importReferenceDocument() {
        guard !isImporting else { return }
        actionMessage = nil
        isImporting = true

        Task {
            guard let fileURL = documentImportService.pickDocumentURL() else {
                isImporting = false
                return
            }

            do {
                let imported = try await documentImportService.importDocument(at: fileURL)
                _ = await referenceVaultService.upsertImportedDocument(
                    title: imported.title,
                    fileURL: imported.fileURL,
                    excerpt: imported.extractedText,
                    chunks: imported.chunks
                )
                actionMessage = "Imported \(imported.title)"
                await reloadDocuments()
            } catch {
                actionMessage = error.localizedDescription
            }

            isImporting = false
        }
    }

    func togglePinned(_ rowID: UUID) {
        guard let row = row(for: rowID) else { return }
        isLoading = true

        Task {
            await referenceVaultService.setPinned(!row.isPinned, for: rowID)
            actionMessage = row.isPinned ? "Removed pin from \(row.title)" : "Pinned \(row.title)"
            await reloadDocuments()
            isLoading = false
        }
    }

    func copyHandle(_ rowID: UUID) {
        guard let row = row(for: rowID) else { return }
        copyHandleAction(row.handle)
        actionMessage = "Copied \(row.handle)"
    }

    func toggleSelection(_ rowID: UUID) {
        if selectedReferenceIDs.contains(rowID) {
            selectedReferenceIDs.remove(rowID)
        } else {
            selectedReferenceIDs.insert(rowID)
        }
    }

    func isSelected(_ rowID: UUID) -> Bool {
        selectedReferenceIDs.contains(rowID)
    }

    func preparePopupHandoff() {
        let bindings = selectedRows.prefix(3).map {
            ReferenceFocusPreset.ReferenceBinding(reference: $0.document, handle: String($0.handle.dropFirst()))
        }
        guard !bindings.isEmpty else { return }

        let handoff = PendingReferenceHandoff(
            references: bindings,
            focusQuery: draftFocusQuery,
            presetName: draftPresetName,
            taskMode: .referenceAwareRewrite
        )

        Task {
            await pendingReferenceHandoffService.set(handoff)
        }
        actionMessage = "Prepared \(bindings.count) references for the next popup"
    }

    func saveSelectedAsPreset() {
        let bindings = selectedRows.prefix(3).map {
            ReferenceFocusPreset.ReferenceBinding(reference: $0.document, handle: String($0.handle.dropFirst()))
        }
        guard !bindings.isEmpty else { return }

        _ = ReferenceFocusPresetStore.upsert(
            name: draftPresetName,
            query: draftFocusQuery,
            references: bindings,
            into: userDefaults
        )
        actionMessage = "Saved preset \(draftPresetName.trimmingCharacters(in: .whitespacesAndNewlines))"
        draftPresetName = ""
        reloadSavedPresets()
    }

    func applySavedPresetToDraft(_ presetID: UUID) {
        guard let preset = savedReferenceFocusPresets.first(where: { $0.id == presetID }) else { return }
        draftFocusQuery = preset.query
        draftPresetName = preset.name
        syncSelection(with: preset.references)
        actionMessage = "Loaded preset \(preset.name)"
    }

    func queueSavedPresetForPopup(_ presetID: UUID) {
        guard let preset = savedReferenceFocusPresets.first(where: { $0.id == presetID }) else { return }
        let handoff = PendingReferenceHandoff(
            references: preset.references,
            focusQuery: preset.query,
            presetName: preset.name,
            taskMode: .referenceAwareRewrite
        )

        Task {
            await pendingReferenceHandoffService.set(handoff)
        }
        actionMessage = "Prepared preset \(preset.name) for the next popup"
    }

    func deleteSavedPreset(_ presetID: UUID) {
        savedReferenceFocusPresets.removeAll { $0.id == presetID }
        ReferenceFocusPresetStore.save(savedReferenceFocusPresets, to: userDefaults)
        actionMessage = "Deleted preset"
    }

    private func row(for id: UUID) -> RowModel? {
        pinnedRows.first(where: { $0.id == id }) ??
        importedRows.first(where: { $0.id == id }) ??
        recentRows.first(where: { $0.id == id })
    }

    private var allRows: [RowModel] {
        pinnedRows + importedRows + recentRows
    }

    private func reloadDocuments() async {
        let documents = await referenceVaultService.getAllDocuments(limit: 40)
        let rows = documents.map(makeRowModel(from:))

        pinnedRows = rows.filter(\.isPinned)
        importedRows = rows.filter { !$0.isPinned && $0.document.kind == .importedFile }
        recentRows = rows.filter { !$0.isPinned && $0.document.kind != .importedFile }
        let validIDs = Set(rows.map(\.id))
        selectedReferenceIDs = selectedReferenceIDs.intersection(validIDs)
    }

    private func reloadSavedPresets() {
        savedReferenceFocusPresets = ReferenceFocusPresetStore.load(from: userDefaults)
    }

    private func syncSelection(with bindings: [ReferenceFocusPreset.ReferenceBinding]) {
        let matchedIDs = allRows.compactMap { row -> UUID? in
            bindings.contains(where: { $0.matches(row.document) || $0.handle == String(row.handle.dropFirst()) })
                ? row.id
                : nil
        }
        selectedReferenceIDs = Set(matchedIDs)
    }

    private func makeRowModel(from document: ReferenceDocument) -> RowModel {
        let subtitleParts: [String] = [
            document.sectionPath.isEmpty ? nil : document.sectionPath.joined(separator: " / "),
            document.windowTitle
        ].compactMap { part in
            guard let part else { return nil }
            let trimmed = part.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }

        return RowModel(
            id: document.id,
            title: document.displayTitle,
            subtitle: subtitleParts.isEmpty ? document.sourceAppBundleID : subtitleParts.joined(separator: " • "),
            handle: "@\(referenceHandle(for: document))",
            kindLabel: kindLabel(for: document.kind),
            isPinned: document.isPinned,
            lastUsedLabel: relativeDateFormatter.localizedString(for: document.lastUsedAt, relativeTo: Date()),
            sourcePath: document.filePathHint,
            document: document
        )
    }

    private func kindLabel(for kind: ReferenceDocument.Kind) -> String {
        switch kind {
        case .activeDocument:
            return "Active"
        case .windowContext:
            return "Window"
        case .importedFile:
            return "Imported"
        }
    }

    private func referenceHandle(for document: ReferenceDocument) -> String {
        let base = document.displayTitle
            .replacingOccurrences(of: #"\.[A-Za-z0-9]+$"#, with: "", options: .regularExpression)
            .lowercased()
        let slug = base.replacingOccurrences(
            of: #"[^a-z0-9가-힣]+"#,
            with: "-",
            options: .regularExpression
        )
        let trimmed = slug.trimmingCharacters(in: CharacterSet(charactersIn: "-"))
        return trimmed.isEmpty ? "reference" : trimmed
    }
}
