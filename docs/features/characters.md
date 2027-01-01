# Characters

![The built-in characters](../characters.png)

## Purpose

There is a pet for everybody: ready-made characters, sorted by kind, that are also the start for [your own](style-editor.md).

## Code paths

| What | Mac | Windows |
|---|---|---|
| The list of characters | `Style.builtins` in `Sources/Style.swift` | `Style.Builtins` in `windows/Style.cs` |
| Their shapes | `Sources/Rig.swift` | `windows/Rig.cs` |
| Their fur and faces | `shaderSource` in `Sources/Renderer.swift` | `windows/cat.hlsl` |
| Emoji and pictures | `Sticker` in `Sources/Still.swift` | `Sticker` and `ColorText` in `windows/Still.cs` |

## How it works

| Kind | Characters |
|---|---|
| Cat | Midnight, Marmalade, Tuxedo, Calico, Siamese, Smoke, Santa Paws |
| Dog | Puppy, Pug, Luiz (a bulldog) |
| Bear | Bear, Panda |
| Fox | Fox |
| Bunny | Bunny |
| Picture / emoji | Emoji (a snowman) |
| NeZha | [NeZha](human-characters.md) |

That makes 16. The Mac app adds six [superheroes](superheroes.md).

- Cat, Dog and Bear are tabs at the top of the settings window. Fox, Bunny, NeZha and Picture / emoji are in the list **Other** next to them, which is then called after the one you chose. Each kind has its own styles and [toys](toys.md), and brings back the pet you had last.
- Nothing is a stored picture. A character is a set of numbers and colours, drawn anew in every frame.
- The pug and Luiz are drawn in flat layers, like a sticker, with no dark line around their coat or what they wear. Left alone, they drool and slurp it up again, and Luiz's jowls wobble along with every step. Their Santa hat is like the cat's, with a bumpy white brim and the pompom behind its tip, and their ears hang over it.
- The panda sits down with a stalk of bamboo and eats it from the top.

## Limits

- The picture above is older than the pug, Luiz, the panda and Nezha, so they are missing from it. Its emoji is still the frog that came first.
- A pet can have at most 100 shapes. The logic tests check this for every pet, move and accessory.

## TODO

- None.
