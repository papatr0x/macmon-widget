import SwiftUI

/// Contents of the optional floating desktop window. Carries its own controls
/// (including Quit) so the app stays fully usable with the menu bar item hidden.
struct DesktopWindowView: View {
    @ObservedObject var runner: MacmonRunner
    @ObservedObject var settings: AppSettings

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            MetricsPanel(snapshot: runner.latest, isRunning: runner.isRunning)

            if let error = runner.lastError {
                Divider()
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }

            Spacer(minLength: 0)

            HStack {
                Toggle(isOn: $settings.windowAlwaysOnTop) {
                    Label("Always on top", systemImage: "pin")
                }
                .toggleStyle(.checkbox)
                .font(.caption)

                Spacer()

                Menu {
                    Button("Restart macmon") { runner.restartNow() }
                    Toggle("Show menu bar icon", isOn: $settings.showMenuBarItem)
                    Divider()
                    Button("Hide window") { settings.showDesktopWindow = false }
                    Button("Quit MacmonWidget") { NSApplication.shared.terminate(nil) }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
            }
        }
        .padding(16)
        .frame(width: 300, alignment: .leading)
        .fixedSize()
    }
}
