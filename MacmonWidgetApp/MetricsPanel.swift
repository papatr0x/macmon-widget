import SwiftUI

/// Metric readout shared by the menu bar popover and the desktop window, so
/// both surfaces stay in sync by construction.
struct MetricsPanel: View {
    let snapshot: MacmonSnapshot?
    let isRunning: Bool

    var body: some View {
        if let snapshot {
            VStack(alignment: .leading, spacing: 8) {
                MetricRow(label: "CPU",
                          value: snapshot.cpuActiveRatio,
                          detail: String(format: "%.1f W", snapshot.cpuPower),
                          color: .blue)
                MetricRow(label: "GPU",
                          value: snapshot.gpuActiveRatio,
                          detail: String(format: "%.1f W", snapshot.gpuPower),
                          color: .purple)
                MetricRow(label: "RAM",
                          value: snapshot.ramUsageFraction,
                          detail: String(format: "%.1f W", snapshot.ramPower),
                          color: .green)
                if snapshot.memory.swapTotal > 0 {
                    MetricRow(label: "Swap",
                              value: snapshot.swapUsageFraction,
                              detail: Self.formatBytes(snapshot.memory.swapTotal),
                              color: .orange)
                }

                Divider()

                Text(String(format: "Total power: %.1f W  (ANE %.1f W)",
                            snapshot.allPower, snapshot.anePower))
                    .font(.system(.caption, design: .monospaced))
                Text(String(format: "CPU temp: %.0f°C  GPU temp: %.0f°C",
                            snapshot.temp.cpuTempAvg, snapshot.temp.gpuTempAvg))
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
        } else {
            Text(isRunning ? "Waiting for macmon data…" : "macmon is not running")
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    static func formatBytes(_ bytes: UInt64) -> String {
        byteFormatter.string(fromByteCount: Int64(bytes))
    }

    private static let byteFormatter: ByteCountFormatter = {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .memory
        return formatter
    }()
}

/// One labelled bar with a percentage and a trailing detail (power or size).
/// The bar itself comes from the shared `MeterBar` so the app and the widget
/// stay visually identical.
struct MetricRow: View {
    let label: String
    let value: Double
    let detail: String
    let color: Color

    var body: some View {
        HStack(spacing: 8) {
            Text(label)
                .font(.system(.caption, design: .monospaced))
                .frame(width: 38, alignment: .leading)

            MeterBar(value: value, color: color)
                .frame(width: 110)

            Text(String(format: "%3.0f%%", value * 100))
                .font(.system(.caption, design: .monospaced))
                .frame(width: 38, alignment: .trailing)

            Text(detail)
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(.secondary)
                .frame(width: 56, alignment: .trailing)
        }
    }
}
