# Architecture

Pet Cursor is two native desktop apps with the same behaviour, written side by side. There is no server, no database and no network code.

## Stack

| | Mac | Windows |
|---|---|---|
| Language | Swift, compiled with `swiftc` | C# (latest language version), .NET Framework 4.8 |
| Runs on | macOS 14 or later, Apple Silicon and Intel | Windows 10 and 11 |
| Settings window | SwiftUI and AppKit | WPF |
| Tray or menu bar | `NSStatusItem` with a SwiftUI panel | Windows Forms `NotifyIcon` with a `ContextMenuStrip` |
| Drawing | Metal | Direct3D 11, with WARP (software) if there is no graphics card |
| Extras on top (bubble, hearts, toys) | Core Graphics | GDI+ |
| Sound | `AVAudioPlayer` | `waveOut` from `winmm.dll` |
| Outside packages | None | None |
| Version in the code | 1.4 (`build.sh`) | 1.4.0 (`windows/PetCursor.csproj`) |

Python is only used for tools: `Languages/check.py` needs nothing else, and `promo/sound.py` needs numpy.

## Folder map

| Path | What is in it |
|---|---|
| `Sources/` | The Mac app |
| `windows/` | The Windows app, with the same file names where the two do the same job |
| `Languages/` | One JSON file for each language, shared by both apps, and the script that checks them |
| `Sounds/` | The app's sounds as WAV files, made by `promo/sound.py` from the recordings in `promo/recordings/` |
| `Fonts/` | Nokora, the font for Khmer in both apps, and its license |
| `promo/` | Code that draws the videos and pictures, and makes the sounds and the music |
| `docs/` | These pages and their pictures |
| `.github/workflows/` | Builds and tests on GitHub Actions |
| `build.sh` | Builds the Mac app |

`build/`, `windows/bin/`, `windows/obj/` and `windows/out/` are made while building and are not in git.

## Main components

| Component | Mac | Windows | Job |
|---|---|---|---|
| Entry point | `Sources/main.swift` | `windows/Program.cs` | Starts the app, the icon and the shortcut; runs the tests |
| Model | `Sources/Model.swift` | `windows/Model.cs` | Settings, the chosen style and your own styles; saves them |
| Overlay | `Sources/Overlay.swift` | `windows/Overlay.cs` | Reads the mouse, moves the see-through window, swaps the arrow, and holds the ball of yarn |
| Follower | `Sources/Follower.swift` | `windows/Follower.cs` | Decides where the pet stands and which move it makes |
| Animator and pose | `Sources/Pose.swift` | `windows/Pose.cs` | Turns a move into joint positions, with springs between them |
| Rig | `Sources/Rig.swift` | `windows/Rig.cs` | Turns the pose of an animal and a style into rounded shapes on the screen (at most 100) |
| People | `Sources/Person.swift`, `Sources/Moves.swift` | `windows/Person.cs`, `windows/Moves.cs` | The same for [human characters](features/human-characters.md): their moods, moves and games, and their shapes (at most 140) |
| Renderer | `Sources/Renderer.swift` | `windows/Renderer.cs`, `windows/cat.hlsl`, `windows/person.hlsl` | Draws those shapes on the GPU, animals and people each with a shader of their own |
| Effects | `Sources/Effects.swift` | `windows/Effects.cs` | Speech bubble, Zzz, hearts, stars and tap marks |
| Toys | `Sources/Toys.swift` | `windows/Toys.cs` | The toys, and how each is played with |
| Styles | `Sources/Style.swift` | `windows/Style.cs` | The built-in characters, and what a style is made of |
| Stills | `Sources/Still.swift` | `windows/Still.cs` | Thumbnails, icons, emoji and picture pets |
| Settings window | `Sources/Studio.swift`, `Sources/Play.swift` | `windows/Studio.cs`, `windows/Play.cs` | The window, its two designs, and on the Mac the menu |
| Languages | `Sources/Lang.swift` | `windows/Lang.cs` | Loads, checks and picks the texts |
| Sounds | `Sources/Sounds.swift` | `windows/Sounds.cs` | Plays the WAV files |
| Powers | `Sources/Powers.swift` | (none) | The superheroes' trails and bursts |
| Tests | `Sources/SelfTest.swift` | `windows/SelfTest.cs` | Checks with a scripted mouse |
| Windows calls | (none) | `windows/Native.cs` | Calls into Windows, the arrow, the system volume |

