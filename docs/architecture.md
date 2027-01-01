# How the code fits together

Godot 4.8, GDScript, typed where it helps. Nodes are built in code; the only scene is `scenes/main.tscn`.
Coordinates are pixels at 480x270. Tiles are 16 px.

```
Main (scripts/main.gd)            run flow: title -> lobby -> rooms -> rewards -> death or victory -> lobby
├─ World (scripts/world.gd)       one room in play: actors, waves, camera, hitstop, shake
│  ├─ Room (scripts/room.gd)      layout, baked floor and wall image, collision, flow field
│  ├─ actors (y-sorted)           Player, Anchor, Enemy, Prop, Pickup, Door
│  ├─ Bullets (scripts/bullets.gd)
│  └─ Fx (scripts/fx.gd)          particles, numbers, rings, lightning, decals
└─ UI (scripts/ui/ui.gd)          HUD and every menu, on a CanvasLayer
Game (autoload)                   run state, saved progress, settings
Sfx (autoload)                    sound effects and music
```

## Where things are

| Area | Files |
|---|---|
| Art | `tools/pix.py`, `tools/make_actors.py`, `make_world.py`, `make_extra.py`, `make_sleeper.py`, `make_bosses.py`, `make_midnight.py`, `make_base.py`, `make_shipworm.py`, `make_atlantis.py`, `make_merman.py`, `make_kings.py`, `make_atlas.py`, `make_tide.py`, `make_font.py`; output in `assets/sprites`, `assets/fonts`, `assets/icon.*` |
| Sound | `tools/make_audio.py`, `assets/audio`, `scripts/sfx.gd` |
| Screens and HUD | `scripts/ui/` |
| Diver and anchor | `scripts/player.gd`, `scripts/anchor.gd`, `scripts/charms.gd`, `scripts/gear.gd` |
| Enemies and bosses | `scripts/enemies/` |
| Rooms, traps and goals | `scripts/layouts.gd`, `scripts/layouts_extra.gd`, `scripts/terrain/`, `scripts/objectives/`, checked by `tools/check_layouts.gd` |
| The Drop, the whale, room atmosphere | `scripts/drop.gd`, `scripts/breach.gd`, `scripts/ambience.gd`, shaders in `scripts/fx/` |
| The lobby and its furniture | `scripts/lobby.gd`; its pages are `scripts/ui/locker.gd` and `book_page.gd` |
| Run state, saving, prices of permanent upgrades | `scripts/game.gd` |

## Input actions

`move_left/right/up/down`, `aim_left/right/up/down` (right stick), `attack` (left mouse, RT, J),
`dodge` (right mouse, Space, LT, K), `special` (E, middle mouse, LB), `interact` (E, A button; only in the base and the shop, where `special` does nothing), `pause` (Esc, Start).
Menus use the built-in `ui_*` actions and the mouse.

## Physics

Layer 1 is walls. Only walls and solid props are physics bodies. Player and enemies are `CharacterBody2D`
with mask 1. All damage is plain distance checks against `radius`; fast things sweep a segment.

## One step of the game

`World._physics_process` steps everything by calling `tick(dt)` in a fixed order: diver, anchor, rising enemies,
enemies, bullets, gear, the curse, props, pickups, bombs, doors, shop, lobby, effects, waves, camera. Hitstop skips the step, slow motion
shrinks `dt`. So game objects never use `_process`, and time inside a room is counted from `dt` or `world.later()`.

`Layouts` holds the room interiors as text, `Waves` decides who turns up, `Shop`, `Door`, `Pickup`, `Prop` and `Bomb`
are what their names say. `Art` loads and caches sheets. `Tutorial` runs in the first room until it was finished once.

## World API

```gdscript
class_name World extends Node2D
signal cleared                                  # last wave dead
signal door_entered(reward: StringName)
signal player_died
var player: Player
var room: Room
var enemies: Array[Enemy]                       # alive only
var bullets: Bullets
var fx: Fx
func start_room(run: Game.Run) -> void
func spawn(kind: StringName, pos: Vector2, opts := {}) -> Enemy     # opts: elite, no_drop, instant
func shake(amount: float) -> void               # 1 light, 3 heavy, 6 boss
func hitstop(seconds: float) -> void
func explode(pos: Vector2, radius: float, damage: float, hurts_player := false, source := "") -> void
func enemies_near(pos: Vector2, r: float) -> Array[Enemy]
func hurt_player_circle(pos: Vector2, r: float, source: String) -> bool
func hurt_player_segment(a: Vector2, b: Vector2, r: float, source: String) -> bool
func free_spot(near: Vector2, r := 60.0) -> Vector2
func touching(a: Vector2, b: Vector2, r: float) -> Array[Enemy]     # along a segment; skips `gone` enemies
func later(seconds: float, what: Callable) -> void                  # game time, dropped when the room ends
func set_gloom(amount: float, time := 1.0) -> void                  # 0 usual light, 1 nearly black
func drop(kind: StringName, pos: Vector2, count: int, worth := 1) -> Array[Pickup]   # pearl, brass, air, chest
func call_off(e: Enemy) -> bool                 # cancels a spawn that hasn't surfaced yet
func may_attack(who: Enemy) -> bool             # caps how many ordinary enemies swing at once
var over: bool                                  # nothing can hurt any more: death or final victory
```

```gdscript
class_name Bullets extends Node2D
# kind is a frame of bullets.png: shot, spine, pearl, ink, spark, wave, star, glyph
func fire(kind: StringName, pos: Vector2, vel: Vector2, opts := {}) -> void   # opts: radius, life, accel, turn, source
func ring(kind: StringName, pos: Vector2, count: int, speed: float, offset := 0.0, opts := {}) -> void
func clear() -> void
```

```gdscript
class_name Fx extends Node2D
func burst(pos, color, count := 8, speed := 90.0, opts := {})   # square pixel particles
func bubbles(pos, count := 6)
func number(pos, amount, color := Color.WHITE, big := false)
func text(pos, string, color)
func ring(pos, radius, color, time := 0.3, width := 2.0)        # expanding shockwave
func warn_circle(pos, radius, time) -> Mark                      # enemy telegraph, fills up over time
func warn_line(from, to, width, time) -> Mark                   # keep it in Enemy.warning and it goes when the enemy dies
func cancel(mark)                                               # takes a warning back
func bolt(from, to, color)                                      # lightning
func decal(pos, color)                                          # stays on the floor
func ghost(sprite: Sprite2D, color, time := 0.2)                # afterimage
```

