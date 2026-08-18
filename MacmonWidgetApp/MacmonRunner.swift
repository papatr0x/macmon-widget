import Foundation
import Combine

/// Launches `macmon pipe` as a subprocess and streams parsed snapshots
/// to the app's live UI.
final class MacmonRunner: ObservableObject {
    @Published private(set) var latest: MacmonSnapshot?
    @Published private(set) var isRunning = false
    @Published private(set) var lastError: String?
    @Published private(set) var restartAttempts = 0

    private var process: Process?
    private var stdoutPipe: Pipe?
    private var processStartedAt: Date?
    /// How long a launch must survive before its failures count as "fresh"
    /// again, so a crash loop actually backs off instead of relaunching
    /// every couple of seconds forever.
    private let healthyRuntime: TimeInterval = 30
    private var sampleIntervalMs = 2000
    private var stoppedIntentionally = false

    static let macmonCandidates = ["/opt/homebrew/bin/macmon", "/usr/local/bin/macmon", "/usr/bin/macmon"]

    func start(sampleIntervalMs: Int = 2000) {
        guard process == nil else { return }
        self.sampleIntervalMs = sampleIntervalMs
        stoppedIntentionally = false

        guard let macmonPath = Self.macmonCandidates.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) else {
            lastError = "macmon not found (looked in \(Self.macmonCandidates.joined(separator: ", ")))"
            scheduleRestart()
            return
        }

        let task = Process()
        task.executableURL = URL(fileURLWithPath: macmonPath)
        task.arguments = ["pipe", "-s", String(sampleIntervalMs)]

        let pipe = Pipe()
        task.standardOutput = pipe
        // Discarded rather than piped: nothing reads a stderr pipe, so once
        // macmon wrote more than the pipe buffer holds it would block forever
        // on write and silently stop producing samples.
        task.standardError = FileHandle.nullDevice

        let lineBuffer = LineBuffer()
        pipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard !data.isEmpty else {
                // EOF: the write end closed (process exited/crashed). Without
                // clearing the handler here, GCD keeps firing this closure in
                // a tight loop forever since the fd stays "readable" at EOF.
                handle.readabilityHandler = nil
                return
            }
            for line in lineBuffer.lines(appending: data) {
                guard let snapshot = MacmonStore.parse(line: line) else { continue }
                DispatchQueue.main.async { [weak self] in
                    self?.handle(snapshot)
                }
            }
        }

        task.terminationHandler = { [weak self] finished in
            DispatchQueue.main.async {
                self?.handleTermination(of: finished)
            }
        }

        do {
            try task.run()
            process = task
            stdoutPipe = pipe
            processStartedAt = Date()
            isRunning = true
            lastError = nil
        } catch {
            lastError = "Failed to launch macmon: \(error.localizedDescription)"
            scheduleRestart()
        }
    }

    /// Manual recovery action (e.g. a "Restart macmon" menu button):
    /// stops any running process and restarts immediately, bypassing backoff.
    func restartNow() {
        teardown()
        restartAttempts = 0
        start(sampleIntervalMs: sampleIntervalMs)
    }

    func stop() {
        stoppedIntentionally = true
        teardown()
    }

    private func teardown() {
        stdoutPipe?.fileHandleForReading.readabilityHandler = nil
        process?.terminate()
        process = nil
        stdoutPipe = nil
        processStartedAt = nil
        isRunning = false
    }

    private func handleTermination(of finished: Process) {
        // `terminate()` is asynchronous, so a restart can have a new process
        // live by the time the old one's handler runs. Acting on a stale
        // handler would clear the *new* process's state and schedule a
        // duplicate launch, orphaning the macmon that is actually running.
        guard process === finished else { return }

        let ranLongEnough = processStartedAt.map { Date().timeIntervalSince($0) >= healthyRuntime } ?? false
        teardown()
        guard !stoppedIntentionally else { return }

        if ranLongEnough {
            restartAttempts = 0
        }
        lastError = "macmon exited unexpectedly — restarting…"
        scheduleRestart()
    }

    /// Exponential backoff with a ceiling: 2s, 4s, 8s, 16s, then 30s forever.
    /// Pure and static so the schedule can be asserted in tests.
    static func restartDelay(forAttempt attempt: Int) -> TimeInterval {
        guard attempt > 0 else { return 0 }
        return min(30.0, pow(2.0, Double(min(attempt, 5))))
    }

    private func scheduleRestart() {
        restartAttempts += 1
        let delay = Self.restartDelay(forAttempt: restartAttempts)
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            guard let self, !self.stoppedIntentionally, self.process == nil else { return }
            self.start(sampleIntervalMs: self.sampleIntervalMs)
        }
    }

    private func handle(_ snapshot: MacmonSnapshot) {
        latest = snapshot
    }
}
