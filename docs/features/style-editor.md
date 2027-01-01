# Style editor

![The settings in both designs, with a cat, a bulldog, a panda and a cat in a Santa hat](../make-your-own.png)

## Purpose

Make a pet of your own, and see it move while you change it.

## Code paths

| What | Mac | Windows |
|---|---|---|
| The window | `Sources/Studio.swift` | `windows/Studio.cs` |
| Its two designs, the sliders and switches | `Sources/Play.swift` | `windows/Play.cs` |
| What a style is made of | `Sources/Style.swift` | `windows/Style.cs` |
| Copying and saving | `Sources/Model.swift` | `windows/Model.cs` |

## How it works

| Tab | What you can change |
|---|---|
| Coat | Name, pattern, colours; for picture pets the emoji or your own picture |
| Face | Size and colour of the eyes and pupils, and the nose |
| Shape | Body, head, ears, tail |
| Extras | A Santa hat, glasses, sunglasses or a birthday hat; for pets also a collar or a bow, and for people the [Qiankun Ring or the Huntian Ling](human-characters.md); on the Mac also a cape and a [power](superheroes.md) |
| Sticker | The edge, what the pet says, the colour of its hearts and stars |
| Cursor | The settings of the [pet pointer](pet-pointer.md), the [toys](toys.md), the idle actions and the [sounds](sounds.md) |

- A [human character](human-characters.md) has the same tabs, but the first one is about skin, hair and clothes. Whatever only animals have is left out, such as a pattern and a tail.
- Changing a built-in style makes a copy first, so the originals always stay.
- **Surprise me** makes a random pet of the same kind. **Copy this style** and **Delete** are for your own.
- The buttons under the preview play every move. **Idle actions** in the last tab, below the toys, shows what the character does by itself while nothing happens, again and again until you choose something else: nine of them for a [human character](human-characters.md), drooling and panting for Puppy, the pug and Luiz, and twitching ears and blinking for every animal. An emoji or a picture has none. You can drag the pet to turn it.
- The window has two designs, red yarn and golden pet parts. The app's icons follow the pet and the design.
- In the golden design the switches show the head of your pet: a dog's for a dog, a bear's for a bear. An emoji or a picture is its own head.
- Your styles are saved in `styles.json`. Its names are the same on both systems, so a style can be taken along.

## Limits

- What the pet says is at most 10 characters long.
- Pictures: PNG, JPEG, GIF and TIFF on both systems, BMP on Windows only, WebP and HEIC on the Mac only. Animated pictures don't move.
- There is no button to export or import a style.

## TODO

- None.
