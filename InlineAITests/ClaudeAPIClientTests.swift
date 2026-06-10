import XCTest
import Foundation
@testable import InlineAI

final class ClaudeAPIClientTests: XCTestCase {

    func testBuildsCorrectURLRequest() async throws {
        let client = ClaudeAPIClient(apiKey: "sk-ant-test-key")
        let request = TextTransformRequest(
            selectedText: "Hello World",
            promptTemplate: .rewrite,
            formatMode: .textOnly
        )
        let urlRequest = try client.buildRequest(for: request)

        XCTAssertEqual(urlRequest.url?.absoluteString, "https://api.anthropic.com/v1/messages")
        XCTAssertEqual(urlRequest.httpMethod, "POST")
        XCTAssertEqual(urlRequest.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(urlRequest.value(forHTTPHeaderField: "x-api-key"), "sk-ant-test-key")
        XCTAssertEqual(urlRequest.value(forHTTPHeaderField: "anthropic-version"), "2023-06-01")
    }

    func testRequestBodyIncludesStream() async throws {
        let client = ClaudeAPIClient(apiKey: "sk-ant-test-key")
        let request = TextTransformRequest(
            selectedText: "Test",
            promptTemplate: .summarize,
            formatMode: .textOnly
        )
        let urlRequest = try client.buildRequest(for: request)
        let body = try XCTUnwrap(urlRequest.httpBody)
        let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
        let jsonDict = try XCTUnwrap(json)

        XCTAssertEqual(jsonDict["stream"] as? Bool, true)
        XCTAssertNotNil(jsonDict["model"] as? String)
        XCTAssertEqual(jsonDict["max_tokens"] as? Int, 4096)
    }

    func testRequestBodyIncludesSystemPrompt() async throws {
        let client = ClaudeAPIClient(apiKey: "sk-ant-test-key")
        let request = TextTransformRequest(
            selectedText: "Test text",
            promptTemplate: .rewrite,
            formatMode: .textOnly
        )
        let urlRequest = try client.buildRequest(for: request)
        let body = try XCTUnwrap(urlRequest.httpBody)
        let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
        let jsonDict = try XCTUnwrap(json)

        let system = jsonDict["system"] as? String
        XCTAssertNotNil(system)
        XCTAssertTrue(system?.contains("Rewrite") == true || system?.contains("rewrite") == true)
    }

    func testRequestBodyIncludesUserMessage() async throws {
        let client = ClaudeAPIClient(apiKey: "sk-ant-test-key")
        let request = TextTransformRequest(
            selectedText: "The quick brown fox",
            promptTemplate: .fixGrammar,
            formatMode: .textOnly
        )
        let urlRequest = try client.buildRequest(for: request)
        let body = try XCTUnwrap(urlRequest.httpBody)
        let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
        let jsonDict = try XCTUnwrap(json)

        let messages = jsonDict["messages"] as? [[String: Any]]
        let messagesArray = try XCTUnwrap(messages)
        XCTAssertEqual(messagesArray.count, 1)
        XCTAssertEqual(messagesArray[0]["role"] as? String, "user")
        XCTAssertEqual(messagesArray[0]["content"] as? String, "The quick brown fox")
    }

    func testUsesCorrectModel() async throws {
        let client = ClaudeAPIClient(apiKey: "sk-ant-test-key")
        let request = TextTransformRequest(
            selectedText: "Test",
            promptTemplate: .rewrite,
            formatMode: .textOnly
        )
        let urlRequest = try client.buildRequest(for: request)
        let body = try XCTUnwrap(urlRequest.httpBody)
        let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
        let model = json?["model"] as? String
        XCTAssertNotNil(model)
    }

    func testBaseURLOverrideChangesEndpointAndOmitsEmptyKeyHeader() async throws {
        let client = ClaudeAPIClient(apiKey: "", baseURL: "http://127.0.0.1:8080", model: "gemini-3-flash")
        let request = TextTransformRequest(
            selectedText: "Test",
            promptTemplate: .rewrite,
            formatMode: .textOnly
        )
        let urlRequest = try client.buildRequest(for: request)

        XCTAssertEqual(urlRequest.url?.absoluteString, "http://127.0.0.1:8080/v1/messages")
        XCTAssertNil(urlRequest.value(forHTTPHeaderField: "x-api-key"))
        let body = try XCTUnwrap(urlRequest.httpBody)
        let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
        XCTAssertEqual(json?["model"] as? String, "gemini-3-flash")
    }

    func testTrailingSlashBaseURLNormalized() async throws {
        let client = ClaudeAPIClient(apiKey: "sk-ant-test-key", baseURL: "http://127.0.0.1:8080/")
        let request = TextTransformRequest(
            selectedText: "Test",
            promptTemplate: .rewrite,
            formatMode: .textOnly
        )
        let urlRequest = try client.buildRequest(for: request)
        XCTAssertEqual(urlRequest.url?.absoluteString, "http://127.0.0.1:8080/v1/messages")
        XCTAssertEqual(urlRequest.value(forHTTPHeaderField: "x-api-key"), "sk-ant-test-key")
    }

    func testMapsUnauthorizedError() {
        let error = ClaudeAPIClient.mapHTTPError(statusCode: 401)
        switch error {
        case .invalidAPIKey:
            break
        default:
            XCTFail("Expected invalidAPIKey error")
        }
    }

    func testMapsRateLimitError() {
        let error = ClaudeAPIClient.mapHTTPError(statusCode: 429)
        switch error {
        case .rateLimited:
            break
        default:
            XCTFail("Expected rateLimited error")
        }
    }

    func testMapsServerError() {
        let error = ClaudeAPIClient.mapHTTPError(statusCode: 500)
        switch error {
        case .serverError:
            break
        default:
            XCTFail("Expected serverError")
        }
    }
}
