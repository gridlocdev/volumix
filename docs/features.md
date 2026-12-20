# Features

Volumix lives in the menu bar. Click its slider icon to open the menu: a list of apps with a volume slider each, the current output device at the top, and a few controls at the bottom.

## The app list

Every app that has opened an audio connection is listed alphabetically, with its icon and name. A small waveform next to the name means the app is playing sound right now. The order doesn't change when apps start and stop playing, so a row doesn't move while you're dragging its slider.

Each row is one app as you know it, not one process. Browsers and Electron apps play sound from several helper processes, and Safari's sound comes from WebKit processes; Volumix puts all of them under the app that owns them, so Chrome is one row. Background system services such as Siri's speech daemons are left out.

If nothing has opened audio yet, the menu says **No apps are using audio right now.**

## Volume and mute

Drag an app's slider to set its volume. The number on the right is the slider position, from 0% to 200%. The notch in the middle is 100%, where the app plays untouched, and a slider dragged close to it snaps onto it. Above 100% Volumix boosts the app. The slider is squared, so it is even in decibels around the notch: 50% plays the sound at a quarter of its strength (about 12 dB quieter, which sounds roughly half as loud) and 200% at four times its strength (about 12 dB louder). Loud sounds boosted past full scale clip and distort.

Click the speaker next to the slider to mute the app; the number changes to **Muted**. Click it again, or drag the slider up, to unmute.

An app at 100% and not muted is left completely alone: Volumix doesn't touch its sound at all. Volumix only steps in once you turn an app down or up, and while that app is quiet it costs nothing.

## Saved volumes

Volumes are saved per app and come back the next time that app plays, including after you quit Volumix or restart the Mac. **Reset** puts every app back to 100% and forgets the saved volumes. It's greyed out when every app is already at 100%.

## Output device

The name of the system output device, such as **External Headphones** or your AirPods, is shown at the top of the menu. Volumix always plays turned-down apps to that device. When you switch outputs, or the device changes its sample rate, Volumix moves every turned-down app to the new setup on its own.

## Permission

Turning an app down needs the **System Audio Recording** permission. Volumix asks the first time you move a slider below 100%. If the permission is missing, Volumix leaves every app at its normal volume and shows a banner with an **Open Privacy Settings** button. See [The permission prompt](getting-started.md#the-permission-prompt).

## Launch at login

Tick **Launch at login** at the bottom of the menu to start Volumix when you log in. **Quit** closes Volumix and puts every app back to its normal volume.
