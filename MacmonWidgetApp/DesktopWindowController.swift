import AppKit
import SwiftUI

/// Owns the optional desktop window.
///
/// Managed with AppKit rather than a SwiftUI `Window` scene: this is an
/// accessory (LSUIElement) app, so showing/hiding on demand, restoring the
/// saved frame, and switching the window level are all more predictable here
/// than through scene restoration.
@MainActor
final class DesktopWindowController: NSObject, NSWindowDelegate {
    private var window: NSWindow?
    private let runner: MacmonRunner
    private let settings: AppSettings

    init(runner: MacmonRunner, settings: AppSettings) {
        self.runner = runner
        self.settings = settings
        super.init()
    }

    func show() {
        let window = window ?? makeWindow()
        self.window = window
        applyLevel(alwaysOnTop: settings.windowAlwaysOnTop)
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func hide() {
        window?.orderOut(nil)
    }

    func applyLevel(alwaysOnTop: Bool) {
        window?.level = alwaysOnTop ? .floating : .normal
    }

    private func makeWindow() -> NSWindow {
        // The SwiftUI content declares a definite size, so the window is sized
        // from it and left non-resizable — that keeps NSHostingView's layout
        // unambiguous rather than negotiating against a resizable frame.
        let hosting = NSHostingView(
            rootView: DesktopWindowView(runner: runner, settings: settings)
        )
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: hosting.fittingSize),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "MacmonWidget"
        window.contentView = hosting
        window.delegate = self
        window.isReleasedWhenClosed = false
        window.center()
        // Applied after center() so a previously saved frame wins over centering.
        window.setFrameAutosaveName("MacmonDesktopWindow")
        return window
    }

    /// Closing via the red button is the same intent as unchecking the toggle.
    ///
    /// Deliberately `windowShouldClose` and not `windowWillClose`: AppKit also
    /// closes the window while the app terminates, and `windowWillClose` cannot
    /// tell that apart from the user closing it. Quitting in window mode
    /// therefore used to persist `showDesktopWindow = false` — and, through the
    /// reachability guard, `showMenuBarItem = true` — so the app came back in
    /// menu bar mode on every relaunch, having silently overwritten the user's
    /// choice on the way out. `windowShouldClose` is only sent for a
    /// user-initiated close, never for a programmatic one or for termination.
    ///
    /// Returns false because hiding runs through the settings sink, which calls
    /// `orderOut` — the same single path as the "Hide window" menu item.
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        settings.showDesktopWindow = false
        return false
    }
}
