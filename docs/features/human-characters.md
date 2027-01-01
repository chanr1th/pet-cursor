# Human characters

![Nezha flies, punches the pointer, pulls with a ribbon, turns a somersault, giggles, gets dizzy, sleeps, sits, kicks a shuttlecock, thrusts his spear, wears the Huntian Ling, rides on a flying pig, carries a big wooden club, has a round stomach after a pot of soup, shows his kung fu, takes a pee break, drinks juice, is bored, and catches his treat](../nezha-moves.png)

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
| Move the mouse | Skates through the air on his Wind Fire Wheels (风火轮), one under each foot, with a red scarf behind him. The faster, the lower he bends and the bigger the flames |
| Click | Punches the pointer with the left fist; right click: the right one; middle click: both |
| Drag | Pulls with his red ribbon |
| Scroll | Turns somersaults |
| Change the volume | Waves and says hello, with a laugh from ear to ear |
| Shake gently | Giggles and turns around |
| Shake hard | Gets dizzy and has to sit down |
| Open an app | Folds his arms and taps his foot while a ring of sparks goes round above his head |
| Give him a [treat](treats.md) | Three candied haws on a stick fall past his face. He catches them in front of his chest, and eats them one by one |
| Nothing | Makes funny faces, sits down with his legs crossed, plays, and sleeps on his back |

### Funny faces

![Nezha's nine idle actions, with their numbers](../nezha.png)

The first one comes after 3 quiet seconds, and the next ones after another 3 to 6. They always come in this order, and stop as soon as something happens:

1. Points at you and laughs from ear to ear
2. One big eye, one small eye, all teeth, and wiggling fingers
3. Fills his cheeks with air, with a wide-eyed stare and a small pinched mouth, until he can't any more
4. Makes a heart with his hands
5. Drops sunglasses on his nose, and looks at you over the top
6. Puts his palms together and bows
7. Waves, with a friendly smile that has one tooth missing
8. Cries big tears, and then peeks if anybody noticed
9. Scratches his head with a shy smile, warm cheeks and big round eyes

In the [settings](style-editor.md), the numbered choices under **Idle actions** in the last tab show one of them again and again.

**Idle** under the preview in the [settings](style-editor.md) shows the next one right away.

### Items

People have their own items and their own choice in the **Cursor** tab, so choosing one never changes the toy of the pets.

| Item | What happens |
|---|---|
| Shuttlecock | Four kicks from foot to foot, a very high one, and then it lands on his head |
| Fire-tipped spear (火尖枪) | Twirls it, thrusts three times until the tip burns, and stands there like a hero until he has to wink |
| Big wooden club | Carries it on his shoulder, heaves it up beside his head with both hands, although it is a little too heavy for him, and lets it crash onto the ground twice, so that the dust flies. Then he stands it beside him, winks, and heaves it back onto his shoulder. It is tied up with rope and full of thorns |
| Flying pig | Rides on a fat pig that beats its ears like wings. It is a bumpy ride, and the pig gets a pat at the end |
| Big pot of soup | Smells it, lifts the whole pot to his mouth, drinks it empty in four big gulps and throws the pot over his shoulder. Then his stomach is so round that his vest hardly fits: he wipes his mouth, pats his stomach and laughs, and after a burp it gets flat again. He always finishes, unless somebody comes back |
| Kung fu opera | Shows off his kung fu as in a Chinese opera: he snaps from pose to pose, whirls around on one leg, and freezes low down, with one leg far out and a glare. He always finishes the show, unless somebody comes back |
| Pee break | Shows children what not to do in somebody's home. He turns round and trots off with his back to us, and stands in front of a big jade pot. He spreads out his left hand, and the water runs into the pot. He is always dressed |
| Glass of juice | Drinks through a straw, with sunglasses on |
| Bored | Lies flat on his side with his head on one hand and a blade of grass between his lips, looks around under heavy lids for something to do, and sighs |

The wheels are only for flying: while he follows the mouse, pulls, turns a somersault, or spins until he is dizzy. For everything else he puts them away and is on the ground. They are always behind him.

### The Qiankun Ring and the Huntian Ling

He always has a thin golden ring around his neck. **Qiankun Ring** (乾坤圈) under **Wearing** in the [settings](style-editor.md) changes it into a thicker, glowing one with red beads. **Huntian Ling silk** (混天绫) in the same list is a long, thin red ribbon that floats around him, as in the film: it goes behind his head, swings out in a wide arch on both sides, lies over his arms, and its ends float away. Waves run along it all the time, and it turns over again and again, from its bright side to its dark one. It trails behind him when he flies, takes the place of his scarf then, and never goes in front of his face.

Both are for people only. A collar with a bell and a bow are for pets only.

### Another person

A style with the kind `person` is a human character. The colours of skin, hair, eyes, vest, trousers and sash belong to the style, and so do the size of the head, the ears, the eyes and the body. **Surprise me** picks them by chance.

## Limits

- Every person has Nezha's hair, clothes and wheels so far. Someone who looks different needs new shapes in `Person`.
- A person can have at most 230 shapes, more than a pet, because the flying pig and the Huntian Ling are parts of the picture. The logic tests check this for every move, face and accessory.
- People can't wear a cape, because it would hide the sash and the ribbons.
- He laughs in the same voice for hello and for giggling. Each can be [switched off](sounds.md) on its own.
- The spear, the club, the pig, the soup, the kung fu, the pee break and the wheels make no sounds.

## TODO

- TODO: confirm which of the nine idle actions stay.
