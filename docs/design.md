# Design

The ideas and rules behind Dead Weight. How to play is in the [player's guide](guide.md), how it's built in [architecture](architecture.md).

## The idea

One anchor, two buttons.

| | Attack | Move |
|---|---|---|
| Anchor in hand | **Throw** it. It ploughs through enemies and sticks where it lands | **Roll** |
| Anchor out | **Haul** it back. It hits everything on the way home | **Zip** along the chain to it and slam |

Every throw asks the same question: bring the anchor to me, or bring me to the anchor?

**Heave.** Press attack just as the anchor reaches your hand and the next throw is harder, faster and goes further. A streak of Heaves adds
damage. Mashing during the return spoils it.

**Weight.** Hits knock enemies back. Being thrown into a wall or a powder keg hurts.

### What else it does

| Mechanic | How it plays |
|---|---|
| **Hold fast** | While the anchor is stuck, nothing can push you: not the rolling deck, not a current, not a boss's inhale |
| **Hook** | The anchor latches onto mines, kegs and strongboxes. Haul to fling them past you. A flung mine or keg blows up on the first enemy it meets |
| **Trip line** | Run with the chain pulled tight and enemies crossing it fall over, 0.6 s, once every 3 s each |
| **Overboard** | Knock an enemy into a pit and it is gone. Bonus pearls. Zip and roll cross pits. Walk in yourself and you lose 1 air and climb back out |
| **Breach** | Hits, kills and above all Heaves fill the whale meter. When full, press special: a ghost whale breaches where you aim, 60 damage in 70 px, stuns the room for 1.2 s, wipes bullets |

`special` is Q, middle mouse, or LB.

## Rules

- Every enemy attack is telegraphed, and one hit costs one air.
- Actions respond on the frame you press. Nothing takes control away for more than 0.2 s.
- Every new mechanic gives the anchor another job, and every enemy tests it differently.
- 480x270 base, whole-number scaling, one shared palette.
- All art, sound, music and lettering is made by the scripts in `tools/`.

## A run

Three depths of six rooms: four fights, a rest stop with a shop, then a boss. After a fight you pick the next door by the reward above it.

| Depth | Enemies that start here | Boss |
|---|---|---|
| The Wreck | deckhand, puffer, crab, gunner | The Bosun |
| The Reef | jellyfish, eel, urchin | Mother-of-Pearl |
| The Trench | lurker, siren | The Undertow |

**Charms** and **pearls** last for the run. **Brass** is kept after death and buys small permanent upgrades and other anchors.

## Depth features

Each fight room has one feature from its depth, and two from room 3 on. Each feature has at least three layouts made for it.

| Depth | Feature | What it does |
|---|---|---|
| Wreck | **Rolling deck** | Every 9 s the ship creaks (1.2 s warning, lamps swing), then leans for 2.5 s. Everything loose slides to that side, crates and kegs too |
| Wreck | **Cannons** | Set in the side walls. Hit one with the anchor and it fires across the room, 40 damage through the whole line. Reloads in 6 s |
| Wreck | **Rotten planks** | Cracked floor. A slam, a blast or a Heave landing breaks it into a pit |
| Reef | **Currents** | Bands of moving water that carry you, enemies, pickups and bullets |
| Reef | **Bounce coral** | The anchor springs off it faster and harder, +25% damage per bounce, up to 4 |
| Reef | **Geysers** | Bubble for 1.25 s, then blow: throws anything on top, hurts you and them |
| Trench | **Dark and crystals** | Small light around you. Hit a crystal and it lights a wide circle for 8 s, and lurkers inside are stunned and shown |
| Trench | **Sea mines** | Tethered, beep when anything is close, blow after 0.8 s. Hook one to throw it |
| Trench | **Chasms** | Real pits, wide enough that you need the zip |

## Room objectives

One of the four fights in each depth is an objective room, a different one each time.

- **Bells.** Three ship's bells. Ring all three with the anchor within 12 s of the first. The dead keep coming until you do.
- **Salvage.** A strongbox at the far end. Hook it and haul it, about 40 px a time, onto the lit hatch. Pays pearls on top of the room's reward.
- **Crossing.** Platforms over a drop, with things shooting at you. Nothing has to die. Get to the far hatch.

## Between depths: the Drop

About 25 seconds of sinking down a shaft with the anchor below you. Steer left and right, hold attack to sink faster
for a better pearl multiplier, dodge broken timbers, mines and fish. Being hit costs pearls, never air.

## The idol

Once per depth, a fight room also holds a sunken idol. Touch it for a free rare or epic charm, and carry a curse for the next two fights:
**Murk** (small light), **Full Crew** (half again as many enemies), **Thin Air** (no healing).

## Look and feel

- **Water light.** Rippling caustics on the reef floor, slanted porthole beams in the wreck, drifting snow and glowing plankton in the trench.
- **Living rooms.** Seaweed, kelp and anemones sway and bend when something passes. Small fish scatter when you come near or slam.
- **Depth.** Blurred-dark foreground shapes slide past at the screen edges, a soft vignette, bubbles from the diver's helmet.
- **Impact.** Cracks in the floor after slams, spray when something hits a wall, a ripple through the picture on big hits.
- **Bosses** enter with a portrait card and their name.
- **Elites** glow and carry a small crown of barnacles.

## The Sleeper

The fourth and hardest boss, drawn with Cthulhu in mind: a mountain of a head with a beard of tendrils, clawed hands that grip the edge of
the world, ragged wings, and a drowned city built at wrong angles.

### How you reach it

Beat the Undertow and the run is won and saved. Then two hatches open: **surface**, which ends the run with the normal victory, or
**deeper**: a last Drop into **The Drowned City** (depth 3, theme `city`). It refills all air, lifts any curse and leads to one rest room
with the shop, then the Sleeper. Losing there, abandoning or closing the game still counts as a win over the Undertow, and the record
time is the moment the Undertow fell.

### The fight

About 2.5 to 4 minutes, 7000 health, because a run gets here with around 22 charms. Harder than everything before it, never unfair: every
attack has a tell, a safe spot and an answer that uses the anchor. With builds from real winning runs the bot at skill 0.8 wins about
three times in ten, at 0.5 almost never.

The arena is one screen: a chasm along the top, four pillars, 28 tiles wide. Each new idea is shown once alone before it is combined.
Every phase change leaves one air behind.

- **Phase 1, Dreaming (100 to 65%).** Its eyes are shut. Two hands grip the edge of the chasm. They slam, pound three times, rake across the whole
  room, or clap together. After a blow a hand is stuck for a moment, and then it takes 1.4 times the damage. Haul the anchor through a stuck
  hand twice and it slips: the head comes down for 3.6 s and takes 1.9 times the damage.
- **Phase 2, Waking (65 to 30%).** The lights go out and the eyes open. The star seal is on its head, and thrown at directly it is out of reach.
  A green **wrong door** opens on the floor with its other side beside the head: throw through it to hit the seal for 1.6 times the damage,
  or walk, roll or zip in to land on its neck and hop down in front. Pulling a hand loose tears another door open.
  The **gaze** sweeps the room as a wide beam; only pillars block it, and the sheltered ground is marked first. Later it sweeps
  back again, and a violet pair of doors links the two sides of the room. Its hands break the pillars one by one, but one always rises again before a gaze.
- **Phase 3, Risen (30 to 0%).** Two more rows of floor fall away and it stands up, wings filling the top of the screen. The room folds: walk
  or throw off one side and you come back on the other. A dream copy stays where you threw from and throws at you two seconds
  later; the anchor bursts it. Stars fall in turning patterns, spawnlings climb out of the floor, and hands barely stay stuck. The seal
  in its chest is open to any throw, but it shuts its eye while stars are falling and takes only 0.4 times the damage.
- **Breathing.** Between sets it breathes in for two seconds and draws you toward the edge, though never over it. That is the breather, and the
  best time for the whale.
- **Death.** 5.4 s: the seal cracks, it loses one hand, then the other, and sinks back looking at you.

The usual rules hold: one hit costs 1 air, no attack is off screen without a warning, control is never taken away.

### What beating it gives

100 brass, its own ending, a title screen where a huge eye opens in the dark water, and a fourth anchor in the Locker:
`star`, **Star Iron**, "It was never iron. Shields don't stop it." damage 1.1, speed 1.05, range 1.15, radius 1.05. Its throws and hauls ignore
shields, though not a siren's ward, and do 0.35 times the damage to a boss that is shut. It can't be bought, only earned.

## Balance targets

Measured with the test bot, starting from default progress and without god mode. It sees every telegraph but plays without cunning.

| Bot skill | Wins against the Undertow | Last measured, 24 runs each |
|---|---|---|
| 0.8 | 60 to 75% | 67% |
| 0.5 | 25 to 35% | 29% |
| 0.2 | almost never, but usually sees the Reef | 4%, 58% reached it |

- The Sleeper should fall to the 0.8 bot in about a quarter of its tries. Last measured: 10 of 44.
- A winning run should end with under about 100 pearls left. Last measured: 69 on average.
