# Pet Cursor

Your mouse pointer, replaced by a little pet that runs after your mouse: a cat, a dog, a bear, a fox, a bunny, or any emoji or picture.

![Characters running and talking](docs/demo.gif)

It asks for no permissions and never goes online. Quit it, and your normal arrow is back.

## Install

**[Download](https://github.com/chanr1th/pet-cursor/releases)** for Windows 10 or 11, or macOS 14 or later. If there is no release yet, [build it yourself](#build-it-yourself).

Windows and macOS warn you the first time, because the app isn't signed. [Install, turn off and remove](docs/install.md) shows what to click, and what to do if you used Cat Cursor before.

To turn the pet on or off, press Control-Alt-Shift-C on Windows or Control-Option-Command-C on a Mac.

## Features

### It reacts to what you do

![Every reaction](docs/reactions.png)

Your pet walks and runs after the mouse, taps when you click and rolls up when you scroll. Shake the mouse gently and it purrs. Shake it hard and it falls over and sees stars.

More: [Pet pointer](docs/features/pet-pointer.md)

### 17 characters

![Twelve of the built-in characters](docs/characters.png)

A few came too late for the photo:

- **Puppy**, the wrinkly **Pug** and **Luiz** the bulldog drool long, sticky threads when you leave them alone, then slurp it all back up. Luiz's heavy jowls wobble with every step.
- The **panda** sits down with a stalk of bamboo and munches it from the top.
- The emoji pet is now a **snowman** instead of the frog.

More: [Characters](docs/features/characters.md)

### And one human: NeZha

![Nezha's nine funny faces, with their numbers](docs/nezha.png)

He flies after your mouse on two burning wheels, and makes funny faces when there is nothing to do. While you are away he kicks a shuttlecock, twirls his spear, swings a big wooden club, rides on a flying pig, or drinks a whole pot of soup until his stomach is round. His treat is a stick of candied haws. You find him in the list **Other**.

More: [Human characters](docs/features/human-characters.md)

### It plays when you are away

![Batting yarn, stalking a wind-up mouse, swatting a feather, looking for the laser dot on its own nose, hugging a plush fish](docs/toys.png)

Leave the mouse alone for a few seconds and your pet starts to play. Every kind of pet has its own toys: yarn and a feather for cats, a ball and a bone for dogs, bamboo for the panda. You choose the toy, or let it be a surprise.

![Pointer with its bone, a fox bouncing a ball on its nose, Puppy in sunglasses sipping juice, and a bored Puppy with a big bow](docs/more-toys.png)

Any pet can also put on sunglasses and sip a glass of juice, or tie on a big bow and be thoroughly bored. And there is a ball of yarn for you, to throw around the screen.

More: [Toys](docs/features/toys.md)

### Give it a treat

![A cat with a fish, a puppy with a bone, a panda with bamboo, and a happy bunny](docs/treats.png)

Choose **Give a treat** in the menu. Dogs get a bone, bears and pandas get bamboo, and the other pets get a fish. Three bites, and your pet is happy.

More: [Treats](docs/features/treats.md)

### Make your own

![The settings in both designs, with a cat, a bulldog, a panda and a cat in a Santa hat](docs/make-your-own.png)

Change the colours, pattern, eyes, ears and tail. Add glasses, sunglasses or a birthday hat. Use any emoji or your own picture, or press **Surprise me**. The settings window comes in two designs: red yarn and golden pet parts.

More: [Style editor](docs/features/style-editor.md)

### Six superheroes, on the Mac only

![Voltpaw, Emberfox, Frostbun, Bouldor, Duskclaw and Novahound](docs/heroes.png)

Move fast or click to see their powers: lightning, fire, ice, earthquakes, shadow and stardust. [Watch them in action](https://www.youtube.com/shorts/15-0VEQwVsY).

More: [Superheroes](docs/features/superheroes.md)

### It speaks your language

![The language picker, where every language has its own word for what the pet says](docs/languages.png)

ភាសាខ្មែរ, English, Français, 한국어 and 简体中文. The app follows your computer, and the speech bubble at the top of its window changes the language. Yours isn't there? [Translate it](Languages/README.md): it is one small text file, and you don't need to code.

More: [Languages](docs/features/languages.md)

### Sounds and menu

- [Sounds](docs/features/sounds.md): every kind of pet has its own voice, and clicks, purrs and falls have soft effects. You can turn them off.
- [Menu and shortcut](docs/features/menu-and-shortcut.md): your pet's head sits next to the clock or in the menu bar. From its menu you change the style, throw the yarn or swap the click dot for a laser pointer.

## Build it yourself

- **Windows:** `dotnet build windows` (needs the .NET SDK)
- **Mac:** `./build.sh` (needs Xcode's command line tools)

[Commands and conventions](AGENTS.md) has the rest: how to run it, test it and change it.

## More

- [Architecture](docs/architecture.md): how the two apps are built, and where everything is
- [Decisions](docs/decisions/README.md): why it is built this way

## Credits

Based on [Cat Cursor](https://github.com/brocketdesign/cat-cursor) by brocketdesign ([watch its video](https://github.com/brocketdesign/cat-cursor/releases/latest/download/cat-cursor-square.mp4)), which was inspired by the "Cat cursor" concept by [bitan paul (@bitan_builds)](https://x.com/bitan_builds/status/2136065279038029899). All code and drawings here were made from scratch.

## License

The work added in this project is under the [MIT license](LICENSE). The parts that come from Cat Cursor belong to brocketdesign and are not covered.
