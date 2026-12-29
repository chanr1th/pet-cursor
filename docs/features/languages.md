# Languages

![The language picker, where every language has its own meow](../languages.png)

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

- Shipped: English, 简体中文, Français, 日本語 and Español.
- The app follows the computer. The speech bubble at the top of the window changes it.
- **Create a language…** saves a file to translate, and **Add a language…** puts it in the app right away. [How to translate](../../Languages/README.md) explains the rest.
- A text that is missing is shown in English.
- A key that ends in `.mac` or `.windows` wins on that system.
- An added language is copied to the `Languages` folder next to the app's settings.

## Limits

- Right-to-left languages show up, but the window isn't mirrored for them.
- Readers of Traditional Chinese get English, not Simplified Chinese.
- An added file may be at most 1 MB, and one text at most 600 characters.

## TODO

- None.
