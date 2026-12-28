# How the code fits together

Godot 4.8, GDScript, typed where it helps. Nodes are built in code; the only scene is `scenes/main.tscn`.
Coordinates are pixels at 480x270. Tiles are 16 px.

```
Main (scripts/main.gd)            run flow: title -> rooms -> rewards -> death or victory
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
| Art | `tools/pix.py`, `tools/make_actors.py`, `make_world.py`, `make_extra.py`, `make_sleeper.py`, `make_font.py`; output in `assets/sprites`, `assets/fonts`, `assets/icon.*` |
| Sound | `tools/make_audio.py`, `assets/audio`, `scripts/sfx.gd` |
| Screens and HUD | `scripts/ui/` |
| Diver and anchor | `scripts/player.gd`, `scripts/anchor.gd`, `scripts/charms.gd` |
| Enemies and bosses | `scripts/enemies/` |
| Rooms, traps and goals | `scripts/layouts.gd`, `scripts/layouts_extra.gd`, `scripts/terrain/`, `scripts/objectives/`, checked by `tools/check_layouts.gd` |
| The Drop, the whale, room atmosphere | `scripts/drop.gd`, `scripts/breach.gd`, `scripts/ambience.gd`, shaders in `scripts/fx/` |
| Run state, saving, prices of permanent upgrades | `scripts/game.gd` |

## Input actions

`move_left/right/up/down`, `aim_left/right/up/down` (right stick), `attack` (left mouse, RT, J),
`dodge` (right mouse, Space, LT, K), `special` (Q, middle mouse, LB), `interact` (E, A button), `pause` (Esc, Start).
Menus use the built-in `ui_*` actions and the mouse.

## Physics

Layer 1 is walls. Only walls and solid props are physics bodies. Player and enemies are `CharacterBody2D`
with mask 1. All damage is plain distance checks against `radius`; fast things sweep a segment.

## One step of the game

`World._physics_process` steps everything by calling `tick(dt)` in a fixed order: diver, anchor, rising enemies,
enemies, bullets, props, pickups, bombs, doors, shop, effects, waves, camera. Hitstop skips the step, slow motion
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
- `Run.kind()` says whether a room is a fight, a rest or a boss. Depth 3 (`Game.CITY`) has two rooms: 0 is the rest, 1 the Sleeper.
- `Run.won_at` is the time the Undertow fell. From then on the run counts as won, whatever happens below. `Game.bank()` saves the win and the
  brass so far; it and `end_run()` can be called any number of times without counting anything twice.
- `Hit.pierce` ignores `blocks()` but not wards. Star Iron sets it.

## UI API

```gdscript
class_name UI extends CanvasLayer
signal start_run
signal to_title
signal abandon_run
var device: StringName                          # &"mouse", &"keys" or &"pad", whatever was touched last
func show_title() -> void
func show_hud(on: bool) -> void                 # the HUD polls Game.run, including breach, curse and objective
func bind(world: World) -> void                 # for the anchor and Heave indicator
func pick_charm(options: Array[StringName], luck := 0.0) -> StringName   # coroutine, offers rerolls, pauses the tree
func offer_idol(charm: StringName, curse: StringName) -> bool            # coroutine, pauses. Applies nothing itself
func boss_card(index: int, name: String, line: String) -> void           # coroutine, 1.8 s, pauses. Call after wipe_in.
                                                # Index 3, the Sleeper, has its own: 3.7 s
func depth_card(depth: int) -> void             # coroutine, 2.7 s, pauses. Call between wipe_out and wipe_in.
                                                # Depth 3, the Drowned City, has its own: 4.9 s
