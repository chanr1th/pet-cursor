# Characters

![The built-in characters](../characters.png)

## Purpose

There is a pet for everybody: ready-made characters, sorted by kind, that are also the start for [your own](style-editor.md).

## Code paths

| What | Mac | Windows |
|---|---|---|
| The list of characters | `Style.builtins` in `Sources/Style.swift` | `Style.Builtins` in `windows/Style.cs` |
| Their shapes | `Sources/Rig.swift` | `windows/Rig.cs` |
| Their fur and faces | The shader in `Sources/Renderer.swift` | `windows/cat.hlsl` |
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

That makes 15. The Mac app adds six [superheroes](superheroes.md).

- Cat, Dog and Bear are tabs at the top of the settings window. Fox, Bunny and Picture / emoji are in the list next to them. Each kind has its own styles and [toys](toys.md), and brings back the pet you had last.
- Nothing is a stored picture. A character is a set of numbers and colours, drawn anew in every frame.
- The pug and Luiz are drawn in flat layers, like a sticker. Left alone, they drool and slurp it up again, and Luiz's jowls wobble along with every step.
- The panda sits down with a stalk of bamboo and eats it from the top.

## Limits

- The picture above is older than the pug, Luiz and the panda, so they are missing from it. Its emoji is still the frog that came first.
- A pet can have at most 100 shapes. The logic tests check this for every pet, move and accessory.

## TODO

- None.
