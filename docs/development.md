# Development

Volumix is Swift 6 and SwiftUI, built with Swift Package Manager and Xcode's toolchain, with no Xcode project. The rules in `AGENTS.md` at the repository root apply to everyone working on it, and the code layout and how sound flows through a tap are in [architecture.md](architecture.md).

## Getting set up

You need Xcode (for its Swift toolchain and SDK) and [just](https://github.com/casey/just). Work in VS Code or any editor and build from the command line.

```bash
just build          # compile (debug)
just test           # run the VolumixCore tests
just list           # print the apps Volumix sees, then exit (no taps, no menu bar icon)
just screenshot     # render docs/images/menu.webp from sample apps (no window, no taps)
just run            # build a debug Volumix.app and open it
just run-attached   # same, with logs in the terminal
just install        # release build into ~/Applications, then open it
just bundle debug   # build build/Volumix.app only (default: release)
just icons          # regenerate Resources/icon.icns from assets/icon.svg
just fmt            # format with swift-format
just clean          # delete .build and build
```

Recipes call `xcrun swift`, Xcode's toolchain. A toolchain installed with swiftly can fail against the current macOS SDK, so don't use bare `swift`.

**Running the app changes how your other apps sound** once you move a slider, and the first tap shows a permission prompt. Unit tests and `just list` don't change any sound; the listener test briefly creates an empty audio device that only the test process can see.

## Checking your work

Run both after every change:

```bash
just build   # compile with strict Swift 6 concurrency checks
just test    # volume curve, app grouping, gain renderer and listeners
```

Changes to the volume curve, app grouping or `GainRenderer` belong in `VolumixCore` with a test in `Tests/VolumixCoreTests`. `just list` is the quickest way to check grouping against the apps running on your Mac.

## Screenshot

The README screenshot is drawn by the app itself, not captured from the screen, so it never shows the apps on your Mac. `just screenshot` runs `Volumix --screenshot`, which fills the menu with a fixed set of built-in Apple apps (Books, FaceTime, Messages, Music, Podcasts, Safari, TV) at sample volumes, renders it offscreen at 2x without showing a window or touching Core Audio, and converts it to `docs/images/menu.webp` (needs `cwebp`: `brew install webp`). Change the sample apps and volumes in `Sources/Volumix/Screenshot.swift`, and rerun it whenever the menu changes.

## App icon

`assets/icon.svg` is three white mixer faders on a blue-to-violet tile, on Apple's 1024 icon grid (an 824-unit tile at 100,100 with a transparent margin). After editing it, run `just icons` (needs Inkscape: `brew install --cask inkscape`). `Resources/icon.icns` is committed so builds don't need Inkscape.

## Signing

`scripts/bundle.sh` signs with the hardened runtime and `Resources/Volumix.entitlements` (audio input), using the first Apple Development or Developer ID identity in your keychain, or ad-hoc (`-`) if there isn't one. Override with `SIGN_IDENTITY="…" just install`.

The System Audio Recording permission is tied to the signature. With ad-hoc signing every rebuild looks like a new app, so macOS may ask again, and the login item may need switching off and on.