```gdscript
class_name Room extends Node2D
var size: Vector2i            # in tiles
var rect: Rect2               # playable area in pixels
func solid_at(pos: Vector2) -> bool
func flow_dir(pos: Vector2) -> Vector2          # unit vector along the shortest path to the player
func line_clear(a: Vector2, b: Vector2) -> bool
```

## Player and anchor, what the UI may read

```gdscript
class_name Player extends CharacterBody2D
var anchor: Anchor
var aim: Vector2                                # unit vector
var device: StringName                          # &"mouse", &"pad" or &"keys", whichever was used last
func heave_left() -> float                      # 1..0 while the Heave window is open, else 0
func dodge_ready() -> float                     # 0..1, 1 means the roll is ready
signal hurt_taken; signal heaved(streak: int); signal fumbled
signal did(what: StringName)                    # throw, haul, zip, heave, roll
var drift: Vector2                              # outside push in px/s; set it every tick, cleared after use
func take_hit(from: Vector2, source: String) -> bool
func strike(enemy, base, how, dir, push, from, heave := false) -> bool   # every blow goes through here, so charms do too
```

`Anchor.pin(at)` jams the anchor somewhere, even mid-flight. `Anchor.state` is one of `Anchor.HELD, FLYING, STUCK, RETURNING`. `Game.run.streak` is the Heave streak.

`world.gear` (`scripts/gear.gd`) holds everything a charm leaves in the room. Its blows go through `Gear._nick`: `e.hurt` with the kinds `chain`, `burn` or
`bolt`, never `Player.strike`, so they can't set each other off. Those kinds don't feed the red Countess, open the Lantern or crack the Stargazer.

## Enemies

`scripts/enemies/enemy.gd` is the base; one file per kind named after it (`crab.gd`, `bosun.gd`).

```gdscript
class_name Enemy extends CharacterBody2D
var kind: StringName; var title: String         # shown as "Killed by <title>"
var max_hp := 20.0; var hp: float
var radius := 8.0; var speed := 40.0
var weight := 1.0                               # knockback is divided by this
var touch := true                               # contact costs the player 1 air
var flying := false                             # ignores the flow field and pits
var boss := false; var elite := false
var stun := 0.0; var chill := 0.0; var burn := 0.0; var warded := false
var facing := Vector2.RIGHT
var sprite: Sprite2D                            # hframes set, animate with frame
func ready_up() -> void                         # override: set stats and sprite
func think(dt: float) -> void                   # override: set velocity, change state
func hurt(hit: Hit) -> bool                     # false when blocked. Handles flash, knockback, numbers, death
func blocks(hit: Hit) -> bool                   # override: crab shield, closed clam
func on_death() -> void                         # override: puffer burst and so on
signal died(enemy)
var knock: Vector2; var drift: Vector2          # knockback, and an outside pull cleared every tick
var attacking := false                          # set while swinging, for world.may_attack()
var gone := false                               # out of reach (burrowed, dying) but still alive for `cleared`
var rising: float                               # seconds until it surfaces
func path_dir() -> Vector2; func set_sprite(sheet, frames, offset); func animate(first, count, fps); func face(dir)
```

`Hit` (`scripts/hit.gd`): `damage`, `dir`, `push`, `kind` (`throw`, `haul`, `zip`, `slam`, `chain`, `bolt`, `blast`, `whale`, `wall`, `burn`), `from: Vector2`, `heave: bool`.

Strip frames unless noted: 0-3 move, 4 wind-up, 5 attack. Everything faces right; flip for left.

## The Sleeper

`scripts/enemies/sleeper.gd` runs the fight and keeps the only health bar; `sleeper_hand.gd` and `spawnling.gd` are its actors.
Its parts are in `scripts/enemies/sleeper/`:

| File | Does |
|---|---|
| `rift.gd` | folded space: pairs of wrong doors, and the sides of the room meeting in phase 3 |
| `gaze.gd` | the sweeping beam and the sheltered ground behind pillars |
| `dreams.gd` | copies of the diver that repeat a throw |
| `pillar.gd` | pillars that rise, shelter and break |
| `look.gd` | head, body, wings, seal and light |
| `coach.gd` | how the dev bot plays this fight |

- `world.rift` is null in every other room. `rift.cross(a, b)` returns the `Fold` a step goes into, or null. The anchor keeps the
  folds its chain runs through in `Anchor.folds`, from the diver outwards; haul, zip, chain and barbs all follow that list.
- Moves are lists of `[seconds to wait, move]` in `_new_set()`, one set per cycle and phase. `_go()` starts a move.
- `Run.kind()` says whether a room is a fight, a rest or a boss. `Game.ROOMS` is how many rooms each depth has. Depth 3
  (`Game.MIDNIGHT`) has three bosses, depth 4 (`Game.CITY`) two rooms: 0 is the rest, 1 the Sleeper.
- `Game.TIDE` (depth 7) below Atlantis is built the same way: 0 is the rest, 1 Poseidon.
- `Run.won_at` is the time the Undertow fell. From then on the run counts as won, whatever happens below. `Game.bank()` saves the win and the
  brass so far; it and `end_run()` can be called any number of times without counting anything twice.
- `Hit.pierce` ignores `blocks()` but not wards. Star Iron sets it. The Trident's `SKEWER` is in `Anchor._hit_enemies`.

## Poseidon

`scripts/enemies/poseidon.gd` runs the fight. Its parts are in `scripts/enemies/poseidon/`:

| File | Does |
|---|---|
| `trident.gd` | the trident once it has left his hand: in flight, in the floor, in the tug of war, flying home. A `Cargo`, so the anchor hooks it like a mine |
| `his_whale.gd` | the diver's whale while she is his: taking her, her shadow, and where she comes up |
| `sea.gd` | sharks down their lanes and swordfish, each showing its line first |
| `flood.gd` | the turning water of the last phase, a feature |

- `Cargo.resists()` is asked on every haul. While it says true the anchor keeps its hold and the haul was only a tug. During the tug he sets `Player.snared`, so the dodge button
  rolls. He wins it when the trident reaches his feet, or after 9 s (`LONGEST`), so it can't be held for ever.
- `Boss.holds_whale()` says whose she is. The HUD draws whale and dial in his colour by it, `World.charge` and `_whale_ready` go by it too. `whale_called()` decides where she
  comes up, and `whale_may_come()` is false while a call would be wasted. `Breach.come_for_diver()` is the same whale hunting the diver.
- `KingsFlood.push_at` also takes back what the wave and the whirlpools would do near a pit, so nothing in the hall carries the diver over an edge.
- `die()` only brings him to his last moment (`last`). `torn_away()` during that ends it: the trident flies home through him, and then he really dies.
- His sheets have one trident-free body per pose; the trident is a sprite of its own, placed by `HANDS`, which `make_tide.py` prints.

