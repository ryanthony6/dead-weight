# Dead Weight

<a href="https://cdn.jsdelivr.net/gh/ryanthony6/dead-weight@78f843d/media/trailer.mp4"><img src="media/trailer.gif" width="100%" alt="Gameplay: throwing the anchor, the Drop, the whale and the bosses"></a>

*Click to watch the [full 49-second trailer with sound](https://cdn.jsdelivr.net/gh/ryanthony6/dead-weight@78f843d/media/trailer.mp4).*

Your ship went down and the crew won't stay down. You are the last diver aboard, and the only weapon left is the anchor.

Dead Weight is a top-down pixel action roguelite made with Godot. A run goes down through 24 rooms and takes about 20 minutes.
Below that there are two ways on: a stage most divers never see, with something bigger asleep under it, and a drowned city with kings of its own.

## Play

**[Download DeadWeight.exe](../../releases/latest)** (Windows, 64-bit), then double-click it. Nothing to install.

The file isn't signed, so Windows may say it comes from an unknown publisher. Choose **More info**, then **Run anyway**.

On other systems, open the project in [Godot 4.8](https://godotengine.org) and press F5. Only Windows has been tested.

## How it works

You have one anchor and two buttons.

| | Anchor in hand | Anchor out |
|---|---|---|
| **Attack** | Throw it | Haul it back through everything on the way |
| **Move** | Roll | Zip along the chain to it and slam |

So every throw asks: bring the anchor to me, or bring me to the anchor?

Press attack just as it reaches your hand and the next throw is a **Heave**, much harder than usual. Mashing spoils it,
and so does hauling before the anchor has landed.
Give the anchor room to swing: up close it hits softly. Rolls, zips and the whale take a moment to come back.

The anchor does more than hit things. Stuck in the floor, it holds you against currents and a rolling deck. It hooks mines and
powder kegs so you can fling them, trips anyone who runs into the tight chain, and knocks enemies overboard. Land enough good hits and
you can call a ghost whale up through the floor.

| Keys | Keyboard and mouse | Gamepad |
|---|---|---|
| Walk, aim | WASD, mouse | Left stick, right stick |
| Attack | Left click or J | RT |
| Roll or zip | Right click, Space or K | LT |
| Whale | E or middle click | LB |
| Buy | E | A |
| Pause | Esc | Start |

## What's down there

| | |
|---|---|
| ![The Wreck](media/shot-wreck.png) **The Wreck.** The deck still rolls and the cannons still fire. | ![The Reef](media/shot-reef.png) **The Reef.** Currents, geysers and coral that bounces the anchor. |
| ![The Trench](media/shot-trench.png) **The Trench.** Dark, mined, and full of holes. Light the crystals. | ![The Drop](media/shot-drop.png) **The Drop.** Sink between depths. Faster pays better. |
| ![The Midnight](media/shot-midnight.png) **The Midnight.** Something else brought a light too. | ![The Morning Star](media/shot-boss.png) **The Morning Star.** One of fourteen bosses. It points at everyone. |
| ![Atlantis](media/shot-atlantis.png) **Atlantis.** When the holes in the floor light up, step off them. | ![The Twin Kings](media/shot-kings.png) **The Twin Kings.** One crown was never enough. |
| ![Atlas](media/shot-atlas.png) **Atlas.** He has never once put it down. Help him. | ![Poseidon](media/shot-poseidon.png) **Poseidon.** Every drop of it is his, and so is your whale. |

- 11 kinds of enemy and 14 bosses, each with a weakness it lays on you for the fight
- 40 charms that change the throw, the chain, the haul and the slam
- Goals besides fighting: ring the bells, haul the strongbox, cross the drop
- 5 anchors and permanent upgrades to buy with brass
- Keyboard and mouse, keyboard only, or gamepad

The [player's guide](docs/guide.md) covers enemies, charms and bosses. It has spoilers.

## Working on it

Open the folder in Godot 4.8. To export, install the Windows export templates and run:

```
godot --headless --path . --export-release "Windows" build/DeadWeight.exe
```

All art, sound, music and lettering is made by the Python scripts in [`tools/`](tools), which need numpy and Pillow. No outside assets are used.
Run them from inside `tools`:

```
python make_actors.py
python make_font.py
python make_world.py
python make_extra.py
python make_sleeper.py
python make_bosses.py
python make_midnight.py
python make_base.py
python make_shipworm.py
python make_atlantis.py
python make_merman.py
python make_kings.py
python make_atlas.py
python make_tide.py
python make_audio.py
```

- [docs/architecture.md](docs/architecture.md): how the code fits together, sprite sheets, sounds, and test flags
- [docs/design.md](docs/design.md): the ideas and rules behind the game
- [tools/trailer](tools/trailer): how the trailer is recorded and cut

## Licence

[MIT](LICENSE), for the code and for the art, sound, music and lettering. Use, change or sell any of it, as long as you keep the copyright notice.

`DeadWeight.exe` contains the Godot Engine, which has its own [MIT licence](https://godotengine.org/license):
Copyright (c) 2014-present Godot Engine contributors, Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur.
