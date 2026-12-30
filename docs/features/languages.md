# Languages

![The language picker, where every language has its own word for what the pet says](../languages.png)

## Purpose

The app speaks the language of the computer, and people can add one that is missing.

## Code paths

| What | Where |
|---|---|
| The texts | `Languages/*.json` |
| The check for mistakes | `Languages/check.py`, run by `.github/workflows/languages.yml` |
| Loading and choosing on the Mac | `Sources/Lang.swift` |
| Loading and choosing on Windows | `windows/Lang.cs` |
| The picker | `LanguagePicker` in `Sources/Play.swift`, `Languages` in `windows/Studio.cs` |

## How it works

- Shipped, in the order of the picker: ភាសាខ្មែរ (Khmer), English, Français, 한국어 (Korean) and 简体中文 (Simplified Chinese). Languages that people add are sorted in by name after English.
- The app follows the computer. The speech bubble at the top of the window changes it. The bubble says what your pet says: "MEOW!" for a cat, "WOOF!" for a dog, or your own word.
- **Create a language…** saves a file to translate, and **Add a language…** puts it in the app right away. [How to translate](../../Languages/README.md) explains the rest.
- A text that is missing is shown in English.
- A key that ends in `.mac` or `.windows` wins on that system.
- Khmer is shown in the font Nokora. Where that isn't installed it is Hanuman, and then the Khmer font of the computer.
- An added language is copied to the `Languages` folder next to the app's settings.

## Limits

- On the Mac the tooltips, and on both systems the message boxes, are drawn by the system in its own Khmer font.
- Nokora and Hanuman are not part of the app, Windows or macOS. Both are free, for example from [Google Fonts](https://fonts.google.com/specimen/Nokora).
- Right-to-left languages show up, but the window isn't mirrored for them.
- Readers of Traditional Chinese get English, not Simplified Chinese.
- A computer set to Spanish or Japanese gets English. The app had both languages until December 2026.
- An added file may be at most 1 MB, and one text at most 600 characters.

## TODO

- TODO: confirm the Korean and Khmer texts with somebody who speaks the language.
