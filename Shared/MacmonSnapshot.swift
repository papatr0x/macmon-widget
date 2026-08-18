import Foundation

struct MacmonSnapshot: Codable, Equatable {
    struct Memory: Codable, Equatable {
        let ramTotal: UInt64
        let ramUsage: UInt64
        let swapTotal: UInt64
        let swapUsage: UInt64

        enum CodingKeys: String, CodingKey {
            case ramTotal = "ram_total"
            case ramUsage = "ram_usage"
            case swapTotal = "swap_total"
            case swapUsage = "swap_usage"
        }
    }

    struct Temp: Codable, Equatable {
        let cpuTempAvg: Double
        let gpuTempAvg: Double

        enum CodingKeys: String, CodingKey {
            case cpuTempAvg = "cpu_temp_avg"
            case gpuTempAvg = "gpu_temp_avg"
        }
    }

    let allPower: Double
    let cpuPower: Double
    let gpuPower: Double
    let anePower: Double
    let ramPower: Double
    let sysPower: Double
    let cpuActiveRatio: Double
    let gpuActiveRatio: Double
    let memory: Memory
    let temp: Temp
    let timestamp: Date

    enum CodingKeys: String, CodingKey {
        case allPower = "all_power"
        case cpuPower = "cpu_power"
        case gpuPower = "gpu_power"
        case anePower = "ane_power"
        case ramPower = "ram_power"
        case sysPower = "sys_power"
        case cpuActiveRatio = "cpu_active_ratio"
        case gpuActiveRatio = "gpu_active_ratio"
        case memory
        case temp
        case timestamp
    }

    var ramUsageFraction: Double {
        guard memory.ramTotal > 0 else { return 0 }
        return Double(memory.ramUsage) / Double(memory.ramTotal)
    }

    var swapUsageFraction: Double {
        guard memory.swapTotal > 0 else { return 0 }
        return Double(memory.swapUsage) / Double(memory.swapTotal)
    }

    static let placeholder = MacmonSnapshot(
        allPower: 5.2,
        cpuPower: 1.8,
        gpuPower: 0.6,
        anePower: 0.0,
        ramPower: 0.3,
        sysPower: 5.2,
        cpuActiveRatio: 0.18,
        gpuActiveRatio: 0.10,
        memory: Memory(ramTotal: 68_719_476_736, ramUsage: 39_247_593_472, swapTotal: 2_147_483_648, swapUsage: 0),
        temp: Temp(cpuTempAvg: 33.0, gpuTempAvg: 33.4),
        timestamp: Date()
    )
}
