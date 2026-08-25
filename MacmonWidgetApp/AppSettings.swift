import Foundation
import Combine
import SwiftUI

/// User preferences shared by the menu bar item and the desktop window,
/// persisted in UserDefaults.
final class AppSettings: ObservableObject {
    static let shared = AppSettings()

    private enum Key {
        static let showMenuBarItem = "showMenuBarItem"
        static let showDesktopWindow = "showDesktopWindow"
        static let windowAlwaysOnTop = "windowAlwaysOnTop"
    }

    // Both surface toggles re-check reachability on every change: hiding the
    // window via the in-window "Hide window" button calls `orderOut`, which
    // sends the delegate no close callback at all, so guarding only there left
    // a path to an app with no menu bar item, no window, and no Dock icon —
    // killable only from Activity Monitor.
    @Published var showMenuBarItem: Bool {
        didSet {
            defaults.set(showMenuBarItem, forKey: Key.showMenuBarItem)
            ensureReachable()
        }
    }

    @Published var showDesktopWindow: Bool {
        didSet {
            defaults.set(showDesktopWindow, forKey: Key.showDesktopWindow)
            ensureReachable()
        }
    }

    @Published var windowAlwaysOnTop: Bool {
        didSet { defaults.set(windowAlwaysOnTop, forKey: Key.windowAlwaysOnTop) }
    }

    private let defaults: UserDefaults

    /// Injectable so tests can run against a throwaway suite instead of the
    /// user's real preferences.
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        // First run shows the desktop window and no menu bar icon: a window is
        // the surface a new user actually notices, and the window's ⋯ menu
        // carries every control (including "Show menu bar icon" and Quit), so
        // nothing is unreachable without it. These live in the registration
        // domain, which is never written to disk — so they apply only until the
        // user toggles something, and from then on their own choice is what
        // gets loaded on launch.
        defaults.register(defaults: [
            Key.showMenuBarItem: false,
            Key.showDesktopWindow: true,
            Key.windowAlwaysOnTop: false
        ])
        showMenuBarItem = defaults.bool(forKey: Key.showMenuBarItem)
        showDesktopWindow = defaults.bool(forKey: Key.showDesktopWindow)
        windowAlwaysOnTop = defaults.bool(forKey: Key.windowAlwaysOnTop)
        ensureReachable()
    }

    /// The app is an accessory (no Dock icon), so hiding both the menu bar item
    /// and the window would leave it running with no way to reach or quit it.
    /// Whenever the last surface goes away, force the menu bar item back.
    func ensureReachable() {
        if !showMenuBarItem && !showDesktopWindow {
            showMenuBarItem = true
        }
    }

    /// `@Published` emits on *every* assignment, even a no-op one. SwiftUI's
    /// `MenuBarExtra(isInserted:)` writes its binding back on scene updates, so
    /// binding it straight to the property spins update → publish → update.
    /// This binding drops writes that don't change the value, breaking the loop.
    var menuBarInsertedBinding: Binding<Bool> {
        Binding(
            get: { self.showMenuBarItem },
            set: { newValue in
                guard newValue != self.showMenuBarItem else { return }
                self.showMenuBarItem = newValue
            }
        )
    }
}