## The other bosses

Each boss is one file in `scripts/enemies/` on top of `boss.gd`. Names, card, line and weakness are in `Game.BOSSES`, where they live in
`Game.BOSS_ROOMS`, their arenas in `Layouts.ARENAS`. `Run.boss_kind()` is who lives in the current room, `Run.beaten` who has fallen.

| Boss | Its twist |
|---|---|
| `shipworm.gd` | `parts/worm_holes.gd` opens and closes pits (`Room.open_pit`, `close_pit`), `parts/masts.gd`, `shipworm_tail.gd` |
| `bosun.gd` | `parts/powder_keg.gd`, a loose keg with a fuse, and `parts/hull_guns.gd`, a terrain feature the boss installs |
| `clam.gd` | `great_pearl.gd`, `parts/noose.gd`, `parts/shock_rings.gd` |
| `undertow.gd` | `parts/tidal_wave.gd`, `parts/ink_pools.gd` and `parts/whirlpools.gd`, also a feature; its pull is an ordinary `push_at`, so a planted anchor holds |
| `countess.gd` | `countess_copy.gd` for the ink and the waltz, `parts/blood_drops.gd` |
| `starfish.gd` | `parts/star_beams.gd` for the lasers, and arms that come loose |
| `barreleye.gd` | `parts/light_shafts.gd`, `parts/jelly_strings.gd` and `parts/constellation.gd` |
| `isopod.gd` | `parts/graves.gd`, `parts/headstone.gd`, `pillbug.gd`, `undertaker_shell.gd`, `parts/roll_path.gd`, `flung_plates.gd`, `whale_bones.gd` |
| `lantern.gd` | `parts/warm_light.gd`, `lure.gd`, `suitor.gd`, and `mirage.gd`, a false fish hung on a false lure |
| `merman.gd` | `parts/belly_wave.gd`, a ring with two gaps, and `parts/gold_anchor.gd`, his anchor on its chain |
| `kings.gd` | `king.gd`, one of the two men, and `parts/king_sparks.gd` |
| `atlas.gd` | `atlas_arm.gd`, one of his two arms, and in `atlas/`: `columns.gd` (plates and columns), `dome.gd` (falling glass, water, and the parts that come down for good), `boulder.gd`, `look.gd` |
| `sleeper.gd` | `sleeper/nightmare.gd`, one ghost attack per phase from `Run.beaten` |
| `poseidon.gd` | see above; it borrows `parts/tidal_wave.gd` and `parts/whirlpools.gd` from the Undertow |

- **Weaknesses.** `World.start_room` sets `Run.weakness`, `Boss.die` and the next room clear it. `leaden`, `brittle` and `waterlogged` are read in
  `player.gd`, `dread` in `World.charge`, `bleeding` in `Player.take_hit` (it calls `Boss.feed`) and `Pickup`, `outranked` in `World.charge`, `drawn` in `lantern.gd`, `dazzled` in `player.gd`, `watched` in
  `Bullets.tick`, `rusted` in `Anchor._return`, `frayed` in `Anchor.throw`, `divided` in `Run.stacks`, `burdened` in `Anchor._fly`. So ask `run.stacks(id)` for what a charm does and `run.charms` for how
  many there are. `random` does nothing by itself: `RandomMan._lay` puts one of the others
  (`TRICKS`, those that need nothing from their own boss) in its place at the start and with every phase, and the HUD announces each.
- **Two men, one boss.** `Kings` is `world.boss`: it keeps the health, phases and death, but is always `gone`, so nothing can touch it, and it stands wherever the king worth hitting is.
  Each `King` is a `Boss` too, for the hugging and the short stuns, and stands in `world.enemies` like anyone else. His `hurt` borrows the health, and `check_phase` and `die` hand it back.
  So charms that pick an enemy find the men: Storm Glass takes the elder unless he wears the crown, burns and chills are on one man only, and a whale, a slam or a throw that reaches both
  counts twice. `Kings.poise_marks()` feeds the crowns beside the bar.
- **Holes.** `WormHoles` only digs where all twelve tiles round the hole are floor, away from the doors and the start, so the room can't be cut in two. Six are open at most.
- **Hugging.** `Boss._mind_hugs` throws off whoever stays closer than `hug_reach` for `hug_patience` seconds, after a warning. `can_shrug()` says
  when it is allowed to.
- **Short swings.** `Anchor.swing` is the weight behind the blow being struck. It grows with the length of chain up to `RUN_UP`, and a haul that
  starts before the anchor has landed keeps only `YANKED` of it. `Anchor.full` says whether the last haul had all of it, and only then does the
  catch open the Heave window.
- **Ground that goes.** `AtlasDome.groan(part, seconds)` marks a part of the floor and then closes it: its tiles become walls with a body of their own, and the diver, the anchor and whatever
  lies there are put back on the floor. Ask `Atlas.ground()` for what is left, as `Room.rect` stays what it was. Atlas himself closes the tiles he kneels on as if they were a prop, so the
  anchor flies over them, and opens them again when he sits down.
- **Nobody hurt.** `Boss.blows_up` off means no bang at the end, for a boss who only stops.
- **Streak.** `Player.strike` adds to `Run.streak` on the first hit of a Heave. `Player.on_catch` clears it if the last Heave hit nobody.
- `Boss.blows_up` off means no bang at the end, for a boss who only leaves.
- `Player.burden` counts what clings to the diver; whoever clings adds to it every tick.
- `advice()` and `peril()` on a boss are only for the test bot: where the opening is, and what the floor warnings don't show.

## The lobby

The lobby is a room like the others, so walking, throwing, doors, lamps and the camera work there as they are. `Game.idle_run()` puts a stand-in run in
place with `depth = Game.BASE`, one row past the last depth in the tables that go by depth (`Game.THEMES`, `World.DAYLIGHT`, `Ambience.EDGE` and so on),
and `run.kind()` is `lobby`. Nothing ends or banks that run, so nothing about it is ever on record. `World.start_room` builds `Lobby`, which holds the
furniture and the prompts; `world.lobby_used` tells Main to open the locker or the book, and the hatch is an ordinary `Door`.

`Main._to_base()` is the only way in: from Dive, the end screen and "Abandon run". `_go_to_room(swap)` changes `Game.run` behind the shut wipe, so
the old room never runs with the new run.

`Game.discover(id)` writes a charm, curse or weakness in the book (`Game.meta.found`) and saves at once. `Game.meta.fresh` holds those not looked at yet.
Ids must be unique across the three lists. The book itself is built from `Charms.LIST`, `UiKit.CURSES` and `Game.WEAKNESSES`.

