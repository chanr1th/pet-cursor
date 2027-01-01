# Menu and shortcut

## Purpose

Turn the pet on or off, and reach the things you use often, without opening the settings.

## Code paths

| What | Mac | Windows |
|---|---|---|
| The icon and the shortcut | `App` in `Sources/main.swift` | `Tray` in `windows/Program.cs` |
| The menu | `CatMenu` and `MenuPanel` in `Sources/Play.swift` | `Tray.Fill` and `Ticks` in `windows/Program.cs` |
| Open at sign-in | `atLogin` in `Sources/Model.swift` | `AtLogin` in `windows/Model.cs` |

## How it works

| Item | Mac | Windows |
|---|---|---|
| Turn on or off | Switch | First line |
| Choose a style | Row of pictures | Submenu with pictures |
| Give a [treat](treats.md) | Yes | Yes |
| Throw or put away the [ball of yarn](toys.md) | Yes | Yes |
| Size | Slider | (none) |
| [Laser pointer](pet-pointer.md) instead of the dark dot. For Nezha it is the tip of his spear | Switch | Line with a tick |
| [Sound effects](sounds.md) on or off | Switch | Line with a tick |
| Customize, Quit | Yes | Yes |

- The shortcut works everywhere: Control-Alt-Shift-C on Windows, Control-Option-Command-C on the Mac.
- On Windows a left click on the icon opens the settings, and a right click the menu. On the Mac both open the menu.
- The icon shows the head of the pet you chose.
- Opening the app a second time doesn't start a second pet. On Windows it shows the settings of the first one.
- **Open when I sign in** is in the **Cursor** tab. On Windows it is an entry under `Software\Microsoft\Windows\CurrentVersion\Run` for the current user, and on the Mac a login item. The app then starts without its window.

## Limits

- The shortcut can't be changed. If another program already uses it, only the menu works.

## TODO

- None.
