# Toys

![Batting yarn, stalking a wind-up mouse, swatting a feather, looking for the laser dot on its own nose, hugging a plush fish](../toys.png)

## Purpose

When you leave the mouse alone, the pet plays. There is also a ball of yarn that you can throw around the screen.

## Code paths

| What | Mac | Windows |
|---|---|---|
| The toys, their poses and drawings | `Sources/Toys.swift` | `windows/Toys.cs` |
| When to play | `Sources/Follower.swift` | `windows/Follower.cs` |
| The ball of yarn on the screen | `Yarn` in `Sources/Overlay.swift` | `Yarn` in `windows/Overlay.cs` |

## How it works

You choose the toy in the **Cursor** tab, or a surprise, or nothing. Every kind of pet has its own:

| Pet | Toys |
|---|---|
| Cat | Yarn ball, wind-up mouse, feather, laser dot, plush fish |
| Dog | Ball, bone |
| Fox | Wind-up mouse, feather, ball |
| Bunny | Ball, yarn ball |
| Bear | Plush fish, ball |
| Panda | Bamboo, plush fish |
| Picture / emoji | All of them |
| NeZha | Shuttlecock, fire-tipped spear, big wooden club, flying pig, big pot of soup, kung fu opera, pee break. People have [games of their own](human-characters.md), and a choice of their own |

![Pointer with its bone, a fox bouncing a ball on its nose, Puppy in sunglasses sipping juice, and a bored Puppy with a big bow](../more-toys.png)

Every character can also sip a glass of juice with sunglasses on, or be bored: pets tie on a big bow for that.

- The pet starts after 11 to 14 quiet seconds, plays for 14 to 20, takes a break, and starts again until it falls asleep. It stops as soon as you move the mouse or type.
- If the chosen toy doesn't suit the pet, it takes the first one that does.
- **Throw a ball of yarn** in the [menu](menu-and-shortcut.md) puts a ball on the screen. Drag it, throw it, or bump into it with a fast mouse. A right click on it, or the menu, puts it away.

## Limits

- A [treat](treats.md) is something else: you give it from the menu, and it doesn't depend on the chosen toy.
- The ball of yarn is not a toy for the pet: the pet doesn't run after it.
- With the toy set to nothing, the pet goes to sleep sooner, after 40 seconds instead of 80.

## TODO

- None.