### A dive put aside

`Main.enter_room` notes in `Game.entry` what a room is built from: the run as it came in (`Run.pack()`), a random seed and the layout before it.
The same three build the same room again. `Game.put_aside()` writes the entry, the run as it is now and `World.leftovers()` to `save_dive.dat`
next to the save. `Main._continue_run` goes back: a won room gets its leftovers and the run as it was left, any other starts over and
`Game.wear()` takes off what was used up. In the drop there is no seed, and it starts again from the top. Air lost in it stays lost.

- New fields of `Run` are saved without further work, as long as they are plain data.
- Everything random in `World.start_room` has to come from the global generator, or a room comes back different.
- Raise `Game.ASIDE` when old dives can't go on any more, for example when rooms or bosses move. They are then ignored.
- A won boss room is built without its boss. One that leaves scenery behind sets it up in a static `put_back(world)`, called from `World._put_back`,
  and keeps what it needs for that in `World.remains`. See `Kings` and `Atlas`. `--breaks` compares the scenery of both.
- `Main.can_save()` is false between two rooms, while the diver or a boss is dying, and in the base.

## UI API

```gdscript
class_name UI extends CanvasLayer
signal to_base                                  # Dive, and the way out of the end screen
signal to_title                                 # from the lobby's pause menu
signal abandon_run
var device: StringName                          # &"mouse", &"keys" or &"pad", whatever was touched last
func show_title() -> void
func show_hud(on: bool) -> void                 # the HUD polls Game.run, including breach, curse and objective
func bind(world: World) -> void                 # for the anchor and Heave indicator
func open_locker() -> void                      # pauses, like the book
func open_book() -> void
func pick_charm(options: Array[StringName], luck := 0.0) -> StringName   # coroutine, offers rerolls, pauses the tree
func offer_idol(charm: StringName, curse: StringName) -> bool            # coroutine, pauses. Applies nothing itself
func ask_dive(run: Game.Run) -> StringName       # coroutine, pauses. UiHatch.CONTINUE, UiHatch.NEW or nothing
func boss_card(index: int, name: String, line: String) -> void           # coroutine, 3 to 5 s, pauses. Call after wipe_in.
                                                # index is BOSSES[kind].card; 3, 4, 5 and 13 have their own
func depth_card(depth: int) -> void             # coroutine, 2.7 s, pauses. Call between wipe_out and wipe_in.
                                                # Depth 4, the Sunless Throne, has its own: 4.9 s
func boss_bar(boss: Enemy) -> void              # null hides it
func objective(text: String, progress := -1.0) -> void    # under the depth name. 0..1 draws a time bar, "" hides it
func banner(title: String, subtitle := "") -> void
func toast(text: String) -> void
func tip(text: String) -> void                  # empty string hides it
func show_end(won: bool, new_best: bool, deep := &"") -> void            # deep: &"lost" below the Undertow, &"won" against the Sleeper, &"tide" against Poseidon
func wipe_out() -> void                         # coroutine
func wipe_in() -> void                          # coroutine
```

UI runs with `PROCESS_MODE_ALWAYS` and owns pausing. Attack, accept or pause skips the depth cards. Boss cards
play to the end (`UiShow.can_skip`).

- Tips can name buttons: `{move}`, `{aim}`, `{attack}`, `{dodge}`, `{special}`, `{interact}`, `{pause}`. They become key caps
  for the current device. Tips and toasts move to whichever side of the screen the player isn't on.
- The objective's icon comes from `Game.run.objective`. The text and bar are only what `objective()` was last given.
- `show_end` has five endings. `(false, best)`: died. `(true, best)`: surfaced. `(true, best, &"lost")`: lost further down,
  still a win. `(true, best, &"won")`: beat the Sleeper, shown over `ending_deep.png`. `(true, best, &"tide")`: beat Poseidon, over `ending_tide.png`.
- Depth 4 has two rooms. They may be numbered 0 and 1, or 4 and 5; `UiKit.room_in` handles both.
- The boss bar sits at the bottom centre. Kinds listed in `UiHud.PHASES` get notches and one seal per phase
  (`sleeper`, `poseidon`, `atlas` and `lantern`: 65% and 30%, `countess`: 60% and 25%, `kings`: 62% and 28%).
- The dials left of the whale show the waits for the roll, the zip and the whale; the one the dodge button would use has a gold frame.
  The same wait runs round the reticle. `UiReticle.dodge_move(player)` says which move that is. A dial coming back plays `skill_ready`.
- When `Game.run.weakness` is set, it hangs over the diver for a second once the boss card is gone, plays `weakness`, then sits under the air
  until it is cleared. The boss card finds its weakness through `Game.BOSSES` and stays up long enough to read it.
- `Game.meta.sleeper_wins` above 0 puts the eye (`title_eye.png`) on the title screen, `tide_wins` the trident in the sand.
- In the Locker, an anchor with a negative `cost` shows as locked, with its `hint`, until it is in `Game.meta.anchors`.
- Curse names and texts are in `UiKit.CURSES`, in the frame order of `curses.png`, which only grows at the end. So does `Charms.LIST`.
- The end screen matches `Game.run.killer` against the boss names to show a portrait.
- Every full-screen page extends `UiScreen`; short self-playing ones extend `UiShow`.
- The game pauses when the window loses focus, except in runs started with arguments after `--`.

## Audio API

```gdscript
Sfx.play(name: StringName, pitch_var := 0.06, volume_db := 0.0, pitch := 1.0)
Sfx.music(name: StringName, fade := 0.8)        # loops; same name again does nothing. Stings play once
Sfx.stop_music(fade := 0.8)
Sfx.intensity(high: bool)                       # wreck, reef, trench, midnight, atlantis, sleeper, poseidon: fight mix (0.5 s) or calm mix (2 s), in step
Sfx.ambience(name: StringName, fade := 2.0)     # wreck, reef, trench, midnight, city, atlantis, tide; empty name stops it. On the SFX bus
Sfx.muffle(on: bool)                            # low-pass on the music while paused or at 1 air
```

A missing file prints one warning and never crashes. `intensity` starts high and is kept when the track changes,
so call `intensity(true)` when a fight starts and `intensity(false)` when the room is cleared.

