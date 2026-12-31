# Pet Cursor: guide for agents

Pet Cursor replaces the mouse pointer with an animated pet that follows the mouse and reacts to it. It is two native apps that behave the same: a Mac app in Swift (`Sources/`) and a Windows app in C# (`windows/`). They share the language files (`Languages/`), the sounds (`Sounds/`) and the font for Khmer (`Fonts/`). The app has no server and makes no network calls.

## Commands

Run these from the root of the repo unless a line says otherwise.

### Windows

The .NET SDK is needed to build. The app itself runs on .NET Framework 4.8.

```powershell
# Build
dotnet build windows

# Release build, as GitHub Actions does it (from windows/)
dotnet build -c Release -o out

# Run
& "windows/out/Pet Cursor.exe"

# Test the logic. Use a settings folder of its own, so that your settings stay as they are.
$env:PETCURSOR_DIR = "$env:TEMP\pet-cursor-test"
$p = Start-Process "windows/out/Pet Cursor.exe" -ArgumentList '--logictest', "$env:TEMP\logic.txt" -Wait -PassThru
$p.ExitCode      # 0 = every check passed; the checks are in logic.txt
```

| Flag | What it does |
|---|---|
| `--logictest <file>` | Checks the logic and writes the results to the file |
| `--studiotest <folder>` | Opens the settings window, presses everything and saves pictures |
| `--screentest <folder>` | Shows the pet on the real screen and sends simulated mouse input |
| `--sheet <file.png>` | Draws a sheet of all moves, and one of all toys |
| `--icon <file.ico>` | Writes the app icon |
| `--background` | Starts without opening the settings window |

`windows/cat.ico` is not in the repo. Without it the `.exe` has no icon of its own: make it with `--icon` and build again, as `.github/workflows/windows.yml` does.

### Mac

Xcode's command line tools are needed.

```sh
# Build, zip and install in ~/Applications
./build.sh

# Build and zip only
./build.sh --no-install

# Test the logic without moving the pointer
PETCURSOR_DIR=$(mktemp -d) "build/Pet Cursor.app/Contents/MacOS/PetCursor" --logictest
```

### Languages and sounds

```sh
# Check the language files (needs only Python)
python3 Languages/check.py

# Make the app's sounds again (needs numpy)
python3 promo/sound.py app Sounds
```

There is no linter or formatter in this repo. `Languages/check.py` is the only static check.

## Conventions

- **Two apps, one behaviour.** A change to a move, a toy, a style or a setting is made in `Sources/*.swift` and in the file with the same name in `windows/*.cs`. Member names match, so that a style saved on one system opens on the other. The Mac shaders are strings in `Sources/Renderer.swift`; the Windows ones are `windows/cat.hlsl` for animals and `windows/person.hlsl` for people.
- **Code style.** Compact code: several short statements on one line, short names, 4 spaces, and `///` comments in plain English that say why. No packages: only what macOS, Windows and .NET Framework bring along.
- **People and pets.** Human characters have their own shapes, moves, shader and items: `Person` and `Moves`. Don't give them pet toys, or the pets theirs.
- **Texts.** Every text a person can read is a key in `Languages/en.json` and in all other shipped languages. A key that ends in `.person` is what a human character does instead. The logic tests fail if a shipped language misses one.
- **Tests.** New behaviour gets a check in `Sources/SelfTest.swift` and in `windows/SelfTest.cs`.
- **Branches.** Short, lowercase words with hyphens, such as `add-pug`, `add-bulldog`, `pet-groups` or `clear-drool`.
- **Merging.** New work is merged into `development` through merge requests. TODO: confirm, because the remote only has `main` and is on GitHub, where they are called pull requests.
- **Commits.** One sentence in the imperative that says what changes for the user, such as "Give the panda oval eye patches and a longer snout". No full stop at the end. An area in front is fine ("Windows: fix a name clash in the tests"), and details go in the body.

## Docs map

| Where | What lives there |
|---|---|
| `README.md` | The front page for people: pictures, a few sentences about each feature, and links |
| `LICENSE` | The MIT license, and what it covers |
| `AGENTS.md` | Commands, conventions and rules for agents |
| `CLAUDE.md` | Points to `AGENTS.md` |
| `docs/install.md` | How to install, turn off and remove the app |
| `docs/architecture.md` | Stack, folder map, components, flows, deploy |
| `docs/decisions/` | Architecture decision records (ADRs) |
| `docs/features/` | One page for each feature |
| `docs/*.png`, `docs/demo.gif` | Pictures used in `README.md` and on the feature pages |
| `Languages/README.md` | How to translate the app, for people who don't code |

## Rules

- Keep README.md short and friendly: a picture, a few sentences and a link for each feature. Details go in docs/features/.
- Never put secrets, credentials or personal data in docs; use placeholders such as <emp_id>.
- Update the feature page in the same change as the feature.
- Write `TODO: confirm` where something can't be checked in the code. Don't guess.
- Set `PETCURSOR_DIR` when you run a test, so that it never touches somebody's own settings.
