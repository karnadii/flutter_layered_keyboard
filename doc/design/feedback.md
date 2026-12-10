# Design: haptics and sound

How `flutter_layered_keyboard` should answer touches with vibration and sound,
on keys and on the emulated devices.

Status: a plan. §1 is what exists in 0.4.0-dev.3, everything after it is not
implemented. Names can change.

## 1. What exists

- `KeyboardFeedback.perform(type, {key})` hears every interaction, and the
  keyboard calls nothing else. `KeyboardHapticFeedback` is the default, so
  **keys already vibrate**.
- **A rotary encoder, a wheel and a slider with steps already tick** once per
  detent.
- There is no sound. A host can add the system click by wrapping the interface,
  as the example does.
- `RumbleFeedback` takes the gamepad's rumble. Its default does nothing, so
  rumble from a host is lost on a phone.

Fixed in 0.4.0-dev.3, after the audit for this plan: silent suggestions, silent
touchpad gestures and sideways scrolling, ends that buzzed under a trembling
finger, and the detents of a fast turn merging into one buzz.

Still open, as it needs the event of §5 or a plugin:

- Every stepped control sends the same `wheelDetent` without saying which one,
  so nothing can give an encoder another tick than a slider.
- A fast turn calls the feedback once per detent instead of once with a count.
- Rumble has nowhere to go on a phone.

## 2. What platforms offer

Read from the engine of Flutter 3.50.2, `HapticFeedback` and `SystemSound`:

| Platform | Haptics                                              | Key click                 | Custom patterns              |
| -------- | ---------------------------------------------------- | ------------------------- | ---------------------------- |
| Android  | `View.performHapticFeedback`                         | System click effect       | `VibrationEffect`, plugin    |
| iOS      | Feedback generators                                  | System sounds 1306, 1157  | Core Haptics, plugin         |
| Web      | `navigator.vibrate`, 10 to 50 ms                     | None                      | On and off only              |
| macOS    | None                                                 | None, only the alert beep | Trackpad only, plugin        |
| Windows  | None                                                 | None, only the alert beep | None                         |
| Linux    | None                                                 | None, only the alert beep | None                         |

What follows from it:

- **On Android, Flutter's haptics obey the phone's touch vibration setting.** With
  it off nothing vibrates, also when the phone vibrates for calls, and nothing
  tells the app. Keyboards such as Gboard have a vibration switch of their own,
  so users expect a keyboard to vibrate anyway. Only a plugin with the `VIBRATE`
  permission can do that.
- **Names of strengths do not carry over.** On Android `lightImpact` is the
  virtual key effect, `mediumImpact` the *keyboard tap* and `heavyImpact` a
  context click, which need not feel stronger. A key should use the effect the
  platform has for keys, not a strength.
- **Android's `KEYBOARD_PRESS`, `KEYBOARD_RELEASE` and `SEGMENT_TICK` are out of
  reach of Flutter's API.** They need a plugin. `KEYBOARD_PRESS` and
  `KEYBOARD_RELEASE` exist since API 27, `SEGMENT_TICK` and
  `SEGMENT_FREQUENT_TICK` since API 34.
- **The web vibrates in Chromium on Android only.** Safari never had the API and
  Firefox removed it. It also needs a touch on the page first.
- **iOS mutes haptics while an app records sound**, unless the app allows them
  on its audio session. Voice input has to plan for that.
- A desktop has no motor. A key sound is the only answer there.

**Support:** Android and iOS fully, the web as far as the browser goes, desktops
with sound only. Nothing throws where a platform has no answer.

## 3. Principles

1. **The keyboard reports, the feedback decides.** Widgets and engines say what
   happened. Which motor or sample answers is never their business.
2. **One touch, one answer.** A press that also types, moves a layer and reaches
   a limit gives one pulse, the most important one.
3. **Ticks are lighter than presses, and continuous motion is silent.** A pointer
   that buzzes while it moves is noise, and drains the battery.
4. **The user's settings win, and the keyboard's own come first.** Following the
   phone is the default. A user who turns vibration on for the keyboard gets it
   even where the phone's touch vibration is off. That has to be their choice in
   the app, never the package's.
5. **Feedback comes on touch down.** A late click is worse than none. It must
   never delay or fail a key press.
6. **Never from the host's side of a password.** A hidden field gets the same
   sound for every key, so that listening does not tell Backspace from a letter.

## 4. What each control should do

H is haptic, S is sound. "Tick" is the lightest pulse.

| Control                     | Moment                                | H        | S     | Now              |
| --------------------------- | ------------------------------------- | -------- | ----- | ---------------- |
| Key                         | Down                                  | Key      | Click | H                |
|                             | Up                                    | Optional | Optional, for mechanical sounds | – |
|                             | Long press, hold starts               | Medium   | –     | H                |
|                             | Repeat                                | Tick     | Soft click | H           |
|                             | Another alternate, slide down reached | Tick     | –     | H                |
| Space, Backspace, Enter     | Down                                  | Key      | A sound of their own | H |
| Shift, layers, modifiers    | Down                                  | Key      | Modifier click | H       |
| Toolbar, panel, emoji       | Tap                                   | Key      | Click | H                |
| Suggestion                  | Picked                                | Key      | Click | H                |
| Spacebar trackpad           | Each character                        | Tick     | –     | H                |
| **Rotary encoder, wheel**   | Each detent, limited (§5)             | Tick     | Optional tick | H       |
| Knob, slider with steps     | Each step, and the ends               | Tick     | Optional tick | H       |
| Knob, slider without steps  | The ends only                         | Limit    | –     | H                |
| Radial menu                 | Opens, another item, chosen           | Medium, tick, key | Click when chosen | H |
| **Touchpad**                | Click and tap to click                | Key      | Click | H                |
|                             | Scroll detents, both axes             | Tick     | –     | H                |
|                             | Swipe or pinch recognised, drag lock  | Medium   | –     | H, as a press    |
|                             | Moving the pointer                    | –        | –     | –                |
| Pointing stick              | Press, each arrow                     | Key, tick for repeats | Click for a press | H |
|                             | Moving the pointer                    | –        | –     | –                |
| **Gamepad** button, D-pad   | Down, and each new direction          | Key      | Off by default | H       |
| Joystick                    | Rim reached, once until it leaves     | Limit    | –     | H                |
| Trigger                     | Its button point, its end once        | Key, limit | –   | H                |
| Gamepad                     | Rumble from the host                  | The pattern sent | – | **Discarded** |

