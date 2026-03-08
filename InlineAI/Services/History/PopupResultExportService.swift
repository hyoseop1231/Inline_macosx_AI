import AppKit
import Foundation
import UniformTypeIdentifiers

protocol PopupResultExporting: Sendable {
    func export(
        text: String,
        suggestedFileName: String
    ) async throws -> URL?
}

@MainActor
final class PopupResultExportService: PopupResultExporting {
    func export(
        text: String,
        suggestedFileName: String
    ) async throws -> URL? {
        let panel = NSSavePanel()
        panel.canCreateDirectories = true
        panel.isExtensionHidden = false
        panel.nameFieldStringValue = suggestedFileName
        panel.allowedContentTypes = [
            .plainText,
            UTType(filenameExtension: "md") ?? .plainText
        ]

        guard panel.runModal() == .OK, let url = panel.url else {
            return nil
        }

        try text.write(to: url, atomically: true, encoding: .utf8)
        return url
    }
}
