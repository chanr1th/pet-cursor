# Sounds

## Purpose

Soft sounds for what the pet does, and a voice for every kind of pet.

## Code paths

| What | Where |
|---|---|
| The sound files | `Sounds/*.wav` |
| The script that makes them | `promo/sound.py`, with the instruments from `promo/instruments.py` |
| The recordings of the voices | `promo/recordings/*.wav` |
| Playing them on the Mac | `Sources/Sounds.swift` |
| Playing them on Windows | `windows/Sounds.cs` |

## How it works

| File | When it plays |
|---|---|
| `tap.wav`, `tap2.wav` | Left or middle click, right click |
| `roll.wav` | Scrolling starts |
| `purr.wav` | A gentle shake |
| `fall.wav` | A hard shake |
| `munch.wav` | Every bite of a [treat](treats.md) |
| `voice-<kind>.wav` | The pet talks: cat, dog, bear, fox, bunny or picture |

- `promo/sound.py` makes every sound. The voices are cut from recordings of real animals, and everything else is calculated.
- Turn them on or off in the [menu](menu-and-shortcut.md), or set the volume in the **Cursor** tab.
- On Windows the files are inside the `.exe`; on the Mac they are inside the app.
- Sounds are played away from the thread that draws, so waking the speakers never stalls the pet.
- Bluetooth headphones doze off when it is quiet, and can miss a short sound. On Windows half a second that nobody can hear goes before a voice then, so the first word comes a little late.

### Recordings

All of them are in the public domain ([CC0](https://creativecommons.org/publicdomain/zero/1.0/)), so nobody has to be named. These are the sources:

| File in `promo/recordings/` | Voice | Source |
|---|---|---|
| `meow.wav` | Cat, a little slower | [Kitten Meowing](https://freesound.org/people/lolamadeus/sounds/196251/) by lolamadeus |
| `bark.wav` | Dog, a little slower and with a longer end | [Dog barking mono](https://opengameart.org/content/dog-barking-mono) by Brandon Morris |
| `puppy.wav` | Fox, a little faster | [Puppy Bark](https://freesound.org/people/AntumDeluge/sounds/583142/) by AntumDeluge |
| `peep.wav` | Bunny, at about half the speed | [Chicks very young](https://freesound.org/people/AGFX/sounds/43380/) by AGFX |
| `roar.wav` | Bear, slower and deeper | [Gorillaschrei](https://freesound.org/s/397054/) by J0ck0 |

The meow, the puppy and the chicks were taken from the [Baby Animals pack](https://opengameart.org/content/baby-animals-sounds-pack), and the roar from [Gorilla Sounds](https://opengameart.org/content/gorilla-sounds).

## Limits

- The Mac app doesn't wake Bluetooth headphones first.
- The fox, the bunny and the bear borrow the voice of another animal, with its speed changed.

- A voice belongs to a kind of pet, not to a character: the pug and Luiz bark like the puppy, and the panda sounds like the bear.
- The same sound doesn't start again within 0.45 seconds, except for the taps, so that holding a volume key doesn't stutter.
- On Windows at most six sounds play at the same time.

## TODO

- None.
