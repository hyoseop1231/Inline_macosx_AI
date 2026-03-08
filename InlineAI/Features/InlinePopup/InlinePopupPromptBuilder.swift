import Foundation

struct InlinePopupPromptBuilder: Sendable {
    struct Context: Sendable, Equatable {
        let preferredLanguageCode: String
        let activeDocumentTitle: String?
        let referenceFocusQuery: String
        let attachedReferences: [ReferenceDocument]
        let selectedReferenceChunkIDs: Set<UUID>
        let currentEditPreview: HWPDocumentEditPreview?
    }

    func requestTemplate(
        from template: PromptTemplate,
        preferredLanguageCode: String
    ) -> PromptTemplate {
        switch template {
        case .translateKoToEn:
            return .custom(
                "Translate the following text into natural, fluent \(preferredLanguageName(from: preferredLanguageCode)). " +
                "The source text is likely Korean. Output only the translated text without any explanation."
            )
        case .translateEnToKo:
            return .custom(
                "Translate the following text into natural, fluent \(preferredLanguageName(from: preferredLanguageCode)). " +
                "The source text is likely English. Output only the translated text without any explanation."
            )
        default:
            return template
        }
    }

    func requestTemplate(
        from template: PromptTemplate,
        intent: HWPDocumentEditIntent,
        sectionPath: [String],
        preferredLanguageCode: String
    ) -> PromptTemplate {
        guard intent != .replaceSelection else {
            return requestTemplate(from: template, preferredLanguageCode: preferredLanguageCode)
        }

        let placement = placementInstruction(for: intent)
        let sectionInstruction: String
        if sectionPath.isEmpty {
            sectionInstruction = ""
        } else {
            sectionInstruction = "The current section path is \(sectionPath.joined(separator: " > ")). "
        }

        switch template {
        case .rewrite:
            return .custom(
                "Write polished standalone text intended to be inserted \(placement). " +
                "Use the provided selection only as local context. Do not rewrite or repeat it verbatim. " +
                sectionInstruction +
                "Match tone, language, and document style. Output only the new text to insert."
            )
        case .summarize:
            return .custom(
                "Write a concise summary or lead-in paragraph intended to be inserted \(placement). " +
                "Use the provided selection only as context. Do not restate it verbatim. " +
                sectionInstruction +
                "Output only the new text to insert."
            )
        case .expand:
            return .custom(
                "Write additional supporting text intended to be inserted \(placement). " +
                "Use the provided selection as nearby context and continue naturally without duplication. " +
                sectionInstruction +
                "Output only the new text to insert."
            )
        default:
            return .custom(
                "Write natural standalone text intended to be inserted \(placement). " +
                "Use the provided selection only as local context. Avoid repeating it verbatim. " +
                sectionInstruction +
                "Output only the new text to insert."
            )
        }
    }

    func requestInputText(
        for selection: TextSelection,
        intent: HWPDocumentEditIntent,
        taskMode: TransformationTaskMode,
        context: Context
    ) -> String {
        var parts: [String] = []
        if let title = context.activeDocumentTitle {
            parts.append("Document Title: \(title)")
        }

        if !context.attachedReferences.isEmpty {
            parts.append("Reference Context:")
            let trimmedQuery = context.referenceFocusQuery.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmedQuery.isEmpty {
                parts.append("Reference Focus Query: \(context.referenceFocusQuery)")
            }
            for reference in context.attachedReferences.prefix(3) {
                let sectionDescription = reference.sectionPath.isEmpty
                    ? nil
                    : reference.sectionPath.joined(separator: " > ")
                let line = sectionDescription.map { "\(reference.displayTitle) [\($0)]" } ?? reference.displayTitle
                parts.append("- \(line)")
                for chunk in chunksForPrompt(from: reference, selectedReferenceChunkIDs: context.selectedReferenceChunkIDs) {
                    parts.append("Reference Chunk \(chunk.order + 1) (\(reference.displayTitle)):\n\(chunk.text)")
                }
            }
        }

        if taskMode.requiresReferenceContext {
            parts.append("Task Mode: Reference-aware rewrite. Respect the active document context and preserve terminology consistency.")
        } else {
            parts.append("Task Mode: \(taskMode.displayName)")
        }

        guard intent != .replaceSelection,
              let preview = context.currentEditPreview else {
            parts.append("Selected Text:\n\(selection.rawText)")
            return parts.joined(separator: "\n\n")
        }

        if !preview.sectionPath.isEmpty {
            parts.append("Section Path: \(preview.sectionPath.joined(separator: " > "))")
        }

        parts.append("Edit Intent: \(editIntentPromptLabel(intent))")

        if let previousText = preview.previousText,
           !previousText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            parts.append("Previous Paragraph:\n\(previousText)")
        }

        parts.append("Selected Text:\n\(selection.rawText)")
        parts.append("Anchor Paragraph:\n\(preview.anchorText)")

        if let nextText = preview.nextText,
           !nextText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            parts.append("Next Paragraph:\n\(nextText)")
        }

        return parts.joined(separator: "\n\n")
    }

    func preferredLanguageName(from code: String) -> String {
        switch code {
        case "ko":
            return "Korean"
        case "ja":
            return "Japanese"
        case "en":
            fallthrough
        default:
            return "English"
        }
    }

    private func placementInstruction(for intent: HWPDocumentEditIntent) -> String {
        switch intent {
        case .replaceSelection:
            return "in place of the selected text"
        case .insertBefore:
            return "immediately before the selected text"
        case .insertAfter:
            return "immediately after the selected text"
        case .appendToSection:
            return "at the end of the current section after the selected text"
        case .deleteSelection:
            return "in place of the selected text"
        }
    }

    private func editIntentPromptLabel(_ intent: HWPDocumentEditIntent) -> String {
        switch intent {
        case .replaceSelection:
            return "Replace Selection"
        case .insertBefore:
            return "Insert Before Selection"
        case .insertAfter:
            return "Insert After Selection"
        case .appendToSection:
            return "Append To Current Section"
        case .deleteSelection:
            return "Delete Selection"
        }
    }

    private func chunksForPrompt(
        from reference: ReferenceDocument,
        selectedReferenceChunkIDs: Set<UUID>
    ) -> [ReferenceChunk] {
        let selected = reference.chunks.filter { selectedReferenceChunkIDs.contains($0.id) }
        if !selected.isEmpty {
            return selected.sorted { $0.order < $1.order }
        }
        if !reference.chunks.isEmpty {
            return [reference.chunks[0]]
        }
        if let excerpt = reference.excerpt {
            return [
                ReferenceChunk(
                    title: reference.displayTitle,
                    text: excerpt,
                    sectionPath: reference.sectionPath,
                    order: 0
                )
            ]
        }
        return []
    }
}
