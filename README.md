# Pet Cursor

Your mouse pointer, replaced by a little pet that runs after your mouse: a cat, a dog, a fox, a bunny, a bear, or any emoji or picture.

![Characters running and talking](docs/demo.gif)

**[Download](https://github.com/chanr1th/pet-cursor/releases)** · Windows 10 or 11, or macOS 14 or later on Apple Silicon and Intel. If there is no release yet, [build it yourself](#build-it-yourself).

Used [Cat Cursor](https://github.com/brocketdesign/cat-cursor) before? Quit it first, so you don't get two pets. Your settings and your own styles are copied the first time you open Pet Cursor.

[Watch the video of Cat Cursor](https://github.com/brocketdesign/cat-cursor/releases/latest/download/cat-cursor-square.mp4)

## Install on a Mac

1. Download and open the zip, then drag **Pet Cursor** to your Applications folder.
2. Open it. macOS blocks it the first time, because the app isn't registered with Apple (that needs a paid developer account).
3. Go to **System Settings > Privacy & Security**, scroll down and click **Open Anyway**. You only do this once.

## Install on Windows

1. Download the zip, right-click it and choose **Extract All**.
2. Open **Pet Cursor.exe**. Windows shows a blue warning, because the app isn't signed (that needs a paid certificate). Click **More info > Run anyway**.

There is nothing else to install. Your pet's icon sits next to the clock, and Control-Alt-Shift-C turns it on or off. To remove the app, quit it from that icon and delete the file.

## Turning it off

The app asks for no permissions and never goes online. On a Mac, to turn the pet off, press Control-Option-Command-C or use its menu bar icon. Quitting brings your normal arrow back.

## What it does

![Every reaction](docs/reactions.png)

Clicks, scrolling, purring and dizzy falls have soft sound effects, and each animal has its own voice. Turn them on or off in the app's icon menu, or set the volume in the **Cursor** tab.

It also has a ball of yarn you can throw around the screen (in the same menu).

## Toys

![Batting yarn, stalking a wind-up mouse, swatting a feather, looking for the laser dot on its own nose, hugging a plush fish](docs/toys.png)

Leave the mouse alone for a few seconds and your pet starts to play. Pick its toy in the **Cursor** tab, or a surprise, or nothing. Every kind of pet has its own:

| Pet | Toys |
|---|---|
| Cat | Yarn ball, wind-up mouse, feather, laser dot, plush fish |
| Dog | Ball, bone |
| Fox | Wind-up mouse, feather, ball |
| Bunny | Ball, yarn ball |
| Bear | Plush fish, ball |
| Panda | Bamboo, plush fish |
| Picture / emoji | All of them |

![A puppy with its bone, a fox bouncing a ball on its nose, a pug in sunglasses sipping juice, and a bored pug with a big bow](docs/more-toys.png)

Any pet can also put on sunglasses and sip a glass of juice, or tie on a big bow and be thoroughly bored.

## 14 characters

![The built-in characters](docs/characters.png)

There's also a pug, and a bulldog called Luiz, who missed the photo. Leave them alone for a moment and they drool long, sticky threads, then slurp it all back up. Luiz's heavy jowls wobble along with every step.

And among the bears there's a panda, who sits down with a stalk of bamboo and munches it from the top until only a stub is left.

## 6 superheroes (Mac only for now)

![Voltpaw, Emberfox, Frostbun, Bouldor, Duskclaw and Novahound](docs/heroes.png)

Move fast or click to see their powers: lightning, fire, ice, earthquakes, shadow smoke and stars. Each is at the end of the **Styles** row of its own kind of pet. You can also give a cape, a hero suit or a power to your own characters.

[Watch them in action](https://www.youtube.com/shorts/15-0VEQwVsY)

## Your language

![The language picker, where every language has its own meow](docs/languages.png)

English, 简体中文, Français, 日本語 and Español. The app follows your computer, and the speech bubble at the top of its window changes it.

Yours isn't there? Click the speech bubble, then **Create a language…**. You get a small text file to translate, and **Add a language…** puts it in the app right away. To share it with everyone, see [how to translate](Languages/README.md).

## Make your own

The tabs at the top of the window choose the kind of pet: Cat, Dog, Bear or Other, a list with Fox, Bunny and Picture / emoji. They decide which styles and toys you see.

Change the colours, pattern, eyes, ears, tail and accessories (glasses, sunglasses and a birthday hat, for example), use any emoji or your own picture, or press **Surprise me**. The app's icons change to match.

The settings come in two designs, red yarn and golden cat parts. Switch between them at the top of the window.

![The settings in both designs](docs/make-your-own.png)

## Build it yourself

`./build.sh` builds the app, zips it and installs it in `~/Applications`. It needs Xcode's command line tools and nothing else.

| File | What's in it |
|---|---|
| `Pose.swift` | The moves |
| `Rig.swift` | The bones |
| `Renderer.swift` | The GPU drawing |
| `Follower.swift` | Reactions to the mouse |
| `Style.swift` | The built-in characters |
| `Powers.swift` | The superheroes' powers |
| `Toys.swift` | The toys, and how they are played with |
| `Play.swift` | The two designs of the settings, and the Mac menu |
| `Lang.swift` | Languages, with one file each in `Languages/` |

The Windows version is in `windows/` (C#, no extra packages). `dotnet build windows` makes it on a Windows PC, and GitHub builds and tests every change.

On a Mac, your own styles are saved in `~/Library/Application Support/Pet Cursor/styles.json`. `PETCURSOR_DIR=$(mktemp -d) "build/Pet Cursor.app/Contents/MacOS/PetCursor" --logictest` runs the checks without moving your pointer. `promo/` draws the video and pictures, and `promo/sound.py` makes every sound and the music.

Based on [Cat Cursor](https://github.com/brocketdesign/cat-cursor) by brocketdesign, which was inspired by the "Cat cursor" concept by [bitan paul (@bitan_builds)](https://x.com/bitan_builds/status/2136065279038029899). All code and drawings here were made from scratch.
