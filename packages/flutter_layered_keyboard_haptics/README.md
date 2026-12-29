# flutter_layered_keyboard_haptics

[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

Haptic pulses for
[`flutter_layered_keyboard`](https://github.com/karnadii/flutter_layered_keyboard)
with a switch and a strength of their own, on Android and iOS.

The core's haptics follow the phone: on Android they use the system's
touch feedback, so they stop where the phone's touch vibration is off.
This companion answers key events with a motor of its own. In one mode it
vibrates also there, and a strength setting says how hard.

> **Pre-1.0.** The API may still change in breaking ways. This package is
> developed beside the core and depends on a pre-release of it.

## Install

```sh
flutter pub add flutter_layered_keyboard_haptics:^0.2.0-dev.1
```

It publishes `KeyboardVibrationFeedback`, a `KeyboardFeedback` for the
core, and `KeyboardVibrationCapabilities`. On Android it needs the `VIBRATE`
permission, which its manifest already declares.

## Use

```dart
import 'package:flutter_layered_keyboard/flutter_layered_keyboard.dart';
import 'package:flutter_layered_keyboard_haptics/flutter_layered_keyboard_haptics.dart';

LayeredKeyboardInput(
  feedback: const KeyboardVibrationFeedback(
    mode: KeyboardVibrationMode.always,
    strength: 0.7,
  ),
  child: child,
);
```

Or give it to a `LayeredKeyboard` you drive yourself. It takes the place of
the core's haptics. For clicks as well, or for the core's settings page,
combine the two:

```dart
feedback: settings.toFeedback(
  haptics: const KeyboardVibrationFeedback(strength: 0.7),
),
```

## Modes

| Mode | Android | iOS |
| --- | --- | --- |
| `followSystem` (default) | The system's key effects (`KEYBOARD_PRESS`, `SEGMENT_TICK` and their older forms), so the phone's touch vibration setting governs. | Feedback generators. |
| `always` | Vibration pulses of its own, also where touch vibration is off. | The same as `followSystem`: iOS has no public way around its own switch. |
| `off` | Nothing. | Nothing. |

A key press is a short full pulse, a detent or a cursor move a lighter tick, and
a long press, a modifier, a gesture or a deleted word a longer one; a release
gets nothing. Detents answer at most once per 30 ms, as in the core.

`strength` goes from 0 to 1, and zero is silent in every mode. What it does in
between depends on the phone:

| | Android | iOS |
| --- | --- | --- |
| `followSystem` | Nothing: Android has its own intensity for touch vibration. Hide a strength slider here. | How hard each pulse hits. |
| `always` | How hard each pulse hits, or how long it lasts on a phone without amplitude control. | How hard each pulse hits. |

On Android the `always` pulses carry the media vibration usage, which the
phone governs separately from touch vibration: a phone with touch
vibration off but a normal media intensity still feels them. That is the
user turning vibration on for the keyboard in your app, which is their
choice to offer and yours to make. Follow the system, or offer the
choice, rather than deciding for them.

## Capabilities

For a settings page, `KeyboardVibrationCapabilities.load()` reports whether the
phone has a motor, whether its strength can be set, and whether touch
vibration is on (null where the platform does not say). On iOS the
flags reflect whether the hardware supports haptics; the touch setting is
unknown:

```dart
final capabilities = await KeyboardVibrationCapabilities.load();
```

## Example

In `example/`: pick a mode, slide the strength, read the capabilities,
and type. To feel the difference, turn off touch vibration in the
phone's sound settings: `Follow system` goes quiet, `Always` keeps
vibrating on Android.

## Platforms

Android 7 (API 24) and iOS 13 or newer. Elsewhere, and on the web, the feedback
does nothing, and a missing plugin never breaks typing.