Effects: throw, heave, thunk, land, haul, catch, catch_heave, zip, slam, roll, hit, hit_heavy, block, kill, smack,
inflate, burst, shoot, spine, zap, dive, bite, sing, ward_pop, spawn, pearl, brass, air, chest, charm, door, hurt, die,
crate, keg, freeze, ui_move, ui_ok, ui_back, buy, deny, roar, boss_slam, boss_die, tentacle, clam_open, clam_shut, low_air,
creak, deck_roll, cannon, cannon_ready, plank_break, overboard, boing, geyser, crystal, mine_beep, hook, fling, trip,
bell, box_drag, box_done, whale_ready, whale_call, breach, idol, curse, curse_end, fish,
sleeper_breath, sleeper_wake, sleeper_roar, hand_slam, hand_rake, gaze, gate, whisper, seal_hit, seal_crack, dream_throw, sleeper_die,
whistle, gun_out, broadside, spit_back, cloak_shut, cloak_open, countess_laugh, candle, pearl_roll, pearl_crack, lure_on, lure_out, laser_charge (0.7 s), laser (1.1 s), star_spin, arm_off, mirage, vampire, drink,
eye_turn, sight, shaft, dome_crack, string_cut, clank, curl, ball_roll (every 0.8 s, `pitch_var` 0), flip, dig, shed, moult,
fuse (2.6 s, as long as it burns), noose, thread_snap, thunderclap, wave_rise (1.4 s), wave_crash, ink_spread, flash, warm_light, grave,
jaws, trawl, latch, whirlpool, cork, spout, weakness, skill_ready, skill_wait,
plate_down (0.4 s), plate_up (0.4 s), sunbeam (every 0.8 s, `pitch_var` 0), spears_ready, spears_up, hoplite_step, hoplite_thrust, ray_glide, ray_zap,
flop, belly_bounce, munch, sandwich_drop, okay, transform (3.5 s), flex, punch, pant, pop_back, wave_bye,
spear_thrust, spear_land, bowl_fork, bowl_ring (1 s), king_down, king_up, bind, crown_pass, dome_groan (2 s), dome_fall, pillar_rise, pillar_crack,
atlas_slam, atlas_flick, atlas_slump, atlas_rest, trident_throw, trident_stick, trident_haul, shark_pass, whale_taken, whale_freed, flood_rise (3 s),
current_turn (1.3 s), poseidon_roar, poseidon_fall.

Lengths that matter for timing: `creak` 1.15 s, fits the deck warning. `deck_roll` 2.4 s, fits the lean. `breach` surges for 0.3 s,
then the whale is out, and it falls back at 1.05 s, so start it 0.3 s before the damage. `whale_call` 3.6 s. `overboard` splashes at 0.31 s.
For `bell`, `boing` and `mine_beep` pass `pitch_var` 0 and set `pitch`; the bells suit 1.0, 1.125 and 1.335.

The Sleeper: `gaze` climbs for 0.6 s, then the beam sounds for 2 s, so the beam should do harm from 0.6 to 2.6 s. Play it with `pitch_var` 0,
because players dodge by it. `sleeper_breath` 2.1 s, one breath in. `sleeper_wake` 3.0 s, the eyes open at 1.5 s. `sleeper_roar` 2.9 s.
`sleeper_die` 6.1 s, the final blow at 3.1 s and a clean chord after it. `dream_throw` 0.5 s, the copy lets go at 0.22 s.

The other bosses: `whistle` (0.86 s) and `lure_on` (0.95 s, two notes up, the second at 0.22 s) are warnings; play them with `pitch_var` 0.
`gun_out` 0.8 s, the gun locks at 0.55 s. `broadside` 1.8 s holds five shots within 0.31 s, so play it once for the whole wall.
`cloak_shut` 0.63 s, closed at 0.27 s. `cloak_open` 0.5 s. `jaws` 0.6 s, shut at once. `trawl` 2.2 s, full from 0.35 to 1.7 s.
`pearl_roll` (1.05 s) and `whirlpool` (1.8 s) swell and fade, so repeat them while the thing is there. `spout` 1.1 s and `weakness` 0.9 s start at once.
`gnaw` (0.8 s) repeats while the Shipworm is under the floor.
`skill_ready` and `skill_wait` are under 0.1 s and very quiet by design.

Atlantis: `plate_down` lands at 0.24 s, `plate_up` locks at 0.27 s. `spears_ready` (0.54 s) is a warning, six ticks that close up; play it with `pitch_var` 0.
`transform` rises for 2.6 s, holds its breath and hits at 2.7 s (`TRANSFORM_HIT` in `make_audio.py`); play it with `pitch_var` 0 and the music stopped.
`flex` is the same hit, small. `wave_bye` (1 s) is the first notes of the man's own tune.
`bowl_ring` is a warning that tightens until 0.85 s. `bind` goes tight at 0.42 s. `king_up` stands at 0.36 s. `dome_fall` hits the floor at 0.3 s, `pillar_rise` locks at 0.72 s,
`atlas_slump` (2.1 s) puts his head on the floor at 1 s. `trident_haul` strains for 0.6 s and then gives way. `current_turn` is a warning: the water stops at 0.55 s
and is running the other way by 1 s. `whale_taken` (3.5 s; it is taken at about 1 s) and `whale_freed` (3.6 s) are as long as `whale_call`. `poseidon_roar` 2.6 s. `poseidon_fall` 5.7 s, the hall coming down
at 2.6 s and calm water after it. Play `bowl_ring`, `current_turn` and the two whale calls with `pitch_var` 0.

Music: title, wreck, reef, trench, boss, shop, drop (26.7 s). `wreck_calm`, `reef_calm` and `trench_calm` are used by `intensity`.
`sleeper` (97.3 s) and `sleeper_calm` play their slow opening once, then loop from 47.12 s, inside the frantic part. Start the fight with
`intensity(false)` and call `intensity(true)` when the eyes open. `countess` (49.7 s) is a waltz whose
every fourth bar is a beat short. `lantern` (54 s) is almost silent for 12 s, full from 30 to 48 s, with little above 900 Hz, which leaves room for
`lure_on` and `jaws`. Neither has a calm mix. `starfish` (56 s) has five beats to the bar. `midnight` and `midnight_calm` (64 s) are two mixes in step.
`barreleye` (57.6 s) turns urgent at 38 s, `isopod` (52.8 s) is a funeral march that gallops from 19 s. Stings: victory, defeat. Ambience: wreck, reef, trench, midnight, city, atlantis, tide.
`atlantis` and `atlantis_calm` (72 s) are two mixes in step, in D major with a walking bass. `merman` (61.8 s) opens with two pompous bars, which come back
each time it loops. `merman_strong` (63 s) is the same tune in the minor, faster and straight instead of swung. Its first beat is a big hit meant to follow a silence,
so start it with `Sfx.music(&"merman_strong", 0.0)`: the usual fade would swallow it.
`kings` (57.6 s) is a duel of brass and a stuttering pulse, which sing together from 23 and from 46 s. `atlas` (66 s) is slow and swells from 24 s.
`poseidon` and `poseidon_calm` (97.4 s) are two mixes in step. Their opening plays once, then they loop from 13.92 s. Start with `intensity(false)` and call
`intensity(true)` when he rises. All endings share `victory`.

