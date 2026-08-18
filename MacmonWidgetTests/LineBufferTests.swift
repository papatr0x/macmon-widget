import XCTest
import Foundation

final class LineBufferTests: XCTestCase {

    private func chunk(_ string: String) -> Data {
        Data(string.utf8)
    }

    func testReturnsCompleteLine() {
        let buffer = LineBuffer()
        XCTAssertEqual(buffer.lines(appending: chunk("hello\n")), ["hello"])
    }

    func testReturnsEveryLineInOneChunk() {
        let buffer = LineBuffer()
        XCTAssertEqual(buffer.lines(appending: chunk("a\nb\nc\n")), ["a", "b", "c"])
    }

    func testWithholdsPartialLineUntilItCompletes() {
        let buffer = LineBuffer()
        XCTAssertEqual(buffer.lines(appending: chunk("{\"partial\":")), [],
                       "a line without its newline yet must not be emitted")
        XCTAssertEqual(buffer.lines(appending: chunk("1}\n")), ["{\"partial\":1}"],
                       "the halves must be rejoined, not emitted separately")
    }

    func testKeepsTrailingRemainderAfterTheLastNewline() {
        let buffer = LineBuffer()
        XCTAssertEqual(buffer.lines(appending: chunk("first\nsecond-half")), ["first"])
        XCTAssertEqual(buffer.lines(appending: chunk("-done\n")), ["second-half-done"])
    }

    func testSkipsEmptyLines() {
        let buffer = LineBuffer()
        XCTAssertEqual(buffer.lines(appending: chunk("a\n\n\nb\n")), ["a", "b"])
    }

    func testSplitsAcrossArbitraryChunkBoundaries() {
        // A pipe hands over whatever bytes happen to be ready, so a line can
        // arrive one byte at a time.
        let buffer = LineBuffer()
        var received: [String] = []
        for character in "one\ntwo\n" {
            received += buffer.lines(appending: chunk(String(character)))
        }
        XCTAssertEqual(received, ["one", "two"])
    }

    func testSeparateBuffersDoNotShareState() {
        // Each launched process gets its own buffer, so a partial line left by
        // a dead process must not bleed into the next one.
        let dead = LineBuffer()
        _ = dead.lines(appending: chunk("{\"leftover\":"))

        let fresh = LineBuffer()
        XCTAssertEqual(fresh.lines(appending: chunk("{\"ok\":1}\n")), ["{\"ok\":1}"])
    }
}
