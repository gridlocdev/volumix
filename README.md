# Volumix

Volumix is a volume mixer for each app on your Mac. It sits in the menu bar and gives every app that plays sound its own slider and mute button, so you can turn a video call down without touching your music.

<p align="center">
  <img src="docs/images/menu.webp" width="320" alt="The Volumix menu, titled Volumix with MacBook Pro Speakers as the output device. Seven apps are listed alphabetically, each with its icon, a speaker button, a volume slider and a percentage: Books at 100%, FaceTime at 80% and playing, Messages at 35%, Music at 55% and playing, Podcasts muted with its slider at zero, Safari at 100% and playing, and TV at 100%. A small blue waveform marks the three apps that are playing. At the bottom are a Launch at login checkbox and Reset and Quit buttons.">
</p>

- **One slider per app.** Browser helpers and Electron processes are grouped under the app you know, so Chrome is one row, not six.
- **No driver.** It uses the process taps built into macOS, so there's nothing to install in the system and no admin password.
- **Hands off by default.** Apps at 100% aren't touched at all, and an app you've turned down only costs anything while it's actually playing.

## Getting started

There are no downloads yet. With macOS 15 or later, Xcode and [just](https://github.com/casey/just), one command builds Volumix, puts **Volumix.app** in `~/Applications` and opens it:

```bash
just install
```

The first time you turn an app down, macOS asks for **System Audio Recording** permission; nothing is recorded or saved. See [Getting started](docs/getting-started.md) for requirements and more.

## Learn more

- [Features](docs/features.md) · [Troubleshooting](docs/troubleshooting.md)
- [All documentation](docs/README.md) · [Working on the code](docs/development.md)

## License

[MIT](LICENSE)