## Key flows

### One frame

1. The overlay reads the pointer's position, buttons, scrolling and a few system signs into a `MouseSample`.
2. The follower moves the pet's feet towards the pointer and picks the most urgent move: shake, click, drag, volume, scroll, walk or run, wait, sleep, play, sit.
3. The animator moves every joint towards the pose of that move.
4. The rig, or `Person` for a human character, turns the pose into shapes, and the renderer draws them.
5. The effects and the toy are drawn on top, and the see-through window moves to the new place.
6. If a move with a sound begins in this frame, the sound is played.

On Windows this runs on a thread of its own, so a busy settings window never makes the pet stutter. On the Mac it runs on the main thread, driven by a display link. Both lower the frame rate when little happens.

### Changing a style

1. The settings window changes the style through the model.
2. A built-in style is never changed: the model makes a copy first, called "My …".
3. The model saves 0.4 seconds after the last change, and the overlay and the icons use the new style at once.

### Giving the arrow back

On Windows the app swaps the system's arrow. It restores it when it stops or fails, and a second, sleeping copy of the app (`--guard`) restores it if the first one is killed. On the Mac the app hides the arrow and shows it again when it stops.

## Data on disk

| | Mac | Windows |
|---|---|---|
| Folder | `~/Library/Application Support/Pet Cursor` | `%APPDATA%\Pet Cursor` |
| Settings | User defaults of `local.petcursor` | `settings.json` |
| Your own styles | `styles.json` | `styles.json` |
| Your own pictures and languages | In the same folder, and in `Languages/` | In the same folder, and in `Languages/` |
| Errors | (none) | `errors.txt` |

- If `PETCURSOR_DIR` is set, that folder is used instead. The tests need this.
- What an older Cat Cursor had saved is copied once, and the old folder stays as it is.
- A `styles.json` that can't be read is kept as `styles-unreadable-….json`.

## Deploy

There is nothing to host. The builds are files that people download.

| Workflow | Runs when | What it does |
|---|---|---|
| `windows.yml` | A push to `main` or `windows` changes `windows/`, `Sounds/`, `Languages/`, `Fonts/` or the workflow | Builds, runs three kinds of tests, starts and kills the app, and keeps the `.exe` as an artifact |
| `mac.yml` | Somebody presses "Run workflow" | Builds, keeps the zip as an artifact, and runs the logic tests |
| `languages.yml` | A push or pull request changes `Languages/` | Runs `Languages/check.py` |

- The Mac app is signed ad hoc and not registered with Apple. The Windows app is not signed. [Installing](install.md) explains the warnings.
- TODO: confirm how a release is published. No workflow does it, and the releases page was empty on 29 December 2026.
- TODO: confirm the version in `windows/app.manifest`. It says 1.3.0.0, while the project says 1.4.0.

## Origin and licence

The app is based on [Cat Cursor](https://github.com/brocketdesign/cat-cursor) by brocketdesign, which was inspired by the "Cat cursor" concept by [bitan paul](https://x.com/bitan_builds/status/2136065279038029899). The earlier README says that all code and drawings were made from scratch.

- The work that chanr1th added is under the [MIT licence](../LICENSE). Cat Cursor itself had no licence on 30 December 2026, so its parts are not covered.
- TODO: confirm with brocketdesign that the parts from Cat Cursor may be under the MIT licence too, and then take the note out of `LICENSE`.
