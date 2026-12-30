# Human characters

![Nezha flies, punches the pointer, pulls with a ribbon, turns a somersault, giggles, gets dizzy, sleeps, sits, kicks a shuttlecock, thrusts his spear, whirls his silk, rides on a flying pig, takes a pee break, drinks juice, and is bored](../nezha-moves.png)

## Purpose

Not everybody wants a pet. Nezha is the first human character: he skates after the mouse on two burning wheels, and makes faces when there is nothing to do.

## Code paths

| What | Mac | Windows |
|---|---|---|
| Shapes, hands, clothes, and the things they hold | `Sources/Person.swift` | `windows/Person.cs` |
| Moves, funny faces and games | `Sources/Moves.swift` | `windows/Moves.cs` |
| Skin, hair, faces and fire | `personSource` in `Sources/Renderer.swift` | `windows/person.hlsl` |
| When a funny face is due | `amuse` in `Sources/Pose.swift` | `amuse` in `windows/Pose.cs` |
| The character and its colours | `Style.builtins` in `Sources/Style.swift` | `Style.Builtins` in `windows/Style.cs` |

## How it works

| What you do | What he does |
|---|---|
| Move the mouse | Skates through the air on his Wind Fire Wheels (风火轮), one under each foot, with his red silk behind him. The faster, the lower he bends and the bigger the flames |
| Click | Punches the pointer with the left fist; right click: the right one; middle click: both |
| Drag | Pulls with his red ribbon |
| Scroll | Turns somersaults |
| Change the volume | Waves and says hello, with a laugh from ear to ear |
| Shake gently | Giggles and turns around |
| Shake hard | Gets dizzy and has to sit down |
| Open an app | Folds his arms and taps his foot while a ring of sparks goes round above his head |
| Give him a [treat](treats.md) | Catches three candied haws on a stick, and eats them one by one |
| Nothing | Makes funny faces, sits down with his legs crossed, plays, and sleeps on his back |

### Funny faces

![Nezha's eight funny faces, with their numbers](../nezha.png)

The first one comes after 3 quiet seconds, and the next ones after another 3 to 6. They always come in this order, and stop as soon as something happens:

1. Points at you and laughs from ear to ear
2. One big eye, one small eye, all teeth, and wiggling fingers
3. Fills his cheeks with air until he can't any more
4. Makes a heart with his hands
5. Drops sunglasses on his nose, and looks at you over the top
6. Puts his palms together and bows
7. Waves
8. Cries big tears, and then peeks if anybody noticed

In the [settings](style-editor.md), the numbered buttons under **Idle actions** show one of them again and again.

**Idle** under the preview in the [settings](style-editor.md) shows the next one right away.

### Items

People have their own items and their own choice in the **Cursor** tab, so choosing one never changes the toy of the pets.

| Item | What happens |
|---|---|
| Shuttlecock | Four kicks from foot to foot, a very high one, and then it lands on his head |
| Fire-tipped spear (火尖枪) | Twirls it, thrusts three times until the tip burns, and stands there like a hero until he has to wink |
| Huntian Ling silk (混天绫) | Whirls the red ribbon beside him, writes an eight into the air, and then it dances around him on its own |
| Flying pig | Rides on a fat pig that beats its ears like wings. It is a bumpy ride, and the pig gets a pat at the end |
| Pee break | Turns his back on us and uses a jade pot with a golden rim, his left hand spread out. He looks up, checks over his shoulder that nobody watches, shivers, and comes back very pleased with himself |
| Glass of juice | Drinks through a straw, with sunglasses on |
| Bored | Lies flat on his side with his head on one hand and a blade of grass between his lips, looks around under heavy lids for something to do, and sighs |

The wheels are only for flying: while he follows the mouse, pulls, turns a somersault, or spins until he is dizzy. For everything else he puts them away and is on the ground. They are always behind him.

### The Qiankun Ring

He always has a thin golden ring around his neck. **Qiankun Ring** (乾坤圈) under **Wearing** in the [settings](style-editor.md) changes it into a thicker, glowing one with red beads. It is for people only. A collar with a bell and a bow are for pets only.

### Another person

A style with the kind `person` is a human character. The colours of skin, hair, eyes, vest, trousers and sash belong to the style, and so do the size of the head, the ears, the eyes and the body. **Surprise me** picks them by chance.

## Limits

- Every person has Nezha's hair, clothes and wheels so far. Someone who looks different needs new shapes in `Person`.
- A person can have at most 140 shapes, more than a pet, because the flying pig is a part of the picture. The logic tests check this for every move, face and accessory.
- People can't wear a cape, because it would hide the sash and the ribbons.
- He laughs in the same voice for hello and for giggling. Each can be [switched off](sounds.md) on its own.
- The spear, the silk, the pig, the pee break and the wheels make no sounds.

## TODO

- TODO: confirm which of the eight funny faces stay.