func boss_bar(boss: Enemy) -> void              # null hides it
func objective(text: String, progress := -1.0) -> void    # under the depth name. 0..1 draws a time bar, "" hides it
func banner(title: String, subtitle := "") -> void
func toast(text: String) -> void
func tip(text: String) -> void                  # empty string hides it
func show_end(won: bool, new_best: bool, deep := &"") -> void            # deep: &"lost" or &"won" against the Sleeper
func wipe_out() -> void                         # coroutine
func wipe_in() -> void                          # coroutine
```

UI runs with `PROCESS_MODE_ALWAYS` and owns pausing. Attack, accept or pause skips the boss and depth cards.

- Tips can name buttons: `{move}`, `{aim}`, `{attack}`, `{dodge}`, `{special}`, `{interact}`, `{pause}`. They become key caps
  for the current device. Tips and toasts move to whichever side of the screen the player isn't on.
- The objective's icon comes from `Game.run.objective`. The text and bar are only what `objective()` was last given.
- `show_end` has four endings. `(false, best)`: died. `(true, best)`: surfaced. `(true, best, &"lost")`: the Sleeper kept you,
  still a win. `(true, best, &"won")`: beat the Sleeper, shown over `ending_deep.png`.
- Depth 3 has two rooms. They may be numbered 0 and 1, or 4 and 5; `UiKit.room_in` handles both.
- The boss bar sits at the bottom centre. Kinds listed in `UiHud.PHASES` get notches and one seal per phase (`sleeper`: 65% and 30%).
- `Game.meta.sleeper_wins` above 0 puts the eye (`title_eye.png`) on the title screen.
- In the Locker, an anchor with a negative `cost` (or the id `star`) shows as locked until it is in `Game.meta.anchors`.
- Curse names and texts are in `UiKit.CURSES`, in the frame order of `curses.png`.
- The end screen matches `Game.run.killer` against the boss names to show a portrait.
- Every full-screen page extends `UiScreen`; short self-playing ones extend `UiShow`.
- The game pauses when the window loses focus, except in runs started with arguments after `--`.

## Audio API

```gdscript
Sfx.play(name: StringName, pitch_var := 0.06, volume_db := 0.0, pitch := 1.0)
Sfx.music(name: StringName, fade := 0.8)        # loops; same name again does nothing. Stings play once
Sfx.stop_music(fade := 0.8)
Sfx.intensity(high: bool)                       # wreck, reef, trench, sleeper: fight mix (0.5 s) or calm mix (2 s), in step
Sfx.ambience(name: StringName, fade := 2.0)     # wreck, reef, trench, city; empty name stops it. On the SFX bus
Sfx.muffle(on: bool)                            # low-pass on the music while paused or at 1 air
```

A missing file prints one warning and never crashes. `intensity` starts high and is kept when the track changes,
so call `intensity(true)` when a fight starts and `intensity(false)` when the room is cleared.

Effects: throw, heave, thunk, land, haul, catch, catch_heave, zip, slam, roll, hit, hit_heavy, block, kill, smack,
inflate, burst, shoot, spine, zap, dive, bite, sing, ward_pop, spawn, pearl, brass, air, chest, charm, door, hurt, die,
crate, keg, freeze, ui_move, ui_ok, ui_back, buy, deny, roar, boss_slam, boss_die, tentacle, clam_open, clam_shut, low_air,
creak, deck_roll, cannon, cannon_ready, plank_break, overboard, boing, geyser, crystal, mine_beep, hook, fling, trip,
bell, box_drag, box_done, whale_ready, whale_call, breach, idol, curse, curse_end, fish,
sleeper_breath, sleeper_wake, sleeper_roar, hand_slam, hand_rake, gaze, gate, whisper, seal_hit, seal_crack, dream_throw, sleeper_die.

Lengths that matter for timing: `creak` 1.15 s, fits the deck warning. `deck_roll` 2.4 s, fits the lean. `breach` surges for 0.3 s,
then the whale is out, and it falls back at 1.05 s, so start it 0.3 s before the damage. `whale_call` 3.6 s. `overboard` splashes at 0.31 s.
For `bell`, `boing` and `mine_beep` pass `pitch_var` 0 and set `pitch`; the bells suit 1.0, 1.125 and 1.335.

The Sleeper: `gaze` climbs for 0.6 s, then the beam sounds for 2 s, so the beam should do harm from 0.6 to 2.6 s. Play it with `pitch_var` 0,
because players dodge by it. `sleeper_breath` 2.1 s, one breath in. `sleeper_wake` 3.0 s, the eyes open at 1.5 s. `sleeper_roar` 2.9 s.
`sleeper_die` 6.1 s, the final blow at 3.1 s and a clean chord after it. `dream_throw` 0.5 s, the copy lets go at 0.22 s.

Music: title, wreck, reef, trench, boss, shop, drop (26.7 s). `wreck_calm`, `reef_calm` and `trench_calm` are used by `intensity`.
`sleeper` (97.3 s) and `sleeper_calm` play their slow opening once, then loop from 47.12 s, inside the frantic part. Start the fight with
`intensity(false)` and call `intensity(true)` when the eyes open. Stings: victory, defeat. Ambience: wreck, reef, trench, city.

## Sprite sheets

Actors are listed in `tools/make_actors.py`. World sheets, in `assets/sprites`:

| File | Frame | Frames |
|---|---|---|
| `anchor` | 24x24 | anchor, grapnel, stone, star. Heavy end points right, chain ring at the left edge |
| `anchor_rot` | 24x24 | 16 angles across, 22.5 degrees apart, clockwise from right. 4 rows: anchor, grapnel, stone, star |
| `chain` | 6x6 | flat link, side link |
| `pearl` / `brass` / `air` | 10x10 / 10x10 / 14x14 | 4 each, spinning or wobbling |
| `crate` / `keg` | 18x22 / 16x22 | whole / plain, lit |
| `chest` | 28x24 | closed, open |
| `hatch` | 32x32 | closed, half, open. Sits in the north wall |
| `rewards` | 16x16 | charm, air, pearls, elite, shop, boss, bells, salvage, crossing, surface, deeper |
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
| `tiles_wreck`, `tiles_reef`, `tiles_trench`, `tiles_city` | 16x16 | 8 columns x 3 rows, below |
| `logo` | about 300x96 | 1 |
| `title_bg` | 640x400 | 1, important things inside the middle 480x270 |
| `panel`, `panel_hot`, `button`, `button_hot` | 24x24 | nine-patch, 8 px margins |
| `whale` | 160x96 | shadow, nose out, breaching, full arc, falling, splash. Faces right, see-through edges |
| `whale_icon` | 20x14 | empty, full |
| `cannon` | 24x20 | ready, firing, cooling. Faces right |
| `cannonball` | 10x10 | 1 |
| `pit_wreck`, `pit_reef`, `pit_trench`, `pit_city` | 16x16 | middle, top edge, left edge, right edge, both sides, weak floor (still solid) |
| `bounce_coral` | 20x20 | rest, squashed, stretched |
| `geyser` | 24x40 | 0-1 calm, 2-3 bubbling, 4-5 blowing. The vent is centred at y 34 |
| `current` | 16x16 | 4, flowing right, tiles in both directions |
| `crystal` | 18x26 | dim, lit |
| `mine` | 22x22 | calm, warning, hooked |
| `bell` | 26x28 | rest, swung left, swung right |
| `strongbox` | 26x22 | chained, open |
| `target_hatch` | 32x32 | floor hatch, lit |
| `idol` | 24x30 | whole, spent |
| `curses` | 12x12 | murk, crew, thin |
| `plants_wreck`, `plants_reef`, `plants_trench`, `plants_city` | 16x24 | 4 kinds, rooted at the bottom edge |
| `fish` | 10x8 | 3 kinds with 2 swim frames each, facing right |
| `foreground_wreck`, `foreground_reef`, `foreground_trench`, `foreground_city` | 96x96 | grows up from the bottom, hangs from the top, reaches in from the left |
| `cracks` | 40x28 | 3 |
| `portraits` | 112x96 | Bosun, Mother-of-Pearl, the Undertow, the Sleeper. Opaque, with their own background |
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

Tile rows: 0 floor (0-3 plain, 4-7 detailed and rare). 1 wall (0-3 top, 4-7 face). 2 floor decals on transparent.
A wall cell with floor directly south of it shows a face; any other wall cell shows a top.
For a pit corner, draw the top edge tile, then copy the outer 4 columns of the left or right edge tile over it.

Generate the art in this order: `make_actors.py`, `make_font.py`, `make_world.py`, `make_extra.py`, `make_sleeper.py`.
`make_sleeper.py` adds frames to sheets the others write, so it always runs last.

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
it calls `world.finish_goal()` when met. `Objective` also draws up which room of each depth has a goal and which has the idol.
A curse lasts two fights. It counts down one room at a time, and `shop.gd` adds one back at the rest stop.

New features and goals go into `Terrain.FEATURES` with marks in `layouts_extra.gd`. After changing a layout run
`godot --headless --path . -s tools/check_layouts.gd`; it finds floor nobody can reach.

## Testing without playing

Arguments after `--` start test mode. It uses its own save file and starts from default progress.

```
godot --headless --fixed-fps 60 --path . -- --bot --runs=8 --skill=0.5 --seed=1
```

| Flag | Does |
|---|---|
| `--bot`, `--skill=0..1`, `--runs=N` | an automatic player; prints a line per room and a summary. Fails with `STUCK` if a room takes over 4 minutes, 8 for the Sleeper |
| `--menus` | the bot leaves the charm cards to `--press` |
| `--depth=0..3`, `--room=0..5`, `--reward=`, `--charms=a,b`, `--anchor=`, `--pearls=`, `--hp=` | start right there |
| `--build=24` | that many random charms, about what a run has by the end |
| `--deeper` | the bot takes the hatch down after the Undertow |
| `--god`, `--seed=`, `--notutorial`, `--keep` | no damage, fixed randomness, skip tips, keep the test save's progress |
| `--shot=file.png --at=seconds` | screenshot, can be repeated. Needs a window; `--position -3000,-3000` before `--` hides it |
| `--press=1.5:attack,2:mouse/300/80,3:hold/move_left/0.5` | sends real input events |
| `--feature=deck,mine`, `--objective=bells`, `--layout=0`, `--curse=murk`, `--idol`, `--breach=1` | force what the room holds |
| `--rooms=N`, `--nohints` | stop after that many rooms, skip the first-time tips |
| `--quit=seconds` | stop |
