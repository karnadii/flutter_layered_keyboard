# Design: typing letters on a phone keypad

How a 12-key keypad, as on an old Nokia, should type letters.

Status: a plan. Nothing here is implemented. Names can change.

## 1. Why pressing 2 twice types 22 today

`PhoneKeymap` is a dial pad for phone numbers. There, 2 pressed twice has to be
`22`, and the letters on its keys are only captions, as on every phone's dialler.
That stays as it is.

Typing words on such a keypad is **multi-tap**. It is another way of typing for
text fields, so it gets a keymap of its own.

## 2. How multi-tap works

Each key has three or four letters. Press it once for the first, twice for the
second, three times for the third:

| Key | Letters  | Key | Letters | Key | Letters    |
| --- | -------- | --- | ------- | --- | ---------- |
| 1   | `. , ? !` | 2   | `a b c` | 3   | `d e f`    |
| 4   | `g h i`  | 5   | `j k l` | 6   | `m n o`    |
| 7   | `p q r s` | 8   | `t u v` | 9   | `w x y z`  |
| `*` | Symbols  | 0   | Space   | `#` | Upper and lower case |

- The letter shows at once and changes in place while the same key is pressed.
  After the last letter comes the digit, then the first letter again.
- **A letter is settled** by pressing any other key, or by waiting about a
  second.
- Two letters of the same key in a row need that wait, or the → key.
- **Holding** a key types its digit.
- `#` goes through `abc`, `Abc`, `ABC` and `123`.

Writing "hello":

| Letter | h  | e  | l   | wait | l   | o   |
| ------ | -- | -- | --- | ---- | --- | --- |
| Press  | 44 | 33 | 555 | …    | 555 | 666 |

`*`, `0`, `#` and holding for digits follow the
[Nokia 3310 guide](https://hmd.com/en_int/support/nokia-3310-user-guide/write-text).
Phones differed in the order of the punctuation and in how long they waited, so
both are settings.

## 3. Is it an IME?

Not a separate one. An IME belongs to the system; this is a step inside the
keyboard, between a key and the text. The package has the parts already:
`InputComposer`, and a `TextTarget` that can show text as still being composed.

It cannot be a `WordComposer`. Those are skipped in passwords and other fields
where words must not be touched, and multi-tap has to work there, since without
it a password could not have letters.

## 4. Design

- **An action that carries its characters:**

  ```dart
  KeyBinding(
    action: KeyboardAction.multiTap(['a', 'b', 'c', '2']),
    label: '2',
    caption: 'ABC',
    alternates: [KeyAlternate(action: KeyboardAction.character('2'))],
  )
  ```

  The controller reports it like any key and still holds no text.
- **`MultiTapStage`**, a stage of `InputComposer` before the word stage. It keeps
  the key, the position in its characters and a timer. The current letter is
  composing text. Another key, the timer, a moved cursor, another field or an
  outside edit settles it, and the settled letter goes on to the word stage, so
  suggestions and capitals keep working.
- `multiTapTimeout` on the controller, one second at first. With a screen reader
  it is longer, and each new letter is spoken.
- **`KeypadTextKeymap`** with `abc`, `123` and symbol layers. `#` uses the Shift
  states the controller has, so automatic capitals need nothing new.
- **What the user sees:** the letters of the pressed key with the current one lit,
  in the press preview.
- **Passwords:** no composing text, as some platforms would show it. The letter
  is replaced in the target instead.
- **Undo** takes a settled letter as one step.
- **On an emulated keyboard** a computer cannot take back a shown letter, so the
  key is sent once, when the letter settles.
- A number field gets digits directly, and a phone number field keeps its dial
  pad.

## 5. Predictive text, later

Each key is pressed once, and a dictionary finds the words: 43556 is "hello".
It needs the correction engine and word lists from the roadmap, and one key to
go through words with the same digits. T9 is a brand, so the feature is called a
predictive keypad.

## 6. Phases

| # | Work                                                        | Size  | Needs             |
| - | ----------------------------------------------------------- | ----- | ----------------- |
| 1 | Action, stage, timer and tests                              | M     | composer          |
| 2 | Keymap, preview of the letters, example page                | S     | 1                 |
| 3 | Letters of other languages, as data                         | S     | 2                 |
| 4 | Predictive keypad                                           | L     | correction engine |

Tests press the real keys with a fake clock: cycling, settling by time and by
another key, the same key twice, case, holding for a digit, a moved cursor in
the middle of a letter, passwords, and the emulated keyboard.
