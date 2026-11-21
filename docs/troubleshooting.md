# Troubleshooting

## An app isn't listed

Volumix lists apps that have opened an audio connection, so an app may only appear once it has played something. Background system services (Siri's speech daemons, `coreaudiod` and the like) are left out on purpose. Run `just list` to see what Volumix sees, including the processes it skipped.

## An app went silent

A turned-down app is muted at the source and played back through Volumix. If that path breaks, the app goes quiet:

- **Permission was turned off.** Volumix shows a banner; allow it again in System Settings.
- **The app plays to a specific device** instead of the system output. Volumix always plays to the system output device, so pick that device as the system output, or set the app back to 100%.
- **Something else went wrong.** Volumix shows the Core Audio error in red under the header. Setting the app back to 100% removes its tap and its sound goes back to normal. Quitting Volumix does the same for every app.

## A short blip when an app starts

When an app you've turned down starts playing, Volumix starts its audio path a moment later. The app is muted in between, so you may lose the first few milliseconds of sound, but you never hear it at full volume.
