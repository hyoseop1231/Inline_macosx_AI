import XCTest
import Foundation
@testable import InlineAI

final class StreamingResponseHandlerTests: XCTestCase {

    func testExtractsDeltaFromContentBlockDelta() throws {
        let json = """
        {"type":"content_block_delta","index":0,"delta":{"type":"text_delta","text":"Hello"}}
        """
        let delta = try StreamingResponseHandler.extractDelta(from: json)
        XCTAssertEqual(delta, "Hello")
    }

    func testReturnsNilForNonDeltaEvents() throws {
        let json = """
        {"type":"content_block_start","index":0,"content_block":{"type":"text","text":""}}
        """
        let delta = try StreamingResponseHandler.extractDelta(from: json)
        XCTAssertNil(delta)
    }

    func testDetectsMessageStop() {
        let json = """
        {"type":"message_stop"}
        """
        let isStop = StreamingResponseHandler.isMessageStop(json)
        XCTAssertTrue(isStop)
    }

    func testNonStopEventReturnsFalse() {
        let json = """
        {"type":"content_block_delta","index":0,"delta":{"type":"text_delta","text":"Hi"}}
        """
        let isStop = StreamingResponseHandler.isMessageStop(json)
        XCTAssertFalse(isStop)
    }

    func testHandlesUnicodeDelta() throws {
        let json = """
        {"type":"content_block_delta","index":0,"delta":{"type":"text_delta","text":"Hello World"}}
        """
        let delta = try StreamingResponseHandler.extractDelta(from: json)
        XCTAssertEqual(delta, "Hello World")
    }

    func testHandlesEmptyDelta() throws {
        let json = """
        {"type":"content_block_delta","index":0,"delta":{"type":"text_delta","text":""}}
        """
        let delta = try StreamingResponseHandler.extractDelta(from: json)
        XCTAssertEqual(delta, "")
    }

    func testParsesSSEDataLine() {
        let line = "data: {\"type\":\"content_block_delta\"}"
        let data = StreamingResponseHandler.parseSSELine(line)
        XCTAssertEqual(data, "{\"type\":\"content_block_delta\"}")
    }

    func testReturnsNilForNonDataLine() {
        let line = "event: message_start"
        let data = StreamingResponseHandler.parseSSELine(line)
        XCTAssertNil(data)
    }

    func testReturnsNilForDoneLine() {
        let line = "data: [DONE]"
        let data = StreamingResponseHandler.parseSSELine(line)
        XCTAssertNil(data)
    }

    func testDetectsMessageDeltaWithUsage() throws {
        let json = """
        {"type":"message_delta","delta":{"stop_reason":"end_turn"},"usage":{"output_tokens":42}}
        """
        let usage = try StreamingResponseHandler.extractUsage(from: json)
        XCTAssertEqual(usage?.outputTokens, 42)
    }

    func testDetectsMessageStartWithUsage() throws {
        let json = """
        {"type":"message_start","message":{"id":"msg_01","type":"message","role":"assistant","content":[],"model":"claude-sonnet-4-20250514","usage":{"input_tokens":25,"cache_creation_input_tokens":0,"cache_read_input_tokens":0,"output_tokens":1}}}
        """
        let usage = try StreamingResponseHandler.extractInputTokens(from: json)
        XCTAssertEqual(usage, 25)
    }
}