## Sprite sheets

Actors are listed in `tools/make_actors.py`. World sheets, in `assets/sprites`:

| File | Frame | Frames |
|---|---|---|
| `anchor` | 24x24 | anchor, grapnel, stone, star, trident. Heavy end points right, chain ring at the left edge |
| `anchor_rot` | 24x24 | 16 angles across, 22.5 degrees apart, clockwise from right. 5 rows: anchor, grapnel, stone, star, trident |
| `chain` | 6x6 | flat link, side link |
| `pearl` / `brass` / `air` | 10x10 / 10x10 / 14x14 | 4 each, spinning or wobbling |
| `crate` / `keg` | 18x22 / 16x22 | whole / plain, lit |
| `chest` | 28x24 | closed, open |
| `hatch` | 32x32 | closed, half, open. Sits in the north wall |
| `rewards` | 16x16 | charm, air, pearls, elite, shop, boss, bells, salvage, crossing, surface, deeper, dive |
| `charms` | 20x20 | in `Charms.LIST` order |
| `bullets` | 12x12 | shot, spine, pearl, ink, spark, wave, star, glyph. Directional ones point right |
| `ward` | 40x40 | 2, bubble around a shielded enemy |
| `spawn` | 24x24 | 6, water boiling before an enemy rises |
| `bomb` | 14x14 | 2 |
| `crosshair` | 17x17 | anchor in hand, anchor out |
| `hud_air` | 12x12 | full, empty, shield |
| `splat` | 24x24 | 4, white, tinted in code |
| `glow` | 64x64 | soft round light in stepped alpha, white |
| `light` | 256x256 | same, for Light2D |
| `lamp` | 16x24 | 2, hangs on wall faces |
| `tiles_wreck`, `tiles_reef`, `tiles_trench`, `tiles_midnight`, `tiles_city`, `tiles_atlantis`, `tiles_tide` | 16x16 | 8 columns x 3 rows, below |
| `logo` | about 300x96 | 1 |
| `title_bg` | 640x400 | 1, important things inside the middle 480x270 |
| `panel`, `panel_hot`, `button`, `button_hot` | 24x24 | nine-patch, 8 px margins |
| `whale` | 160x96 | shadow, nose out, breaching, full arc, falling, splash. Faces right, see-through edges |
| `whale_his` | 160x96 | the same whale in Poseidon's colours |
| `whale_icon` | 20x14 | empty, full, his |
| `cannon` | 24x20 | ready, firing, cooling. Faces right |
| `cannonball` | 10x10 | 1 |
| `pit_wreck`, `pit_reef`, `pit_trench`, `pit_midnight`, `pit_city`, `pit_atlantis`, `pit_tide` | 16x16 | middle, top edge, left edge, right edge, both sides, weak floor (still solid) |
| `bounce_coral` | 20x20 | rest, squashed, stretched |
| `geyser` | 24x40 | 0-1 calm, 2-3 bubbling, 4-5 blowing. The vent is centred at y 34 |
| `current` | 16x16 | 4, flowing right, tiles in both directions |
| `crystal` | 18x26 | dim, lit |
| `mine` | 22x22 | calm, warning, hooked |
| `bell` | 26x28 | rest, swung left, swung right |
| `strongbox` | 26x22 | chained, open |
| `target_hatch` | 32x32 | floor hatch, lit |
| `idol` | 24x30 | whole, spent |
| `curses` | 12x12 | in `UiKit.CURSES` order |
| `remora` | 16x10 | 2, the tail beats. Faces right |
| `plants_wreck`, `plants_reef`, `plants_trench`, `plants_midnight`, `plants_city`, `plants_atlantis`, `plants_tide` | 16x24 | 4 kinds, rooted at the bottom edge |
| `fish` | 10x8 | 3 kinds with 2 swim frames each, facing right |
| `foreground_wreck`, `foreground_reef`, `foreground_trench`, `foreground_midnight`, `foreground_city`, `foreground_atlantis`, `foreground_tide` | 96x96 | grows up from the bottom, hangs from the top, reaches in from the left |
| `cracks` | 40x28 | 3 |
| `portraits` | 112x96 | Bosun, Mother-of-Pearl, the Undertow, the Sleeper, the Countess, the Lantern, the Morning Star, the Stargazer, the Undertaker, the Shipworm, the man called ???, the Twin Kings, Atlas, Poseidon. Opaque, with their own background |
| `barnacles` | 14x8 | 1 |
| `drop_bg` | 480x270 | 1, tiles vertically. Open water is roughly x 115 to 365 |
| `drop_junk` | 48x24 | beam, mast, rock shelf, net |
| `diver_sink` | 26x26 | 4. The chain leaves at the bottom centre |
| `sleeper_head` | 192x136 | asleep, half awake, awake, roar, stunned. Eyes 25 px either side of the middle, 4 px below it |
| `sleeper_body` | 208x112 | seal whole, seal broken. Seal at (104, 68), bottom edge fades out |
| `sleeper_wing` | 144x128 | folded, half, spread. Right side, shoulder at the lower left corner |
| `sleeper_hand` | 80x72 | gripping, raised, slam, rake, stuck. Right hand, wrist at the top |
| `sleeper_tendril` | 20x20 | 7 segments, thick to thin |
| `seal` | 32x32 | dormant, glowing, cracked |
| `spawnling` | 28x28 | 6, the usual actor order |
| `gate` | 32x40 | 0-3 green, 4-7 violet |
| `pillar_city` | 24x44 | whole, cracked, rubble. Stands on the bottom edge |
| `ending_deep` | 640x400 | 1. The middle is kept calm for the results panel |
| `title_eye` | 640x400 | shut, half open, open. Overlay for `title_bg`, cut out around the ship |
| `city_eye` | 560x220 | shut, half open, open. The same eye with nothing in front of it, for the city arrival card |
| `countess` | 80x80 | 0-3 hover, arms drawn up, glide, cloak shut, cloak from behind and open, stunned. Faces right |
| `countess_light` | 10x10 | bright, dim |
| `lantern` | 128x96 | 0-3 swim, jaws clenched, bite, trawl, blind, eyes and teeth only. Faces right. Rod tips in the frame: swim (111, 15), clenched (109, 11), bite (97, 8), trawl (111, 17), blind (22, 24) |
| `starfish_arm` | 96x96 | 40 columns, 9 degrees apart, clockwise from right; rows calm, hot, spent. Tip 45 px from the middle |
| `starfish_core` | 48x48 | eye shut, half open, open, glaring, dazed, dead. Drawn over the arms |
| `barreleye`, `barreleye_eyes`, `barreleye_dome` | 128x96 | Body: 0-3 swim, dart, dazed, dead. Eyes: up, half way, ahead, wide open, dazed, shut. Dome: whole, one crack, two, broken. Drawn in that order at the same spot, dome centre (86, 38), facing right |
| `isopod` | 96x80 | 0-3 walk, legs raised, reap, half curled, on his back twice, dug in, dead. Faces right |
| `isopod_ball` | 56x56 | 0-7 a full turn clockwise, empty shell |
| `shipworm` | 72x92 | head just out, up, leaning, mouth open, being pulled, biting. Leans right. The middle of the hole is (36, 82) |
| `shipworm_out` | 136x60 | thrashing twice, dead. Head on the right |
| `shipworm_tail` | 72x72 | waving twice, swinging. Bottom edge in the hole |
| `mast` | 48x112 | whole, chewed through, stump. Stands on the bottom edge, fades out at the top |
| `mast_down` | 272x44 | 1, lying flat, its foot on the left |
| `merman_round` | 108x92 | 0-3 idle, waving twice, crouching, in the air, flat on his belly, getting up, belly out, sandwich in hand, biting, sad, out of breath twice, looking at the floor, no smile, "Okay.", shrugging. Faces right, ground under him at (52, 84) |
| `merman_strong` | 136x124 | 14 columns: 0-3 idle, arms crossed, drawn back, punching, bent over, flexing, anchor raised, anchor thrown, holding the chain, on the floor, leaping. 3 rows: fresh, sweating, nearly out of breath. Ground at (62, 116) |
| `merman_change` | 136x124 | 11, from looking at the sandwich to standing there in gold. Ground at (62, 116) |
| `merman_anchor` | 36x36 | 16 angles, as in `anchor_rot` |
| `merman_sandwich` | 20x16 | whole, three with bites out of them, on the floor |
| `pillbug` | 16x16 | 0-1 walk, 2-5 rolling |
| `isopod_plate` | 20x20 | 4, spinning |
| `grave` | 48x32 | mark, half dug, open, filled. Hole centre (24, 21) |
| `wave_front` | 32x48 | 4 frames, tiles sideways. Front edge at y 43 |
| `ink_pool` | 80x56 | 0-2 growing, reaching up, wiped. Centre (40, 33) |
| `snare` | 32x32 | buried, light up, lip opening, jaws wide, shut, stunned |
| `lantern_lure` | 20x20 | true, false, dead. Hangs from its top centre |
| `suitor` | 16x12 | 0-1 swim, 2-3 latched. Mouth on the right |
| `great_pearl` | 30x30 | 0-5 rolling right, 6-7 cracked |
| `hull_gun` | 28x24 | run out, fuse lit, firing. Points right, port on the left edge |
| `whirlpool` | 56x40 | 0-3 turning, corked |
| `weaknesses` | 12x12 | leaden, bleeding, brittle, drawn, waterlogged, dread, dazzled, watched, rusted, frayed, random, divided, burdened, outranked |
| `king_elder`, `king_younger` | 72x72 | 0-3 swim, wind-up, strike, in the air, leaning on the spear or holding the bowl low, lifting his brother, down, bound, kneeling. Bareheaded, facing right. Tail on the floor at (34, 62); the crown's place in each frame is in `King.HEADS` |
| `king_spear` | 80x16 | 1, points right, held at x 28 |
| `king_crowns` | 24x24 | the elder's, the younger's, the one they share. Lower rim at y 19 |
| `king_throne` | 56x80 | gold, turquoise. Stands on the bottom edge, over a wall block of three tiles by two |
| `skills` | 16x16 | roll, zip, whale, his whale |
| `tiles_base` | 16x16 | as for the depths |
| `locker` | 32x38 | shut, open |
| `book_stand` | 32x32 | 0 at rest, 1-3 a page turning |
| `base_window` | 36x28 | 4, fish and kelp outside |
| `stove` | 24x36 | 3, burning |
| `bunk` | 36x44 | 1 |
| `plate` | 36x36 | raised, pressed, tired. A weight plate, two tiles by two |
| `lion` | 28x30 | waiting, breathing, spent: facing right, then down the screen, then up it. Stands on the bottom edge |
| `spear_floor` | 16x16 | holes, holes with the points showing |
| `spear_rise` | 18x36 | half way, all the way. The floor tile it comes out of ends 5 px above the bottom edge |
| `hoplite` | 30x34 | 6, the usual actor order. No arms: `hoplite_shield` (14x26) and `hoplite_spear` (40x9) turn by themselves, both drawn pointing right |
| `ray` | 48x40 | 6, the usual actor order. Seen from above, nose to the right, turned in game |
| `atlas_head` | 80x104 | weary, straining, on the floor, looking up, at rest. Brow at (40, 36) |
| `atlas_body` | 208x120 | under the load, bent forward. Neck at (104, 44) |
| `atlas_hand` | 72x68 | holding the rim, open, fist, on its edge, ready to flick. Hand on the right of the screen, wrist at the top, except the first |
| `atlas_limb` | 32x32 | 6 balls an arm is strung from, shoulder to wrist, and a gold one |
| `atlas_sit` | 112x116 | 1, sitting at the end |
| `atlas_dome` | 512x56 | the rim of the dome: whole, without its ends, with holes. One above the other |
| `atlas_pillar` | 32x84 | whole, cracked, carrying. Stands on the bottom edge |
| `atlas_socket` | 36x28 | 1, the lid a column comes out of |
| `atlas_heap_side`, `atlas_heap_low` | 52x232, 356x40 | the fallen parts of the dome, left side and bottom |
| `atlas_glass` | 32x36 | a pane falling, 3 turns, and broken |
| `atlas_boulder` | 36x36 | 8, a full turn |
| `far_city` | 300x170 | the hill behind, the city in front. For the drop to Atlantis and its depth card |
| `poseidon`, `poseidon_tall` | 152x150 | 0-3 walk, wind-up, thrust, hurl, beckon, arms up twice, straining, on his knees, sitting twice, pierced. Faces right, feet at (76, 140). Without the trident |
| `poseidon_trident` | 112x26 | 1, points right |
| `throne` | 120x104 | 1 |
| `shark` | 76x36 | 4, seen from above, nose to the right |
| `swordfish` | 52x18 | 2, faces right |
| `ending_tide` | 640x400 | 1, like `ending_deep` |

