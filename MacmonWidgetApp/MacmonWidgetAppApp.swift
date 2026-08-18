import SwiftUI
import Combine

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let runner = MacmonRunner()
    private let settings = AppSettings.shared
    private lazy var windowController = DesktopWindowController(runner: runner, settings: settings)
    private var cancellables = Set<AnyCancellable>()

    func applicationDidFinishLaunching(_ notification: Notification) {
        runner.start()

        // @Published republishes its current value on subscribe, so this also
        // restores the window on launch when it was left open.
        settings.$showDesktopWindow
            .receive(on: RunLoop.main)
            .sink { [weak self] show in
                guard let self else { return }
                show ? self.windowController.show() : self.windowController.hide()
            }
            .store(in: &cancellables)

        settings.$windowAlwaysOnTop
            .receive(on: RunLoop.main)
            .sink { [weak self] onTop in
                self?.windowController.applyLevel(alwaysOnTop: onTop)
            }
            .store(in: &cancellables)
    }

    func applicationWillTerminate(_ notification: Notification) {
        runner.stop()
    }
}

@main
struct MacmonWidgetAppApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @ObservedObject private var settings = AppSettings.shared

    var body: some Scene {
        MenuBarExtra("MacmonWidget",
                     systemImage: "gauge.with.dots.needle.50percent",
                     isInserted: settings.menuBarInsertedBinding) {
            MenuBarContentView(runner: appDelegate.runner, settings: settings)
        }
        .menuBarExtraStyle(.window)
    }
}

struct MenuBarContentView: View {
    @ObservedObject var runner: MacmonRunner
    @ObservedObject var settings: AppSettings
    @State private var launchAtLogin = LoginItemManager.isEnabled
    @State private var loginItemError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("MacmonWidget")
                .font(.headline)

            MetricsPanel(snapshot: runner.latest, isRunning: runner.isRunning)

            if let error = runner.lastError {
                Divider()
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
                if runner.restartAttempts > 0 {
                    Text("Retries: \(runner.restartAttempts)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            Divider()

            Toggle("Show desktop window", isOn: $settings.showDesktopWindow)
                .toggleStyle(.checkbox)
            Toggle("Keep window on top", isOn: $settings.windowAlwaysOnTop)
                .toggleStyle(.checkbox)
                .disabled(!settings.showDesktopWindow)
            // Hiding the menu bar item is only offered while the window is
            // visible, so the app can never end up with no surface at all.
            Toggle("Show menu bar icon", isOn: $settings.showMenuBarItem)
                .toggleStyle(.checkbox)
                .disabled(!settings.showDesktopWindow)
            // Driven through an explicit binding rather than `.onChange`: the
            // setter runs only on user interaction and then re-reads the real
            // SMAppService status, so a refused registration snaps the checkbox
            // back instead of leaving it checked.
            Toggle("Launch at login", isOn: Binding(
                get: { launchAtLogin },
                set: { requested in
                    switch LoginItemManager.setEnabled(requested) {
                    case .success:
                        loginItemError = nil
                    case .failure(let error):
                        loginItemError = error.localizedDescription
                    }
                    launchAtLogin = LoginItemManager.isEnabled
                }
            ))
            .toggleStyle(.checkbox)

            if let loginItemError {
                Text(loginItemError)
                    .font(.caption2)
                    .foregroundStyle(.orange)
            }

            HStack {
                Button("Restart macmon") {
                    runner.restartNow()
                }
                Spacer()
                Button("Quit") {
                    NSApplication.shared.terminate(nil)
                }
            }
        }
        .padding()
        .frame(width: 320)
    }
}
