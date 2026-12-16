# Architecture

## Layout

- `Sources/VolumixCore`: no AppKit, unit tested.
  - `AppVolume.swift`: one app's slider and mute state, the squared volume curve, and the saved settings.
  - `AppGrouping.swift`: groups audio processes under the app that owns them.
  - `GainRenderer.swift`: the real-time copy from tap to output with a gain ramp.
  - `PropertyListeners.swift`: adds and removes Core Audio property listeners.
- `Sources/Volumix`: the app.
  - `VolumixApp.swift`: entry point, the menu bar item, and `--list`.
  - `Mixer.swift`: the observable model. Watches Core Audio, keeps one `AppTap` per turned-down app.
  - `AppTap.swift`: one app's tap, aggregate device and I/O callback.
  - `CoreAudioObjects.swift`: typed property readers and the output device.
  - `SystemLookups.swift`: finding the app that owns a process, and the audio capture permission.
  - `MenuView.swift`: the menu's SwiftUI view.

## How an app's sound is turned down

macOS has no per-app volume, so Volumix takes the app's sound and plays it back quieter:

1. **Tap.** `AudioHardwareCreateProcessTap` with a `CATapDescription` that covers every process of the app (a stereo mixdown, private, `muteBehavior = .muted`). From now on the app's sound no longer reaches the speakers directly.
2. **Aggregate device.** A private aggregate device made of the system output device plus the tap, with the output device as clock and drift compensation on the tap.
3. **I/O callback.** An IOProc on the aggregate device reads the tap's buffers, multiplies them by the gain and writes them to the output device's buffers (`GainRenderer`).

Apps at 100% (and not muted) have no tap at all. When a slider returns to 100%, the tap is destroyed and the app plays directly again.

The aggregate's I/O runs only while the app is playing (`kAudioProcessPropertyIsRunningOutput`). A running audio device keeps the hardware awake and can stop the Mac from sleeping, so a turned-down app that sits idle costs nothing. The tap stays in place while idle, which keeps the app muted at the source, so when it starts playing you hear silence for a moment, never a burst at full volume.

## Gain on the real-time thread

The slider writes the target gain into an `Atomic<UInt32>` (the float's bit pattern). Each I/O cycle reads it and ramps linearly from the last cycle's gain to it across the buffer, so dragging a slider doesn't click. `GainRenderer` takes no locks and allocates nothing.

The aggregate's input buffers start with the output device's own inputs (a USB audio interface has a microphone stream, for example) and end with the tap's stereo stream. `AppTap` counts the aggregate's input streams and skips all but the last one, so a microphone never leaks into the output.

## Grouping processes into apps

Core Audio reports processes (`kAudioHardwarePropertyProcessObjectList`), not apps. Browsers and Electron apps play sound from helper processes, and Safari's comes from WebKit content processes. For each process, Volumix finds the owning app in this order:

1. The **responsible process** from `responsibility_get_pid_responsible_for_pid`, the libsystem SPI Activity Monitor uses. It maps a Chrome renderer to Chrome and WebKit content to Safari.
2. The process itself, if it's a regular or menu bar app.
3. The running app whose bundle ID is the longest dotted prefix of the process's bundle ID (`com.google.Chrome.helper` → `com.google.Chrome`).

Processes whose owner has the `.prohibited` activation policy (background daemons) are left out.

## Reacting to changes

`Mixer` listens on the main queue for:

- the process list, and each process's "is running output" flag → refresh the list and start or stop I/O;
- the default output device, and its sample rate and stream layout → tear down every tap and rebuild on the current device.

Listeners go through `PropertyListeners`, which uses Core Audio's function-pointer API. Don't switch it to the block API: Swift makes a new block for each call, so removing a listener silently does nothing and the old ones pile up, leaking memory and still firing.

Bursts of notifications are coalesced into one refresh. Each tap remembers the process IDs and device UID it was built for (`TapKey`); if either changes, it's rebuilt.

## Permission

Taps need the System Audio Recording permission (`NSAudioCaptureUsageDescription` in `Info.plist`). Without it a tap delivers silence, and since the tap mutes the app, the app would go silent. So before creating any tap, Volumix checks the permission through TCC's `TCCAccessPreflight` and asks once with `TCCAccessRequest`. If it's denied, nothing is tapped and the menu shows a banner. If the SPI is missing, Volumix trusts the request's answer.
