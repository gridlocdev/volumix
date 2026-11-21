# Volumix glossary

Volumix is a macOS menu bar app that sets a separate **volume** for each **app** by routing its sound through a **tap**.

## Language

### In the menu

**App**:
One row in the menu: a user-facing application and every **audio process** it owns, named and keyed by the application's bundle ID. `AudioApp` in the code.
_Avoid_: client, source, program

**Volume**:
An **app**'s slider position, from 0% to 100%, as the menu shows it. `level` in the code (`AppVolume.level`, 0 to 1).
_Avoid_: level (outside the code), loudness

**Mute**:
An **app** state that silences it without changing its **volume**; the menu shows **Muted** in place of the percentage.
_Avoid_: off, silenced

**Playing**:
An **app** with at least one **audio process** sending sound right now; the menu marks it with a waveform.
_Avoid_: active, running

**Turned down**:
An **app** whose **volume** is below 100% or that is **muted**. Only turned-down apps get a **tap**; the rest are left alone.
_Avoid_: modified, custom, adjusted

**Output device**:
The system's current sound output (speakers, headphones, AirPods), named at the top of the menu. Volumix always plays to it.
_Avoid_: output, speaker, sink

### Under the hood

**Audio process**:
One process that has opened an audio connection, as Core Audio lists it. Several can belong to one **app**. `AudioProcess` in the code.
_Avoid_: client, helper (for the general case)

**Owner**:
The **app** an **audio process** belongs to, found through its responsible process, then its own bundle, then a bundle-ID prefix. `AppOwner` in the code.
_Avoid_: parent, host

**Tap**:
A muted Core Audio process tap on all of one **app**'s **audio processes**, plus the private aggregate device that plays the tapped sound to the **output device** at the **app**'s **gain**. `AppTap` in the code.
_Avoid_: hook, route, filter

**Gain**:
The number each sample is multiplied by: the **volume** squared, 1 at 100% and 0 when **muted**. Never shown in the menu.
_Avoid_: volume (for the multiplier), amplitude

## Relationships

- An **app** owns one or more **audio processes**, and each **audio process** has at most one **owner**.
- A **turned down** **app** has exactly one **tap**; an **app** at 100% and not **muted** has none.
- A **tap** plays to one **output device**; when the **output device** changes, every **tap** is rebuilt.
- An **app**'s **gain** is computed from its **volume** and **mute**.

## Flagged ambiguities

- "Volume" was used for both the slider position and the number samples are multiplied by. Resolved: the slider position is the **volume**, the multiplier is the **gain**, and the code's `level` is the **volume**.