Tile rows: 0 floor (0-3 plain, 4-7 detailed and rare). 1 wall (0-3 top, 4-7 face). 2 floor decals on transparent.
A wall cell with floor directly south of it shows a face; any other wall cell shows a top.
For a pit corner, draw the top edge tile, then copy the outer 4 columns of the left or right edge tile over it.

Generate the art in this order: `make_actors.py`, `make_font.py`, `make_world.py`, `make_extra.py`, `make_sleeper.py`, `make_bosses.py`, `make_midnight.py`, `make_base.py`, `make_shipworm.py`, `make_atlantis.py`, `make_merman.py`, `make_kings.py`, `make_atlas.py`, `make_tide.py`.
`make_tide.py` puts its frames into the shared sheets at fixed places and leaves the others alone.
From `make_extra.py` on they add frames to sheets the others write, so keep them at the end and in this order.

Font: `assets/fonts/dw.fnt`, line height 10, printable ASCII. Use sizes 10, 20 and 30.

## Terrain, goals and the idol

`Terrain.plan()` picks each room's layout and features, `world.terrain` runs them. One file per feature in `scripts/terrain/`,
each extending `Feature`. Everything outside talks to `Terrain`, never to a feature.

```gdscript
world.terrain.push_at(pos, afloat := false) -> Vector2    # deck, currents. A planted anchor cancels it for the diver
world.terrain.anchor_hit(anchor, from, to) -> bool        # true when it changed the anchor's flight
world.terrain.slam_at(pos, radius)                        # slams, blasts, a landing Heave, the whale
world.terrain.crowded(pos) -> bool                        # don't spawn here
world.terrain.catches(enemy) -> bool                      # whether a pit takes this one; not flyers, bosses, weight >= 50
world.terrain.power() -> float                            # keeps traps up with tougher enemies
world.room.pit_at(pos); world.room.sees(a, b)             # sees() looks over pits, line_clear() doesn't
player.drift; player.shove                                # outside push; a planted anchor stops drift but not shove
world.charge(amount)                                      # fills the whale meter
```

