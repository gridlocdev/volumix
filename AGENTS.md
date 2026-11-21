# volumix

macOS menu bar app (SwiftPM, no Xcode project, `LSUIElement`) that sets each app's volume with Core Audio process taps. See README.md, and docs/architecture.md for how it works.

- Build with `xcrun swift build` / `just …`, never bare `swift` (swiftly toolchain breaks on the current SDK).
- Swift 6 strict concurrency: `Mixer`, `AppTap`, `PropertyListeners` and the lookups in `SystemLookups.swift` are `@MainActor`. Core Audio listeners run on the main queue and use `MainActor.assumeIsolated`.
- Volume math, app grouping and the real-time `GainRenderer` live in `VolumixCore` (no AppKit) so they stay unit-testable; add tests there for changes to them.
- `GainRenderer` and `GainControl.render` run on the real-time I/O thread: no allocation, locks, Objective-C or Swift arrays there.
- An app is tapped only while its volume isn't 100% or it's muted. The tap mutes the app, so its aggregate device must run whenever the app plays; I/O stops while the app is quiet.
- Two SPIs are looked up at runtime: `responsibility_get_pid_responsible_for_pid` (helper → app) and TCC's `TCCAccessPreflight`/`TCCAccessRequest` (System Audio Recording permission). Both have fallbacks.
- Running the app changes how real apps sound and shows a permission prompt; ask before launching it to test. `just list` (`Volumix --list`) prints the grouping headlessly with no taps, and `just screenshot` (`Volumix --screenshot`) renders the README image from sample apps with no window.
- Docs live in `docs/` as lowercase kebab-case pages, listed in `docs/README.md`. Keep the root README short.
- Use the terms in [GLOSSARY.md](GLOSSARY.md) in code, docs and commit messages, and add a term there when a new concept appears.
