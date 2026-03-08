import Foundation

// @MX:NOTE: StreamingResponseHandler parses Claude API SSE streaming events
// REQ-E-007: Parse content_block_delta events, extract text delta, detect message_stop

enum StreamingResponseHandler {

    // MARK: - SSE Line Parsing

    /// Parses a raw SSE line and extracts the data payload.
    /// Returns nil for non-data lines, event lines, or [DONE] markers.
    static func parseSSELine(_ line: String) -> String? {
        guard line.hasPrefix("data: ") else { return nil }
        let data = String(line.dropFirst(6))
        if data == "[DONE]" { return nil }
        return data
    }

    // MARK: - Delta Extraction

    /// Extracts text delta from a content_block_delta JSON event.
    /// Returns the text string if present, nil if the event is not a content_block_delta.
    static func extractDelta(from jsonString: String) throws -> String? {
        guard let data = jsonString.data(using: .utf8) else { return nil }
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        guard let eventType = json?["type"] as? String,
              eventType == "content_block_delta" else {
            return nil
        }
        guard let delta = json?["delta"] as? [String: Any],
              let text = delta["text"] as? String else {
            return nil
        }
        return text
    }

    // MARK: - Message Stop Detection

    /// Returns true if the JSON event is a message_stop event.
    static func isMessageStop(_ jsonString: String) -> Bool {
        guard let data = jsonString.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let eventType = json["type"] as? String else {
            return false
        }
        return eventType == "message_stop"
    }

    // MARK: - Usage Extraction

    struct TokenUsage: Sendable {
        let outputTokens: Int
    }

    /// Extracts output token usage from a message_delta event.
    static func extractUsage(from jsonString: String) throws -> TokenUsage? {
        guard let data = jsonString.data(using: .utf8) else { return nil }
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        guard let eventType = json?["type"] as? String,
              eventType == "message_delta" else {
            return nil
        }
        guard let usage = json?["usage"] as? [String: Any],
              let outputTokens = usage["output_tokens"] as? Int else {
            return nil
        }
        return TokenUsage(outputTokens: outputTokens)
    }

    /// Extracts input token count from a message_start event.
    static func extractInputTokens(from jsonString: String) throws -> Int? {
        guard let data = jsonString.data(using: .utf8) else { return nil }
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        guard let eventType = json?["type"] as? String,
              eventType == "message_start" else {
            return nil
        }
        guard let message = json?["message"] as? [String: Any],
              let usage = message["usage"] as? [String: Any],
              let inputTokens = usage["input_tokens"] as? Int else {
            return nil
        }
        return inputTokens
    }
}