`Cargo` is what the anchor can hook: `Mine`, `LooseKeg`, `Strongbox`. `Objective` is a room goal (`bells`, `salvage`, `crossing`);
it calls `world.finish_goal()` when met. After that only `idle()` runs, for what still moves. `Objective` also draws up which room of each depth has a goal and which has the idol.
A curse lasts two fights. It counts down one room at a time, and `shop.gd` adds one back at the rest stop.
`world.hex` (`scripts/hex.gd`) runs the two curses that strike by themselves; its header says where the others are looked up. Under `frenzy` World passes the
ordinary crew (the kinds in `Waves.COST`) a longer `dt`, and `Fx.hurry` shortens their floor warnings to match.

A feature tells the test bot what it needs to know through `targets()` (worth throwing at), `dangers()` (spots to keep 30 px away from) or, for anything
that isn't round, `peril(pos)`.

**Weight plates.** `WeightPlate` (`scripts/terrain/weight_plate.gd`) is a plate in the floor that sinks while the anchor rests on it. It is a feature of its own and
does nothing but report, so a boss or any other feature can put some down and decide what they work:

```gdscript
var plate := WeightPlate.put(world, at)    # its middle, in pixels; it covers 32x32. World.terrain must exist, so not before ready_up()
plate.pressed -> bool                      # the anchor lies on it. Also as signals: went_down, came_up
plate.tired = true                         # looks spent and lets throws fly over it, until set to false again
plate.rested = 0.4                         # 0..1, a ring that shows how far it has recovered while tired
plate.wanted = true                        # for the test bot: throw here, and leave the anchor lying
plate.take_out()                           # before the room ends
```

A throw that passes over a plate in the second half of its flight drops onto it, unless there is still somebody in front of it to hit.
`plates.gd` is the example: it gives each plate the lions nearest to it and runs them through ready, warming, breathing and spent.

New features and goals go into `Terrain.FEATURES` with marks in `layouts_extra.gd`. After changing a layout run
`godot --headless --path . -s tools/check_layouts.gd`; it finds floor nobody can reach, plates without a lion or without
room to throw at them, lions without a wall behind them, and spear floors with nowhere to step. A layout list needn't be named after its feature: `pools` holds the
chasm rooms of Atlantis (`Terrain._draw_plan`).

## Testing without playing

Arguments after `--` start test mode. It uses its own save file and starts from default progress.

```
godot --headless --fixed-fps 60 --path . -- --bot --runs=8 --skill=0.5 --seed=1
```

| Flag | Does |
|---|---|
| `--bot`, `--skill=0..1`, `--runs=N` | an automatic player; prints a line per room and a summary. Fails with `STUCK` if a room takes over 4 minutes, 8 for a boss |
| `--menus` | the bot leaves the charm cards to `--press` |
| `--depth=0..7`, `--room=0..7`, `--reward=`, `--charms=a,b`, `--anchor=`, `--pearls=`, `--hp=` | start right there |
| `--lobby`, `--lobby=book`, `--lobby=locker` | start in the lobby, with that page open. `--press` reaches everything there with `interact` |
| `--build=24` | that many random charms, about what a run has by the end |
| `--deeper` | the bot takes the hatch down after the Undertow |
| `--god`, `--seed=`, `--notutorial`, `--keep` | no damage, fixed randomness, skip tips, keep the test save's progress |
| `--shot=file.png --at=seconds` | screenshot, can be repeated. Needs a window; `--position -3000,-3000` before `--` hides it |
| `--press=1.5:attack,2:mouse/300/80,3:hold/move_left/0.5` | sends real input events |
| `--feature=deck,mine`, `--objective=bells`, `--layout=0`, `--curse=murk`, `--idol`, `--breach=1` | force what the room holds |
| `--spam` | the bot stands still and hammers both buttons; it should lose to every boss |
| `--spam=left`, `--beat=0.12` | the bot moves as usual but clicks attack every that many seconds, whatever happens |
| `--rooms=N`, `--nohints` | stop after that many rooms, skip the first-time tips |
| `--perf` | once a second: frame times, hitstops, shots and draw calls, with a summary at the end. Add `--disable-vsync` before `--` to see the headroom |
| `--stress=400` | keeps that many shots in the air |
| `--breaks` | with `--bot`: puts the dive aside twice in every room and once in every drop, reads it back and prints an `ERROR:` for anything that changed |
| `--quit=seconds` | stop |