**Encoders: yes, on every detent.** The tick is what makes a flat circle feel
like a knob. A fast turn plays at most one tick every 30 ms.

**Touchpads: only where a real one answers.** Clicks, recognised gestures and
scroll steps, never motion.

**Gamepads need two kinds that must not mix.** Feedback for the thumb says "you
hit the button". Rumble is the game's own, can last for seconds and has a
strength for each motor. While rumble plays, small pulses are dropped, since a
phone has one motor and they would cut the rumble into pieces.

## 5. The core

```dart
/// What happened, for feedback to answer.
class KeyboardFeedbackEvent {
  final KeyboardFeedbackType type;
  final KeyBinding? key;         // Its role picks the sound.
  final String? sensorId;        // Tells an encoder from a slider.
  final KeyboardSensor? sensor;
  final int count;               // Detents passed at once.
  final bool isObscured;         // A hidden field: one sound for all keys.
}

abstract interface class KeyboardFeedback {
  void perform(KeyboardFeedbackEvent event);

  /// Haptics and sounds side by side.
  static KeyboardFeedback all(List<KeyboardFeedback> parts);
}
```

- **One event with a `count`** replaces a loop of calls. The output plays one
  pulse per event, and at most one per 30 ms or so for ticks. The right number
  is found by feel on real phones.
- `KeyboardFeedbackType` gets `gesture`, `selection` and `threshold`, and
  `wheelDetent` becomes `detent`.
- **`KeyboardHapticFeedback` chooses by meaning.** A key uses the platform's
  keyboard effect, a detent its tick.
- **`SystemSoundFeedback`** plays Flutter's click, off by default as on phones.
  It answers on Android and iOS only, and needs no plugin.
- `KeyboardFeedbackSettings` holds what a settings page offers: haptics that
  follow the phone, are on with a strength, or off, sound on or off, volume, and a separate switch for sensors.
- A **per-key override**, `KeyBinding.feedback`, can silence or change one key.
- Changing the interface is a breaking change, made once, in 0.5.0.

Tests use a feedback that records events. Each row of §4 becomes a test that
presses the real widget.

## 6. Companion packages

The core keeps `flutter` and `collection` as its only dependencies.

**`flutter_layered_keyboard_sounds`**: custom key sounds.

- `KeyboardSoundPack` maps a role (letter, space, Backspace, Enter, modifier) and
  a side (down, up) to samples. Several samples per key and a little random pitch
  keep it from sounding like a machine.
- Samples are loaded and decoded before the first press. `flutter_soloud` covers
  Android, iOS, web, macOS, Windows and Linux.
- It mixes with the user's music, never stops it, and follows silent mode.
- Only samples recorded for the project or released as CC0 are bundled.

**`flutter_layered_keyboard_haptics`**: richer haptics for Android and iOS.

- On Android it can vibrate where the phone's touch vibration is off, when the
  settings of §5 say so. The core can only follow the phone.
- Android: the keyboard and segment effects, then `VibrationEffect` with
  amplitude where `hasAmplitudeControl` says so, then on and off.
- iOS: Core Haptics patterns with intensity and sharpness, and the feedback
  generators where Core Haptics is missing.
- `PhoneRumble` implements `RumbleFeedback`: the strong motor becomes a dull
  buzz, the weak one a sharp one, and one motor plays the stronger of the two.
  It always stops on `releaseAll`, on a lost connection and when the app pauses.
- Existing plugins such as `gaimon` and `vibration` cover parts of it. Try them
  before writing native code.

## 7. Phases

| # | Work                                                              | Size |
| - | ----------------------------------------------------------------- | ---- |
| 1 | Fix the faults the audit found (done in 0.4.0-dev.3)              | S    |
| 2 | Event object, limiter, choosing by meaning, settings, system click | M   |
| 3 | Haptics package: own switch and strength, then phone rumble       | M    |
| 4 | Sounds package with one click set                                 | M    |
| 5 | Mechanical sound packs, per-app pack files                        | S    |

Phase 1 and 2 need real phones: one with a good motor, one with a cheap one, and
an iPhone.

## 8. Open questions

- How long is the time from touch to click on a cheap Android phone with
  `flutter_soloud`? If it is more than about 50 ms, sounds need a native pool.
- Does the system click follow silent mode on iOS when it is sent outside a
  keyboard extension?
- Is the Mac's trackpad worth a plugin, when only its own clicks would feel it?

## Sources

- [HapticFeedbackConstants](https://developer.android.com/reference/android/view/HapticFeedbackConstants)
- [Android haptics UX foundation](https://source.android.com/devices/input/haptics/haptics-ux-foundation)
- [Vibration API implementation report](https://w3c.github.io/vibration/reports/implementation.html)
- [Haptics while recording on iOS](https://developer.apple.com/forums/thread/39543)
