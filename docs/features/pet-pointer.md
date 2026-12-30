# Pet pointer

![Characters running and talking](../demo.gif)

## Purpose

The mouse pointer becomes a pet. It runs after the mouse, faces where it goes, and reacts to what you do.

## Code paths

| What | Mac | Windows |
|---|---|---|
| Reading the mouse, moving the window | `Sources/Overlay.swift` | `windows/Overlay.cs` |
| Choosing the move | `Sources/Follower.swift` | `windows/Follower.cs` |
| The moves | `Sources/Pose.swift` | `windows/Pose.cs` |
| Hiding or swapping the arrow | `SystemPointer` in `Sources/Overlay.swift` | `SystemPointer` in `windows/Native.cs` |
| Settings | `CursorSettings` in `Sources/Studio.swift` | `CursorForm` in `windows/Studio.cs` |

## How it works

![Every reaction](../reactions.png)

| What you do | What the pet does |
|---|---|
| Move the mouse | Walks, or runs if it is fast |
| Click | Taps with the left paw; right click: the right paw; middle click: both |
| Drag | Pulls with both paws |
| Scroll | Rolls up |
| Change the volume | Talks, louder when the volume is higher |
| Shake gently | Purrs and turns around |
| Shake hard | Spins, falls over and sees stars |
| Open an app | Waits with you |
| Give it a [treat](treats.md) from the menu | Eats it |
| Nothing | Stands, sits after 6 seconds, [plays](toys.md), and sleeps after 80 seconds (40 without a toy) |

People react to the same things [in their own way](human-characters.md).

The settings are in the **Cursor** tab:

- Size (36 to 150, normally 72) and opacity.
- Hide the normal arrow, and show a dot where you click: a dark one, or the red light of a laser. For a [human character](human-characters.md) the laser is the tip of a spear. The laser is also in the [menu](menu-and-shortcut.md), and choosing it there turns on the dot. Only the arrow is replaced: text, hand and resize pointers stay as they are.
- Step aside while you type. The app only notices that something was typed, never which key.
- Nap when you are away.

## Limits

- When the computer is too busy, the pet can stand still for a moment. Windows would then put a copy with a black box in its place, so the app turns that off for its windows.
- On Windows the pet hides in full-screen games and on the permission, lock and sign-in screens.
- Windows doesn't pass on clicks in programs that run as administrator, so the pet doesn't react to them there.
- On Windows, "an app is opening" means that the pointer shows the waiting sign. On the Mac, it means that an app is starting.
- The Mac app needs a private system setting to keep the arrow hidden from the background. If macOS refuses it, the arrow stays visible.

## TODO

- None.
