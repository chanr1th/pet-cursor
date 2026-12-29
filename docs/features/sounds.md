# Sounds

## Purpose

Soft sounds for what the pet does, and a voice for every kind of pet.

## Code paths

| What | Where |
|---|---|
| The sound files | `Sounds/*.wav` |
| The script that makes them | `promo/sound.py` |
| Playing them on the Mac | `Sources/Sounds.swift` |
| Playing them on Windows | `windows/Sounds.cs` |

## How it works

| File | When it plays |
|---|---|
| `tap.wav`, `tap2.wav` | Left or middle click, right click |
| `roll.wav` | Scrolling starts |
| `purr.wav` | A gentle shake |
| `fall.wav` | A hard shake |
| `voice-<kind>.wav` | The pet talks: cat, dog, bear, fox, bunny or picture |

- Every sound is calculated by `promo/sound.py`. There are no recordings.
- Turn them on or off in the [menu](menu-and-shortcut.md), or set the volume in the **Cursor** tab.
- On Windows the files are inside the `.exe`; on the Mac they are inside the app.
- Sounds are played away from the thread that draws, so waking the speakers never stalls the pet.

## Limits

- A voice belongs to a kind of pet, not to a character: the pug and Luiz bark like the puppy, and the panda sounds like the bear.
- The same sound doesn't start again within 0.45 seconds, except for the taps, so that holding a volume key doesn't stutter.
- On Windows at most six sounds play at the same time.

## TODO

- None.
