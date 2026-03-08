import AppKit

@MainActor
final class ReferenceLibraryWindowController: NSWindowController, NSWindowDelegate {
    private let viewModel: ReferenceLibraryViewModel

    init(
        referenceVaultService: any ReferenceVaultProviding,
        documentImportService: any ReferenceDocumentImporting,
        pendingReferenceHandoffService: any PendingReferenceHandoffProviding
    ) {
        let viewModel = ReferenceLibraryViewModel(
            referenceVaultService: referenceVaultService,
            documentImportService: documentImportService,
            pendingReferenceHandoffService: pendingReferenceHandoffService
        )
        self.viewModel = viewModel

        let window = ReferenceLibraryWindow(viewModel: viewModel)
        super.init(window: window)
        window.delegate = self
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func showReferenceLibrary() {
        guard let window = window else { return }
        viewModel.reload()
        window.makeKeyAndOrderFront(nil)
        NSApplication.shared.activate(ignoringOtherApps: true)
    }
}
