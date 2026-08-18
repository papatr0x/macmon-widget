import XCTest
import Foundation

final class MacmonRunnerTests: XCTestCase {

    func testRestartBackoffGrowsThenLevelsOff() {
        XCTAssertEqual(MacmonRunner.restartDelay(forAttempt: 1), 2)
        XCTAssertEqual(MacmonRunner.restartDelay(forAttempt: 2), 4)
        XCTAssertEqual(MacmonRunner.restartDelay(forAttempt: 3), 8)
        XCTAssertEqual(MacmonRunner.restartDelay(forAttempt: 4), 16)
    }

    func testRestartBackoffIsCapped() {
        XCTAssertEqual(MacmonRunner.restartDelay(forAttempt: 5), 30)
        XCTAssertEqual(MacmonRunner.restartDelay(forAttempt: 50), 30,
                       "a permanently broken macmon must not push the retry out forever")
    }

    func testNoDelayBeforeTheFirstAttempt() {
        XCTAssertEqual(MacmonRunner.restartDelay(forAttempt: 0), 0)
    }

    func testBackoffIsMonotonic() {
        let delays = (1...10).map { MacmonRunner.restartDelay(forAttempt: $0) }
        XCTAssertEqual(delays, delays.sorted(),
                       "each retry must wait at least as long as the previous one")
    }
}
