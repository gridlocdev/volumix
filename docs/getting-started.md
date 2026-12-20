# Getting started

There are no prebuilt downloads yet, so you build Volumix from source with one command.

## What you need

- macOS 15 or later. Process taps arrived in macOS 14.2, but Volumix also uses Swift's `Atomic`, which needs 15.
- Xcode, for its Swift toolchain, and [just](https://github.com/casey/just).

## Run it from source

```bash
just install   # release build into ~/Applications/Volumix.app, then open it
```

A slider icon appears in the menu bar. Volumix has no Dock icon and no windows; everything happens in its menu. To update, pull the latest code and run `just install` again.

## First run

Click the menu bar icon to see every app that's using audio, then drag one app's slider down while it plays. The [features](features.md) page explains everything in the menu.

## The permission prompt

The first time you turn an app below or above 100%, macOS asks to allow **System Audio Recording** for Volumix. Volumix needs it to take an app's sound, change its volume and play it back out. It doesn't record or save anything and has no network code.

If you deny it, Volumix leaves every app alone and shows a button to open **System Settings → Privacy & Security → Screen & System Audio Recording**, where you can allow it later.

## Starting at login

Tick **Launch at login** in the menu. Volumix must be signed for this to stick; see [Signing](development.md#signing).

## Where your settings live

Saved volumes are kept in the app's preferences, under the bundle ID `dev.gridloc.volumix`. Nothing else is stored.

## Uninstalling

Quit Volumix from its menu, then delete `~/Applications/Volumix.app`. Quitting removes all its taps, so every app plays at full volume again. To forget saved volumes too:

```bash
defaults delete dev.gridloc.volumix
```
