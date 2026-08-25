# Architecture

Notes on the decisions that aren't obvious from reading the code. Most of them
exist because of a platform constraint that cost real debugging time.

## Process layout

```mermaid
flowchart LR
    subgraph host["MacmonWidgetApp — unsandboxed"]
        runner["MacmonRunner"]
        macmon["macmon pipe -s 2000"]
        ui["Menu bar + desktop window"]
    end

    macmon -->|NDJSON on stdout| runner
    runner --> ui
```

A single unsandboxed process owns the `macmon` subprocess and both UI
surfaces. `macmon` reads `powermetrics`, which requires the process to be
unsandboxed — so the app has `com.apple.security.app-sandbox: false` — and
because there's only one process, `MacmonRunner` can hand parsed snapshots
straight to the UI in memory with no IPC, shared file, or App Group involved.

## Refresh cadence

`macmon` samples every 2s (`macmon pipe -s 2000`), and both the menu bar
popover and the desktop window observe `MacmonRunner.latest` directly via
Combine, so they update on every sample with no throttling.

## Supervising `macmon`

`MacmonRunner` treats the subprocess as unreliable. Three details matter:

**Termination handlers are matched by identity.** `Process.terminate()` is
asynchronous, so after a manual restart the *old* process's handler can fire
when a *new* one is already live. Acting on it cleared the new process's state
and scheduled a duplicate launch, orphaning a running `macmon` on every restart.
The handler now checks `process === finished` and ignores stale callbacks.

**Each launch gets its own `LineBuffer`.** `macmon` emits NDJSON, but a pipe
hands over whatever bytes are ready, so lines arrive split at arbitrary
boundaries. The buffer is created per launch and captured by that launch's
readability handler: a partial line left behind by a dead process cannot bleed
into the next one, and two handlers can never share state.

**EOF must stop the handler.** When the write end closes, the descriptor stays
readable forever with zero bytes. Leaving the handler installed spins GCD in a
tight loop and pins a core — the handler clears itself on an empty read.

`stderr` goes to `FileHandle.nullDevice` rather than an unread `Pipe()`, which
would eventually block `macmon` on a full pipe buffer.

Backoff is `2, 4, 8, 16, 30…` seconds, and the counter resets only after a
launch survives 30s — resetting on *launch* meant a crash loop retried every
two seconds forever.

## The desktop window

It is an `NSWindow` built in `DesktopWindowController`, not a SwiftUI `Window`
scene. In an accessory (`LSUIElement`) app, showing and hiding on demand,
restoring a saved frame and switching the window level are all far more
predictable through AppKit than through scene restoration.

**Reachability invariant.** With no Dock icon, hiding both the menu bar item and
the window leaves the app running and unreachable. The guard lives in
`AppSettings`, on the `didSet` of both toggles — not in the window delegate,
because the in-window "Hide window" button calls `orderOut`, which sends the
delegate no close callback at all.

**Closing is `windowShouldClose`, not `windowWillClose`.** Clicking the red
button means "hide the window", so the delegate persists
`showDesktopWindow = false`. Hanging that off `windowWillClose` looks right and
is wrong: AppKit also closes windows while the app terminates, and
`windowWillClose` cannot tell the two apart. Quitting in window mode therefore
wrote `showDesktopWindow = false` on the way out — and the reachability guard
turned the menu bar item back on — so the app relaunched in menu bar mode every
time, having quietly overwritten the setting the user had chosen. Since the
overwrite happened during termination it left no trace to notice while the app
was up. `windowShouldClose` is sent only for a user-initiated close, never for a
programmatic `close()` or for termination, so the intent is unambiguous there.
It returns `false` and lets the settings sink call `orderOut`, keeping "hide the
window" on the single path the "Hide window" menu item already uses.

## First-run defaults

A fresh install starts with the window visible and the menu bar item off. With
no Dock icon and no window, a first launch would otherwise put the entire app
behind a menu bar glyph the user has no reason to look for; the window's `⋯`
menu carries every control, so nothing is unreachable without the icon.

These defaults go through `UserDefaults.register(defaults:)`, whose registration
domain is never written to disk. Two consequences, both load-bearing:

- Nothing is persisted until the user actually toggles something, so "never
  chose" stays distinguishable from "chose exactly these values" — changing the
  first-run defaults later still reaches existing installs that never touched
  the settings.
- The plain `showMenuBarItem = defaults.bool(…)` assignments in `init` must stay
  plain assignments. Swift does not run `didSet` for a property assigned inside
  its own initializer (this holds for `@Published` too), which is exactly what
  keeps loading a value from being indistinguishable from writing one back.
  `AppSettingsTests` asserts the persistent domain is still empty after init —
  note that `object(forKey:)` searches the registration domain and cannot see
  the difference, so the test reads `persistentDomain(forName:)`.

## Layout pitfall: `GeometryReader` inside `NSHostingView`

`MeterBar` uses a full-width capsule with `scaleEffect(x:anchor:.leading)`
rather than a `GeometryReader` measuring its parent.

`GeometryReader` has no intrinsic width — it accepts whatever it is given.
`NSHostingView` (used by the desktop window) does the opposite: it *asks*
SwiftUI for a fitting size. With a `GeometryReader` in the tree there is no
fixed point to settle on, and the layout negotiation pinned the main thread —
a spinning beachball with blank rows. `scaleEffect` is a render-time transform
that needs no measurement, so it's safe inside `NSHostingView`.

## Testing seams

The concurrency-sensitive parts are deliberately extracted as pure units so
they can be tested without launching processes or building views:

- `LineBuffer` — line framing across chunk boundaries.
- `MacmonRunner.restartDelay(forAttempt:)` — backoff schedule.
- `AppSettings(defaults:)` — takes its `UserDefaults`, so tests run against a
  throwaway suite instead of real preferences.

Two things resist that treatment, because they only exist once there is a real
window and a real AppKit shutdown — `DesktopWindowController` is not in the test
target, so both are verified by observation:

- **The process-identity guard.** Run the app, trigger restarts, and confirm
  `pgrep -f 'macmon pipe'` stays at exactly one.
- **Mode persistence across a quit.** Launch in window mode, quit with
  `osascript -e 'quit app "MacmonWidget"'`, and confirm `showDesktopWindow` is
  still `1` in `defaults read com.papalma.macmonwidget`. Use a real quit, not
  `pkill`: SIGTERM skips AppKit's shutdown path, which is precisely where the
  `windowWillClose` bug above lived. Nothing is observable while the app runs —
  it wrote the wrong value only on the way out — so this check is the only thing
  standing between that bug and a re-release.
