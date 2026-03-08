import Foundation
import OSLog

// @MX:ANCHOR: ClaudeAPIClient is the sole interface to Anthropic Claude Messages API
// @MX:REASON: REQ-E-006 mandates SSE streaming; all AI requests route through this actor
// @MX:SPEC: SPEC-INLINE-001

/// Protocol for AI transformation (testable interface)
protocol AITransforming: Sendable {
    func transform(request: TextTransformRequest) -> AsyncThrowingStream<String, Error>
}

/// Error types for Claude API interactions
enum APIError: Error, Sendable {
    case invalidAPIKey
    case rateLimited
    case serverError(statusCode: Int)
    case networkError(underlying: Error)
    case invalidResponse
    case noAPIKey
}

/// Claude API client using URLSession SSE streaming
/// REQ-E-006: SSE streaming with `stream: true`
/// REQ-U-003: Uses OSLog, never logs user text or API keys
actor ClaudeAPIClient: AITransforming {
    private static let logger = Logger(subsystem: "com.hyoseopkim.inline-ai", category: "ClaudeAPIClient")
    private static let apiURL = URL(string: "https://api.anthropic.com/v1/messages")!
    private static let anthropicVersion = "2023-06-01"
    private static let defaultModel = "claude-sonnet-4-20250514"

    private let apiKey: String

    init(apiKey: String) {
        self.apiKey = apiKey
    }

    // MARK: - Request Building

    /// Builds a URLRequest for the Claude Messages API with SSE streaming enabled.
    nonisolated func buildRequest(for request: TextTransformRequest) throws -> URLRequest {
        var urlRequest = URLRequest(url: Self.apiURL)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        urlRequest.setValue(Self.anthropicVersion, forHTTPHeaderField: "anthropic-version")

        let body: [String: Any] = [
            "model": Self.defaultModel,
            "max_tokens": request.maxTokens,
            "stream": true,
            "system": request.promptTemplate.systemPrompt,
            "messages": [
                ["role": "user", "content": request.selectedText]
            ],
        ]

        urlRequest.httpBody = try JSONSerialization.data(withJSONObject: body)
        return urlRequest
    }

    // MARK: - Streaming Transform

    /// REQ-E-006: Send selected text and prompt via SSE streaming
    /// REQ-E-007: Parse content_block_delta events and yield text deltas
    nonisolated func transform(request: TextTransformRequest) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            let streamTask = Task {
                do {
                    let urlRequest = try self.buildRequest(for: request)
                    Self.logger.info("Starting streaming request")

                    let (asyncBytes, response) = try await URLSession.shared.bytes(for: urlRequest)

                    guard let httpResponse = response as? HTTPURLResponse else {
                        continuation.finish(throwing: APIError.invalidResponse)
                        return
                    }

                    guard httpResponse.statusCode == 200 else {
                        let error = Self.mapHTTPError(statusCode: httpResponse.statusCode)
                        continuation.finish(throwing: error)
                        return
                    }

                    for try await line in asyncBytes.lines {
                        guard !Task.isCancelled else {
                            continuation.finish()
                            return
                        }

                        guard let data = StreamingResponseHandler.parseSSELine(line) else {
                            continue
                        }

                        if StreamingResponseHandler.isMessageStop(data) {
                            break
                        }

                        if let delta = try StreamingResponseHandler.extractDelta(from: data) {
                            continuation.yield(delta)
                        }
                    }

                    continuation.finish()
                    Self.logger.info("Streaming request completed")
                } catch is CancellationError {
                    continuation.finish()
                } catch let apiError as APIError {
                    continuation.finish(throwing: apiError)
                } catch {
                    guard !Task.isCancelled else {
                        continuation.finish()
                        return
                    }
                    Self.logger.error("Streaming request failed")
                    continuation.finish(throwing: APIError.networkError(underlying: error))
                }
            }

            continuation.onTermination = { @Sendable _ in
                streamTask.cancel()
            }
        }
    }

    // MARK: - Error Mapping

    /// REQ-E-012: Map HTTP status codes to user-friendly error types
    nonisolated static func mapHTTPError(statusCode: Int) -> APIError {
        switch statusCode {
        case 401:
            return .invalidAPIKey
        case 429:
            return .rateLimited
        default:
            return .serverError(statusCode: statusCode)
        }
    }
}
