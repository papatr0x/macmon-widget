import XCTest
import Foundation

final class MacmonStoreTests: XCTestCase {

    private let sampleLine = """
    {"all_power":0.429125,"ane_power":0.0,"cpu_active_ratio":0.069470,"cpu_power":0.345114,\
    "gpu_active_ratio":0.256802,"gpu_power":0.084011,"ram_power":0.265777,"sys_power":5.249384,\
    "memory":{"ram_total":68719476736,"ram_usage":39247593472,"swap_total":2147483648,"swap_usage":964362240},\
    "temp":{"cpu_temp_avg":32.952690,"gpu_temp_avg":33.402900},\
    "ecpu_cores":[{"active_ratio":0.1,"core_id":0}],\
    "timestamp":"2026-08-04T15:58:42.780109+00:00"}
    """

    func testParseValidLineDecodesKnownFields() {
        guard let snapshot = MacmonStore.parse(line: sampleLine) else {
            XCTFail("expected a decoded snapshot")
            return
        }
        XCTAssertEqual(snapshot.allPower, 0.429125, accuracy: 0.0001)
        XCTAssertEqual(snapshot.cpuActiveRatio, 0.069470, accuracy: 0.0001)
        XCTAssertEqual(snapshot.memory.ramTotal, 68_719_476_736)
        XCTAssertEqual(snapshot.memory.swapUsage, 964_362_240)
        XCTAssertEqual(snapshot.temp.cpuTempAvg, 32.952690, accuracy: 0.0001)
    }

    func testParseIgnoresUnmodeledFields() {
        // The sample line includes "ecpu_cores", which MacmonSnapshot doesn't
        // model — decoding must not fail just because macmon's real output
        // carries many more fields than we care about.
        XCTAssertNotNil(MacmonStore.parse(line: sampleLine))
    }

    func testParseAcceptsTimestampWithoutFractionalSeconds() {
        let line = sampleLine.replacingOccurrences(of: "2026-08-04T15:58:42.780109+00:00", with: "2026-08-04T15:58:42+00:00")
        XCTAssertNotNil(MacmonStore.parse(line: line), "should fall back to a non-fractional ISO8601 formatter")
    }

    func testParseInvalidJSONReturnsNil() {
        XCTAssertNil(MacmonStore.parse(line: "not json"))
        XCTAssertNil(MacmonStore.parse(line: ""))
    }

    func testRamUsageFractionHandlesZeroTotal() {
        let snapshot = MacmonSnapshot(
            allPower: 0, cpuPower: 0, gpuPower: 0, anePower: 0, ramPower: 0, sysPower: 0,
            cpuActiveRatio: 0, gpuActiveRatio: 0,
            memory: .init(ramTotal: 0, ramUsage: 0, swapTotal: 0, swapUsage: 0),
            temp: .init(cpuTempAvg: 0, gpuTempAvg: 0),
            timestamp: Date()
        )
        XCTAssertEqual(snapshot.ramUsageFraction, 0)
        XCTAssertEqual(snapshot.swapUsageFraction, 0)
    }
}
