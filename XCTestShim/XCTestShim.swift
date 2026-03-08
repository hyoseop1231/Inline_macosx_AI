import CoreFoundation
import Testing

public typealias TimeInterval = Double

@MainActor
open class XCTestCase {
    public required init() {}

    open func setUp() async throws {}

    open func tearDown() async throws {}

    open func expectation(description: String) -> XCTestExpectation {
        XCTestExpectation(description: description)
    }

    open func wait(for expectations: [XCTestExpectation], timeout: TimeInterval) {
        for expectation in expectations {
            if !expectation.wait(timeout: timeout) {
                recordFailure(
                    "Expectation timed out after \(timeout) seconds: \(expectation.description)",
                    ""
                )
            }
        }
    }

    open func fulfillment(of expectations: [XCTestExpectation], timeout: TimeInterval) async {
        wait(for: expectations, timeout: timeout)
    }

    open func measure(_ block: () -> Void) {
        block()
    }
}

public enum XCTUnwrapError: Error {
    case valueWasNil(String)
}

public final class XCTestExpectation: @unchecked Sendable {
    public let description: String
    private var fulfilled = false

    public init(description: String) {
        self.description = description
    }

    public func fulfill() {
        fulfilled = true
    }

    fileprivate func wait(timeout: TimeInterval) -> Bool {
        let deadline = CFAbsoluteTimeGetCurrent() + timeout
        while !fulfilled && CFAbsoluteTimeGetCurrent() < deadline {
            CFRunLoopRunInMode(.defaultMode, 0.01, true)
        }
        return fulfilled
    }
}

@inline(__always)
private func recordFailure(_ defaultMessage: String, _ message: @autoclosure () -> String) {
    let userMessage = message()
    let text = userMessage.isEmpty ? defaultMessage : userMessage
    Issue.record(Comment(rawValue: text))
}

public func XCTFail(_ message: @autoclosure () -> String = "", file: StaticString = #fileID, line: UInt = #line) {
    recordFailure("XCTFail", message())
}

public func XCTAssertTrue(
    _ expression: @autoclosure () throws -> Bool,
    _ message: @autoclosure () -> String = "",
    file: StaticString = #fileID,
    line: UInt = #line
) rethrows {
    if try !expression() {
        recordFailure("Expected condition to be true", message())
    }
}

public func XCTAssertFalse(
    _ expression: @autoclosure () throws -> Bool,
    _ message: @autoclosure () -> String = "",
    file: StaticString = #fileID,
    line: UInt = #line
) rethrows {
    if try expression() {
        recordFailure("Expected condition to be false", message())
    }
}

public func XCTAssertNil<T>(
    _ expression: @autoclosure () throws -> T?,
    _ message: @autoclosure () -> String = "",
    file: StaticString = #fileID,
    line: UInt = #line
) rethrows {
    if try expression() != nil {
        recordFailure("Expected value to be nil", message())
    }
}

public func XCTAssertNotNil<T>(
    _ expression: @autoclosure () throws -> T?,
    _ message: @autoclosure () -> String = "",
    file: StaticString = #fileID,
    line: UInt = #line
) rethrows {
    if try expression() == nil {
        recordFailure("Expected value to be non-nil", message())
    }
}

public func XCTUnwrap<T>(
    _ expression: @autoclosure () throws -> T?,
    _ message: @autoclosure () -> String = "",
    file: StaticString = #fileID,
    line: UInt = #line
) throws -> T {
    if let value = try expression() {
        return value
    }

    let userMessage = message()
    let text = userMessage.isEmpty ? "Expected non-nil value" : userMessage
    Issue.record(Comment(rawValue: text))
    throw XCTUnwrapError.valueWasNil(userMessage)
}

public func XCTAssertEqual<T: Equatable>(
    _ lhs: @autoclosure () throws -> T,
    _ rhs: @autoclosure () throws -> T,
    _ message: @autoclosure () -> String = "",
    file: StaticString = #fileID,
    line: UInt = #line
) rethrows {
    let left = try lhs()
    let right = try rhs()
    if left != right {
        recordFailure("Expected values to be equal", message())
    }
}

public func XCTAssertEqual<T: BinaryFloatingPoint>(
    _ lhs: @autoclosure () throws -> T,
    _ rhs: @autoclosure () throws -> T,
    accuracy: T,
    _ message: @autoclosure () -> String = "",
    file: StaticString = #fileID,
    line: UInt = #line
) rethrows {
    let left = try lhs()
    let right = try rhs()
    if (left - right).magnitude > accuracy {
        recordFailure("Expected values to be equal within accuracy", message())
    }
}

public func XCTAssertEqual<T: BinaryFloatingPoint>(
    _ lhs: @autoclosure () throws -> T?,
    _ rhs: @autoclosure () throws -> T,
    accuracy: T,
    _ message: @autoclosure () -> String = "",
    file: StaticString = #fileID,
    line: UInt = #line
) rethrows {
    guard let left = try lhs() else {
        recordFailure("Expected non-nil floating-point value", message())
        return
    }
    let right = try rhs()
    if (left - right).magnitude > accuracy {
        recordFailure("Expected values to be equal within accuracy", message())
    }
}

public func XCTAssertNotEqual<T: Equatable>(
    _ lhs: @autoclosure () throws -> T,
    _ rhs: @autoclosure () throws -> T,
    _ message: @autoclosure () -> String = "",
    file: StaticString = #fileID,
    line: UInt = #line
) rethrows {
    let left = try lhs()
    let right = try rhs()
    if left == right {
        recordFailure("Expected values to be different", message())
    }
}

public func XCTAssertLessThan<T: Comparable>(
    _ lhs: @autoclosure () throws -> T,
    _ rhs: @autoclosure () throws -> T,
    _ message: @autoclosure () -> String = "",
    file: StaticString = #fileID,
    line: UInt = #line
) rethrows {
    let left = try lhs()
    let right = try rhs()
    if !(left < right) {
        recordFailure("Expected left value to be less than right value", message())
    }
}

public func XCTAssertLessThanOrEqual<T: Comparable>(
    _ lhs: @autoclosure () throws -> T,
    _ rhs: @autoclosure () throws -> T,
    _ message: @autoclosure () -> String = "",
    file: StaticString = #fileID,
    line: UInt = #line
) rethrows {
    let left = try lhs()
    let right = try rhs()
    if !(left <= right) {
        recordFailure("Expected left value to be less than or equal to right value", message())
    }
}

public func XCTAssertGreaterThan<T: Comparable>(
    _ lhs: @autoclosure () throws -> T,
    _ rhs: @autoclosure () throws -> T,
    _ message: @autoclosure () -> String = "",
    file: StaticString = #fileID,
    line: UInt = #line
) rethrows {
    let left = try lhs()
    let right = try rhs()
    if !(left > right) {
        recordFailure("Expected left value to be greater than right value", message())
    }
}

public func XCTAssertGreaterThanOrEqual<T: Comparable>(
    _ lhs: @autoclosure () throws -> T,
    _ rhs: @autoclosure () throws -> T,
    _ message: @autoclosure () -> String = "",
    file: StaticString = #fileID,
    line: UInt = #line
) rethrows {
    let left = try lhs()
    let right = try rhs()
    if !(left >= right) {
        recordFailure("Expected left value to be greater than or equal to right value", message())
    }
}
