import Foundation
import Testing

// A tiny XCTest-shaped facade over Swift Testing. Apple's Command Line Tools ship Swift Testing
// but not XCTest, so these helpers let the suite keep familiar assertion spellings and rich
// failure messages while failures are still reported through Swift Testing's Issue.record.

private func recordFailure(_ message: String, file: StaticString, line: UInt) {
    let path = "\(file)"
    let name = path.isEmpty ? "Unknown.swift" : (path as NSString).lastPathComponent
    Issue.record(
        Comment(rawValue: message),
        sourceLocation: SourceLocation(
            __uncheckedFileID: "PokekuteCoreTests/\(name)",
            filePath: path,
            line: Int(line),
            column: 1
        )
    )
}

private func label(_ message: String, _ fallback: String) -> String {
    message.isEmpty ? fallback : "\(fallback): \(message)"
}

func XCTFail(_ message: String = "", file: StaticString = #filePath, line: UInt = #line) {
    recordFailure(message.isEmpty ? "XCTFail" : message, file: file, line: line)
}

func XCTAssertTrue(
    _ expression: @autoclosure () throws -> Bool,
    _ message: @autoclosure () -> String = "",
    file: StaticString = #filePath,
    line: UInt = #line
) {
    do {
        if try !expression() {
            recordFailure(label(message(), "XCTAssertTrue failed"), file: file, line: line)
        }
    } catch {
        recordFailure(label(message(), "XCTAssertTrue threw \(error)"), file: file, line: line)
    }
}

func XCTAssertFalse(
    _ expression: @autoclosure () throws -> Bool,
    _ message: @autoclosure () -> String = "",
    file: StaticString = #filePath,
    line: UInt = #line
) {
    do {
        if try expression() {
            recordFailure(label(message(), "XCTAssertFalse failed"), file: file, line: line)
        }
    } catch {
        recordFailure(label(message(), "XCTAssertFalse threw \(error)"), file: file, line: line)
    }
}

func XCTAssertEqual<T: Equatable>(
    _ expression1: @autoclosure () throws -> T,
    _ expression2: @autoclosure () throws -> T,
    _ message: @autoclosure () -> String = "",
    file: StaticString = #filePath,
    line: UInt = #line
) {
    do {
        let lhs = try expression1()
        let rhs = try expression2()
        if lhs != rhs {
            recordFailure(label(message(), "XCTAssertEqual failed: \(lhs) != \(rhs)"), file: file, line: line)
        }
    } catch {
        recordFailure(label(message(), "XCTAssertEqual threw \(error)"), file: file, line: line)
    }
}

func XCTAssertEqual<T: FloatingPoint>(
    _ expression1: @autoclosure () throws -> T,
    _ expression2: @autoclosure () throws -> T,
    accuracy: T,
    _ message: @autoclosure () -> String = "",
    file: StaticString = #filePath,
    line: UInt = #line
) {
    do {
        let lhs = try expression1()
        let rhs = try expression2()
        if !(abs(lhs - rhs) <= accuracy) {
            recordFailure(
                label(message(), "XCTAssertEqual failed: \(lhs) is not within \(accuracy) of \(rhs)"),
                file: file,
                line: line
            )
        }
    } catch {
        recordFailure(label(message(), "XCTAssertEqual threw \(error)"), file: file, line: line)
    }
}

func XCTAssertNotEqual<T: Equatable>(
    _ expression1: @autoclosure () throws -> T,
    _ expression2: @autoclosure () throws -> T,
    _ message: @autoclosure () -> String = "",
    file: StaticString = #filePath,
    line: UInt = #line
) {
    do {
        if try expression1() == expression2() {
            recordFailure(label(message(), "XCTAssertNotEqual failed: values are equal"), file: file, line: line)
        }
    } catch {
        recordFailure(label(message(), "XCTAssertNotEqual threw \(error)"), file: file, line: line)
    }
}

func XCTAssertNil(
    _ expression: @autoclosure () throws -> Any?,
    _ message: @autoclosure () -> String = "",
    file: StaticString = #filePath,
    line: UInt = #line
) {
    do {
        if try expression() != nil {
            recordFailure(label(message(), "XCTAssertNil failed: value is not nil"), file: file, line: line)
        }
    } catch {
        recordFailure(label(message(), "XCTAssertNil threw \(error)"), file: file, line: line)
    }
}

