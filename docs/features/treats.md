# Treats

![A cat with a fish, a puppy with a bone, a panda with bamboo, and a happy bunny](../treats.png)

## Purpose

Give your pet something nice to eat, whenever you like.

## Code paths

| What | Mac | Windows |
|---|---|---|
| Which treat, how it falls and is eaten, the pose, the drawing | `treat`, `eat`, `dine` and `serve` in `Sources/Toys.swift` | `Treat`, `Eat`, `Dine` and `Serve` in `windows/Toys.cs` |
| When it starts, and what may interrupt it | `feed` in `Sources/Follower.swift` | `feed` in `windows/Follower.cs` |
| The line in the menu | `CatMenu` in `Sources/Play.swift` | `Tray.Fill` in `windows/Program.cs` |

## How it works

| Pet | Treat |
|---|---|
| Dog | Bone |
| Bear, Panda | Bamboo |
| NeZha | Candied haws on a stick |
| Cat and everybody else | Fish |

- Choose **Give a treat** in the [menu](menu-and-shortcut.md). The picture next to it shows what your pet gets.
- The treat falls from above and bounces twice. The pet picks it up with both paws, eats it in three bites, and is happy. A person catches it in the air. That takes 5.6 seconds.
- Every bite can be [heard](sounds.md).
- A sleeping pet wakes up for it. Clicks and scrolling don't take the treat away, but a shake does. If the mouse goes far away, the pet slides after it and keeps eating.
- **Treat** under the preview in the [settings](style-editor.md) shows it too.

## Limits

- A new treat starts the meal again. They don't pile up.
- The menu can only give one while the pet is turned on.
- An emoji or a picture has no paws, so the treat simply gets smaller in front of it.

## TODO

- None.
