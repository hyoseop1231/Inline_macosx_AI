import Foundation

protocol ReferenceChunking: Sendable {
    func makeChunks(
        from text: String,
        title: String,
        preferredSectionPath: [String],
        maxChunkLength: Int
    ) -> [ReferenceChunk]
}

struct ReferenceChunkingService: ReferenceChunking {
    func makeChunks(
        from text: String,
        title: String,
        preferredSectionPath: [String] = [],
        maxChunkLength: Int = 500
    ) -> [ReferenceChunk] {
        let paragraphs = text
            .components(separatedBy: "\n\n")
            .map {
                $0.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
            }
            .filter { !$0.isEmpty }

        guard !paragraphs.isEmpty else { return [] }

        var chunks: [ReferenceChunk] = []
        var buffer: [String] = []
        var currentLength = 0

        func flushBuffer() {
            guard !buffer.isEmpty else { return }
            let chunkText = buffer.joined(separator: "\n\n")
            chunks.append(
                ReferenceChunk(
                    title: title,
                    text: chunkText,
                    sectionPath: preferredSectionPath,
                    order: chunks.count
                )
            )
            buffer.removeAll(keepingCapacity: true)
            currentLength = 0
        }

        for paragraph in paragraphs {
            if paragraph.count > maxChunkLength {
                flushBuffer()
                let sentences = paragraph.split(separator: ".").map(String.init).filter { !$0.isEmpty }
                var sentenceBuffer = ""
                for sentence in sentences {
                    let candidate = sentenceBuffer.isEmpty ? sentence : sentenceBuffer + "." + sentence
                    if candidate.count > maxChunkLength, !sentenceBuffer.isEmpty {
                        chunks.append(
                            ReferenceChunk(
                                title: title,
                                text: sentenceBuffer.trimmingCharacters(in: .whitespacesAndNewlines) + ".",
                                sectionPath: preferredSectionPath,
                                order: chunks.count
                            )
                        )
                        sentenceBuffer = sentence
                    } else {
                        sentenceBuffer = candidate
                    }
                }
                if !sentenceBuffer.isEmpty {
                    chunks.append(
                        ReferenceChunk(
                            title: title,
                            text: sentenceBuffer.trimmingCharacters(in: .whitespacesAndNewlines) + ".",
                            sectionPath: preferredSectionPath,
                            order: chunks.count
                        )
                    )
                }
                continue
            }

            let separator = buffer.isEmpty ? 0 : 2
            if currentLength + separator + paragraph.count > maxChunkLength {
                flushBuffer()
            }

            buffer.append(paragraph)
            currentLength += separator + paragraph.count
        }

        flushBuffer()
        return chunks
    }
}