func XCTAssertNotNil(
    _ expression: @autoclosure () throws -> Any?,
    _ message: @autoclosure () -> String = "",
    file: StaticString = #filePath,
    line: UInt = #line
) {
    do {
        if try expression() == nil {
            recordFailure(label(message(), "XCTAssertNotNil failed: value is nil"), file: file, line: line)
        }
    } catch {
        recordFailure(label(message(), "XCTAssertNotNil threw \(error)"), file: file, line: line)
    }
}

func XCTAssertGreaterThan<T: Comparable>(
    _ expression1: @autoclosure () throws -> T,
    _ expression2: @autoclosure () throws -> T,
    _ message: @autoclosure () -> String = "",
    file: StaticString = #filePath,
    line: UInt = #line
) {
    do {
        let lhs = try expression1()
        let rhs = try expression2()
        if !(lhs > rhs) {
            recordFailure(label(message(), "XCTAssertGreaterThan failed: \(lhs) <= \(rhs)"), file: file, line: line)
        }
    } catch {
        recordFailure(label(message(), "XCTAssertGreaterThan threw \(error)"), file: file, line: line)
    }
}

func XCTAssertGreaterThanOrEqual<T: Comparable>(
    _ expression1: @autoclosure () throws -> T,
    _ expression2: @autoclosure () throws -> T,
    _ message: @autoclosure () -> String = "",
    file: StaticString = #filePath,
    line: UInt = #line
) {
    do {
        let lhs = try expression1()
        let rhs = try expression2()
        if !(lhs >= rhs) {
            recordFailure(label(message(), "XCTAssertGreaterThanOrEqual failed: \(lhs) < \(rhs)"), file: file, line: line)
        }
    } catch {
        recordFailure(label(message(), "XCTAssertGreaterThanOrEqual threw \(error)"), file: file, line: line)
    }
}

func XCTAssertLessThan<T: Comparable>(
    _ expression1: @autoclosure () throws -> T,
    _ expression2: @autoclosure () throws -> T,
    _ message: @autoclosure () -> String = "",
    file: StaticString = #filePath,
    line: UInt = #line
) {
    do {
        let lhs = try expression1()
        let rhs = try expression2()
        if !(lhs < rhs) {
            recordFailure(label(message(), "XCTAssertLessThan failed: \(lhs) >= \(rhs)"), file: file, line: line)
        }
    } catch {
        recordFailure(label(message(), "XCTAssertLessThan threw \(error)"), file: file, line: line)
    }
}

func XCTAssertLessThanOrEqual<T: Comparable>(
    _ expression1: @autoclosure () throws -> T,
    _ expression2: @autoclosure () throws -> T,
    _ message: @autoclosure () -> String = "",
    file: StaticString = #filePath,
    line: UInt = #line
) {
    do {
        let lhs = try expression1()
        let rhs = try expression2()
        if !(lhs <= rhs) {
            recordFailure(label(message(), "XCTAssertLessThanOrEqual failed: \(lhs) > \(rhs)"), file: file, line: line)
        }
    } catch {
        recordFailure(label(message(), "XCTAssertLessThanOrEqual threw \(error)"), file: file, line: line)
    }
}

func XCTAssertNoThrow<T>(
    _ expression: @autoclosure () throws -> T,
    _ message: @autoclosure () -> String = "",
    file: StaticString = #filePath,
    line: UInt = #line
) {
    do {
        _ = try expression()
    } catch {
        recordFailure(label(message(), "XCTAssertNoThrow failed: threw \(error)"), file: file, line: line)
    }
}

func XCTAssertThrowsError<T>(
    _ expression: @autoclosure () throws -> T,
    _ message: @autoclosure () -> String = "",
    file: StaticString = #filePath,
    line: UInt = #line,
    _ errorHandler: (Error) -> Void = { _ in }
) {
    do {
        _ = try expression()
        recordFailure(label(message(), "XCTAssertThrowsError failed: expression did not throw"), file: file, line: line)
    } catch {
        errorHandler(error)
    }
}

func XCTUnwrap<T>(
    _ expression: @autoclosure () throws -> T?,
    _ message: @autoclosure () -> String = "",
    file: StaticString = #filePath,
    line: UInt = #line
) throws -> T {
    if let value = try expression() {
        return value
    }
    let text = label(message(), "XCTUnwrap failed: value is nil")
    recordFailure(text, file: file, line: line)
    throw UnwrapFailure(message: text)
}

private struct UnwrapFailure: Error, CustomStringConvertible {
    let message: String
    var description: String { message }
}
