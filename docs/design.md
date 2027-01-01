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
damage. It takes a haul from where the anchor landed, with at least 56 px of chain out, and mashing during the return spoils it. The streak only
grows when a Heave hits somebody, and one that hits nobody ends it.

**Weight.** Hits knock enemies back. Being thrown into a wall or a powder keg hurts.

### What else it does

| Mechanic | How it plays |
|---|---|
| **Hold fast** | While the anchor is stuck, nothing can push you: not the rolling deck, not a current, not a boss's inhale |
| **Hook** | The anchor latches onto mines, kegs and strongboxes. Haul to fling them past you. A flung mine or keg blows up on the first enemy it meets |
| **Trip line** | Run with the chain pulled tight and enemies crossing it fall over, 0.6 s, once every 3 s each |
| **Overboard** | Knock an enemy into a pit and it is gone. Bonus pearls. Zip and roll cross pits. Walk in yourself and you lose 1 air and climb back out |
| **Breach** | Hits, kills and above all Heaves fill the whale meter. When full, press special: a ghost whale breaches where you aim, 60 damage in 70 px, stuns the room for 1.2 s, wipes bullets |

`special` is E, middle mouse, or LB. In the base and the shop E uses things instead, and the whale stays put.

## Rules

- Every enemy attack is telegraphed, and one hit costs one air.
- Iron doesn't break shots, not even a cannonball. The whale and charms like Remora, Boiling Wake, Spiked Suit and Polished Iron do.
- Actions respond on the frame you press. Nothing takes control away for more than 0.2 s.
- Every new mechanic gives the anchor another job, and every enemy tests it differently.
- 480x270 base, scaled to fill the window, one shared palette.
- All art, sound, music and lettering is made by the scripts in `tools/`.

## The base

Every run starts in the base and leads back to it, however it ended. It is one small lit room with no danger and no numbers but the brass, so the
way into the next run is a walk of a second or two, not a menu. The hatch is in plain sight of where you arrive.

The locker and the **book** stand on either side of it. The book holds every charm, idol curse and boss weakness, blacked out until the diver has had it
once, with a count per chapter. A find is saved the moment it is made, so a lost run still leaves something behind.

A dive can be put aside from the pause menu and picked up again at the hatch. A won room comes back as it was left. A fight starts over with
the same room and crew and what the diver had at its door, less the air, shield and whale used up since, so stopping never heals, pays or
changes what lies ahead. There is one such dive at a time, and it is gone once the run ends.

## A run

Three depths of eight rooms: six fights, a rest stop with a shop, then a boss. Enemies toughen by the same amount per depth as when there were six (`Run.strength`), and the ordinary crew has 10% more health on top in the Reef and 20% from the Trench on (`Enemy.TOUGHER`). After a fight you pick the next door by the reward above it. The third and fifth rooms pay only pearls or air, and leave 2 air on top (`World.PLAIN`, `BREATHER`), so eight rooms hand out about as many charms as six did.

| Depth | Enemies that start here | Boss |
|---|---|---|
| The Wreck | deckhand, puffer, crab, gunner | The Shipworm, the Bosun |
| The Reef | jellyfish, eel, urchin | Mother-of-Pearl |
| The Trench | lurker, siren | The Undertow |

Below the Undertow, for those who go on, lie **The Midnight**, eight rooms with three bosses in them, and **The Sunless Throne** (a rest and the Sleeper). A third hatch leads to **Atlantis** instead, eight rooms as well, and below it lies **The Throne of Tides** (a rest and Poseidon).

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
| Midnight | **Snares** | Buried mouths under a small light. They shut 0.55 s after anything steps close, sooner when the anchor touches them, and don't care whom they bite. Every room there has them |
| Atlantis | **Weight plates** | A stone plate sinks while the anchor rests on it, and the bronze lions it feeds breathe sunlight down their lanes: 0.7 s of warning, then 3.2 s that burn whoever stands there, the diver too. Then the lions are spent, and they need 6.5 s with the plate up. A throw that ends near a plate drops onto it |
| Atlantis | **Spear floors** | Holes in the floor. A band two tiles wide lights up for 0.9 s, the spears come out, and the next band follows, across the room in one direction. Three bands of four stay down, so there is always one to step to. They only wound in the first 0.12 s, and hit the crew as hard as the diver |
| Atlantis | **Pools** | Chasms, in rooms of their own: long pools, baths, a moat, two crooked ones. No spears there: the walks between the pools are too narrow for both |

### Atlantis

The third way on from the Undertow, eight rooms as hard as the Midnight and its opposite: a city that still stands, in white and pale blue stone, gold and bronze,
with the sun falling through a dome. The floor is kept even and in the middle of the scale, so ink outlines, red warnings, white pearls and pale shots all
show on it. The far sides of the scale are left to the walls (marble faces, dark blue roofs) and the water.

- **What the plates ask.** To work the machine the diver has to give up the anchor. So the lions make up for it: three seconds of light kill most of what stays in
  a lane. They do nothing for whoever leaves the anchor lying, because they only recover with the plate up.
- **What the spears ask.** To stand still for a moment and let the others walk into it. Nobody in the crew looks where they step.
- **The hoplite.** 40 health, weight 2. His shield stops throws, chains and lightning from the front, and he comes on behind it. He turns slowly (1.7 rad/s) and not at all for 1.1 s after a
  thrust, so throw past him and haul. Slams, zips, blasts and the lions get round the shield. Two to a wave.
- **The ray.** 26 health. Circles over floor, walls and water, lines up for 0.72 s, then glides 210 px along a marked line and leaves sparks that last 1.2 s. A blow while it
  lines up takes the charge out of it. Two to a wave.
- The two of them make up most of every wave; gunners, jellyfish, sirens and eels fill in.

## Room objectives

Two of the six fights in each depth are objective rooms, one early and one late, never the same kind.

- **Bells.** Three ship's bells. They stay dumb while anyone is up. Clear a wave, then ring all three with the anchor within 12 s of the first. Three rounds:
  the waves are 1.5, 2.4 and 3.4 times an ordinary one, the time 12, 10 and 8.5 s. Too slow, and half the wave comes back first.
- **Salvage.** A strongbox at the far end. Hook it and haul it, about 40 px a time, onto the lit hatch. Pays pearls on top of the room's reward.
  The crew keeps coming: each wave is 40% of the first bigger and tougher, and carries 100, 60, 30, then 0% of its pearls.
- **Crossing.** Platforms over a drop, with things shooting at you. Nothing has to die. Get to the far hatch.

## Between depths: the Drop

About 25 seconds of sinking down a shaft with the anchor below you. Steer left and right, hold attack to sink faster
for a better pearl multiplier, dodge broken timbers, mines and fish. A hit costs 1 air and 5 pearls, under the same rules as in a room:
a ward takes it, Second Wind saves you once, and the last air ends the run.

## The idol

Once per depth, a fight room also holds a sunken idol. Touch it for a free rare or epic charm, and carry a curse for the next two fights:
**Murk** (small light), **Full Crew** (half again as many enemies), **Thin Air** (no healing), **Frenzy** (the crew and all shots 20% faster, bosses keep
their own time), **Restless Dead** (the dead leave a circle that bursts after 0.9 s), **The Eye** (a circle under the diver every 7 s, 11 in a boss room, 0.95 s of warning),
**Tithe** (a hit also costs 5 pearls), **Famine** (kills drop no pearls), **Becalmed** (no whale, and her meter stands still).

An idol never offers the same curse twice in a row. Where the next two fights are both bosses it leaves out Full Crew and Restless Dead, which would do next to
nothing there. The two that strike by themselves can always be walked out of: the Eye waits while something else is about to land near the diver, the circles are
smaller where there are pits and stay away when there is nowhere to step to, the drowned leave no circle, and nothing lands once the room is won.

## Charms

New charms should change how you play, not just add numbers. No bonus other than damage goes past 70% with every copy stacked, and none raises the
income of pearls or brass. A few in every tier have to keep the diver alive (air, a shield, stopping shots, stuns), or a bigger pool makes runs harder.

What a charm puts into the room by itself (splinters, spines, remoras, wakes, tentacles, lightning, shots sent back) grows with the diver's damage, but
causes no hitstop, feeds neither the whale nor the Heave streak, doesn't use up Cheap Shot, and sets off no other charm.

## Look and feel

- **Water light.** Rippling caustics on the reef floor, slanted porthole beams in the wreck, drifting snow and glowing plankton in the trench, sunlight and gold dust in Atlantis.
- **Living rooms.** Seaweed, kelp and anemones sway and bend when something passes. Small fish scatter when you come near or slam.
- **Depth.** Blurred-dark foreground shapes slide past at the screen edges, a soft vignette, bubbles from the diver's helmet.
- **Impact.** Cracks in the floor after slams, spray when something hits a wall, a ripple through the picture on big hits.
- **Bosses** enter with a portrait card and their name.
- **Elites** glow and carry a small crown of barnacles.

## Cooldowns

The roll, the zip and the whale make the diver untouchable or clear a room, so none of them can be repeated freely.

| Move | Back after | Notes |
|---|---|---|
| Roll | 1.0 s | 20% sooner per Cork Boots |
| Zip | 2.0 s from landing | 12% sooner per Cork Boots. Throwing and hauling have no wait |
| Whale | 25 s, and a full meter | The meter keeps filling meanwhile |

**Weight behind it.** The anchor needs a run-up. On less than 56 px of chain its weight goes down to 40% (`swing`, which decides
what it can move or crack) and its damage much faster, to 10% (`bite`): 16% at 15 px, 36% at 30. A tap doesn't count toward Storm Glass either. A haul that starts before the anchor
has landed has 20% of its force and calls off any ghost anchors. Staying at the end of the chain and letting it land beats hammering at arm's length.

**Slow at first.** The Bower Anchor flies at 360 px/s and comes home at up to 510. Speed is something a run earns: each Whale Grease adds 20% to
both, and the Grapnel starts 35% faster.

A zip only sets up a Heave when it covers some distance and attack isn't mashed on the way. Test with `--spam`, a bot that hammers both
buttons: it should lose to every boss. `--spam=left` moves well and clicks attack on a fixed beat: it should not build a streak or win runs. Whoever hugs a boss is thrown off, after a warning.

## Bosses

Every boss has a **twist**, a mechanic of its own that the anchor answers, and lays one **weakness** on the diver for as long as the fight lasts.
The weakness is named on the boss card and shown on the HUD, and it always points at the way to win.

| Boss | Where | Twist | Weakness |
|---|---|---|---|
| **The Shipworm** | Wreck, room 6 | **The cork.** It lives under the planks and leaves a hole wherever it bursts up. While its head is out, a full haul through it pulls the whole worm onto the deck | **Frayed.** Throws reach 20% less |
| **The Bosun** | Wreck, room 8 | **Broadside.** He whistles and the hull guns run out along one wall. Lanes light up, then all of them fire except one or two. Trip a gun with the anchor first and it fires at him instead | **Leaden.** You walk 15% slower |
| **The Morning Star** (new, starfish) | Reef, room 6 | **Lasers.** Every arm has an eye at its tip, and the eyes fire beams. A thin line shows each one first. An anchor resting in the floor throws a beam back into her middle eye | **Dazzled.** Rolls take 60% longer to come back |
| **Mother-of-Pearl** | Reef, room 8 | **The great pearl.** She spits out a pearl the size of the diver that rolls and bounces around the room, chasing nobody and flattening everybody. Hit it to turn it, with some weight behind the blow. Knocked into her, it cracks the shell and jams her | **Brittle.** The Heave window is 35% shorter |
| **The Countess** (new, vampire squid) | Trench, room 6 | **The Cloak.** She turns inside out: her webbed arms close over her in a cage of spines. Anything thrown at it is spat back, and touching it hurts. Haul through her from behind, where the cloak is open | **Bleeding.** Every hit she lands also heals her, and air can't be picked up until she's gone |
| **The Undertow** | Trench, room 8 | **Whirlpools.** It opens up to three on the floor that drag everything in. Plant the anchor in one to cork it; the water bursts back up at the eye | **Waterlogged.** The zip takes 60% longer to come back |
| **The Stargazer** (new, barreleye fish) | The Midnight, room 3 | **Its eyes.** They sit inside a glass dome and turn. Looking up, it calls down light but can't see you, and the dome is thin. Looking ahead, whoever it catches is marked | **Watched.** Shots bend toward you |
| **The Lantern** (new, anglerfish) | The Midnight, room 6 | **The lure.** It hunts in the dark and only its light shows. Some lights are false. Hit the true lure and it goes out: the fish is blind, thrashes, and lies open. Hit a false one and it bites from there | **Drawn.** You drift toward any lit lure unless the anchor holds you |
| **The Undertaker** (new, giant isopod) | The Midnight, room 8 | **Armour.** His plates stop nearly everything. He curls up and rolls, bouncing off the walls, and nothing hurts him then, not even the whale. Leave the anchor in the floor and the chain tight across his path, and he goes over on his back | **Rusted.** The anchor comes home 30% slower |
| **???** (new, a merman) | Atlantis, room 3 | **His breath.** The round man in the T-shirt turns into a golden giant, and every attack of the giant costs him breath. When it runs out he pops back into his old shape and gasps. Dodging well is what brings that on, not hitting him | **???.** With every phase he lays another of the weaknesses on the diver, one of the seven that need nothing from the boss they come from. The HUD shows which |
| **The Twin Kings** (new, two mermen) | Atlantis, room 6 | **The chain.** Two fighters with one health bar. Run the tight chain round both and they are bound back to back: one blow hits both, and both lose poise | **Divided.** Charms with more than one copy count one less |
| **Atlas** (new, the first king) | Atlantis, room 8 | **The load.** He holds up the dome. Three weight plates raise three columns under it, and the anchor has to lie on each. With all three standing at once he lets go and his head comes down on the floor | **Burdened.** The anchor flies 25% slower |
| **Poseidon** | The Throne of Tides | **The trident.** He turns most blows aside while he holds it. Once he has thrown it, hook it and win the tug of war | **Outranked.** The whale is his until a full meter calls her back |
| **The Sleeper** | The Sunless Throne | **Nightmares.** Once in every phase it dreams of a boss you've beaten this run, and that boss's ghost makes one attack | **Dread.** The whale meter fills half as fast |

The Shipworm, the Morning Star and the Countess take the place of the sixth fight in the first three depths, so a run stays 24 rooms long. They, the Stargazer, the Lantern, the man in Atlantis and the Twin Kings pay an epic or rare charm and two breaths
of air, and a rest stop comes right after them. Every other boss leaves one breath behind.

### The Shipworm

A giant shipworm: pale, ringed and soft, with two grinding shell plates for a head. Real ones eat sunken wood, and here the deck is its food. The first boss of a
run, so it teaches hauling. Phases at 64% and 32%.

- **Gnawing.** Dust and cracks follow it under the planks, a circle marks where it bursts up 0.8 to 0.95 s later. It leaves a hole of two tiles by two, sends a loose ring of splinters
  out as it does, then spits fans of them, looks round, or comes up two or three times in a row.
- **The cork.** A haul with its full weight behind it, through the head, pulls it out. From phase 2 it takes two. It lies on the deck for about 1.7 s and takes 2.3 times
  the damage.
- **Both ends**, from phase 2: the head spits from far off while the tail sweeps a marked arc nearby. One blow to the tail and the head comes up next to the diver.
- **The bite**, from phase 2: an anchor left in the floor shakes after 1.1 s, and after 2 s the worm comes up under it, holds the chain for 0.6 s and then pulls. A
  haul corks it on the spot, a roll slips free. It never drags anyone into a hole.
- **The masts**, last phase: it chews through one of the two masts, which falls across the room 2.3 s later along a marked lane. It comes up where the diver stands,
  so they can lead it under: pinned, and a big blow.
- **Holes.** Six at most, about a twentieth of the floor, always with sound planks all round, never by the doors. They are boarded over when a phase breaks and when it dies.

### The Bosun, Mother-of-Pearl and the Undertow

- **Powder run** (Bosun, from phase 2). He lobs lit powder kegs. Each hisses for 2.6 s inside its marked blast. Hook one and haul, and it flies past you into him.
- **The noose** (Mother-of-Pearl, phase 1). A ring of pearls on a thread closes round the diver. The anchor cuts it; the loose end whips back and winds her, and for
  0.7 s she can't keep shut. A roll slips through but wins nothing.
- **Thunderclap** (Mother-of-Pearl, from phase 2). Shock rings with no gap, never sooner after each other than a roll comes back. Just before each clap she stands
  wide open for half a second.
- **Tidal wave** (Undertow, phase 1). The sea draws back for 1.7 s, then a wall of water crosses the room. Only an anchor resting in the floor holds the
  diver. Hold fast and the backwash breaks on the eye, which opens early.
- **Black ink** (Undertow, from phase 2). Pools spread, slow whoever wades in and reach up for them. The anchor wipes a pool away, and it feels that.
- Cutting an arm costs the Undertow 1.5% of its health, down from 3.5%, so the eye is where the fight is won.

### The Countess

A vampire squid as an old noblewoman of the deep: black-red webbed cloak with pale spines inside, eight arms, blue glowing fingertips, huge
blue eyes, tattered lace, a ruff. About 60 to 80 s. Phases at 60% and 25%.

- **Glide.** Swoops across the room with the cloak trailing; the hem cuts. A line warns first.
- **Candlelight.** Her eight arm tips glow, come off and circle as blue lights, then dart at you one after another.
- **Ink of light.** She squirts a glowing cloud and three of her come out of it. They circle the diver, glide in turns and change places, and look, move and
  sound the same. A copy takes 60 damage before it bursts into sparks, with numbers like hers. Only its shadow gives it away: it skips a beat every 1.9 s.
  After 9 s (8 in the last phase) the copies that are left glow red and fly back to her, and each one gives her 3% of her health, never past a phase
  she has lost. So does her partner in the last waltz.
- **The Cloak**, as above. It is announced: she draws the arms up over her head first.
- **The invitation.** She holds out a hand: 0.6 s of warning, then 1.2 s. A throw that reaches it is caught, and she reels the diver in for a bite. A roll slips the
  chain, a haul wrenches it loose at the price of the Heave streak. A chain already running past her, anchor in the floor, pulls her over.
- **Red thirst**, from phase 2: for 4.5 s she glows red and every throw, haul, zip, slam or blast gives her 75% of its damage as health, never past the
  start of the current phase. The whale breaks it, and her torn cloak leaves her open even then.
- **The blood toast.** With the thirst, four drops of blood rise round the room and float to her. Each that arrives gives her 1% of her health. The anchor bursts
  them. Break all four and she chokes: the thirst ends and she lies open.
- Her moves are dealt in shuffled order, never the same twice running, and she never opens with a trap. Each of her blows feeds her 2%.
- **Waltz**, last phase: she and one copy circle you, taking turns to glide.

### The Lantern

An anglerfish the size of a rowing boat: slab of a head, underslung jaw of glass needles, tiny milky eyes, wrecks' rubbish caught in its teeth, a long
rod with a warm light at the end. The room is black apart from lights. About 70 to 90 s. Phases at 65% and 30%.

- **Bite.** The light goes still, then the jaws snap shut around it. The circle it will bite is marked.
- **Trawl.** It ploughs across the whole room with its mouth open, light swinging in front. Side-step, or plant the anchor in its mouth and be towed: haul
  while towed to tear at it.
- **Warm light.** For once the light is the only safe place: a wide gold circle glides through the room for about 4 s, and jaws snap at whoever is outside for
  more than a third of a second. Hitting the jaws at its edge hurts it. At the end the light lingers, and a solid blow blinds it.
- **False lights.** From phase 2 up to three lures. The true one sways, the false ones only bob.
- **Mirage.** Phase 2. The light flares and there are three whole fish round the diver, turning slowly for about 5 s. Two are only light. The true one's
  lure swings, the others bob. Strike the true lure and it goes blind; strike anything else and the lot goes out and it bites.
- **Suitors.** Small parasitic males, `suitor`, swim out and latch on to you. Each one slows you a little. A roll, or any slam, shakes them off.
- **Lights out**, last phase: the lure dies and only its eyes and teeth catch the diver's own light for a moment before each bite.
  Other pairs of eyes blink in the dark with them, but the floor only marks the true bite.

### The Stargazer

A barreleye fish as big as a rowing boat: dark scales, a clear dome for a forehead, and two green eyes inside it that turn. Phases at 62% and 30%.

- **Eyes up.** It calls down shafts of cold light, each marked on the floor first. It can't see the diver, and blows to the dome count for more. Six or seven
  solid ones crack it. Weak taps make it look straight at the diver.
- **Eyes ahead.** A cone of sight sweeps in front of it. Whoever it catches is marked, and shafts follow. Pillars break the sight.
- **Retrace.** Its eyes flash, and for 2.5 s the diver's path is drawn on the floor. Then shafts fall along it in the order it was walked, so never double back. A
  trail that crosses its own body strikes it too: lost for a moment.
- **Constellation.** 4, 5 or 6 stars on the floor, joined one line after another, 0.8 s of warning each. The lines burn. The whole figure stays lit for 6 to 8 s and
  halves all damage. Then the stars are solid, and the anchor knocks one out. No strings, retrace or patterns of shafts meanwhile.
- **Dart and spit.** It charges along a marked line, and spits a slow fan of shots that bend toward the diver.
- **Strings**, from phase 2: curtains of stinging jelly drift across the room. The anchor cuts them.
- **Lights out**, last phase: only the eyes and the dome show, and it looks both ways at once.

### The Undertaker

A giant isopod as big as a cart, with funeral bits caught on his plates. Phases at 64% and 30%. Whatever gets through his plates is cut by another 40, 40 and
20% in the three phases, the whale included.

- **Roll.** He curls up, his path is painted on the floor, and he bounces 2, 3 or 4 times. A tight chain across the path, with the anchor resting in the
  floor, tips him over for about 1.2 s. A chain lying along the path does nothing.
- **Open graves.** He digs two or three holes, marked first. Stepping in costs 1 air. If he rolls into one he sticks, belly up, a little longer than a trip.
- **Headstone.** Thrown at the diver, marked 1.2 s ahead. Inside the ring it chains them to it for up to 8 s: 80 px of chain, and the stone drags. A roll or a zip pulls the
  stone along. Three blows break it. If he rolls into it himself his plates stop nothing for 5 s.
- **Reap.** Wide sweeps of his legs, the next marked before the last one lands. **Burrow.** A ripple follows the diver, then he comes up in a marked circle.
- **Plates and pillbugs**, from phase 2: plates fly out and come back, and he is softer without them. The small ones can be kicked into him.
- **Moult**, last phase: his empty shell rolls about on its own. He heads for the whale bones to eat 5% back unless something heavy stops him.

### ???

Just a random man: heavy, round and always smiling, in an ordinary T-shirt, with a fish tail, in the middle of the proudest city there is. The joke is the place and the
moment, never his looks, and it stops being funny at 60%. About 60 to 180 s. Phases at 60% and 25%.

- **Belly.** A red arc on the floor shows his front, and he keeps turning it to the diver. An anchor thrown at it sinks in for a third of a second and is flung back along
  its own line, which lights up meanwhile. It can't be zipped to or held on to until then, and pulling it in early doesn't make it any softer. Other blows from the
  front do nothing. Hauls through his back do their full damage.
- **Belly flop.** He jumps, his shadow follows the diver, then the circle and two lanes light up 0.8 s before he lands. A ring runs out over the floor with a gap in each lane. One of
  them is always a few steps from the diver, on floor they can reach, also in a corner. Afterwards he lies on his belly for 1.7 s and takes 2.2 times the damage.
  Or he takes two small hops first, each with its own circle.
- **Lunch.** He takes out a sandwich and gets 1.2% of his health back with each of four bites, never past a phase he has lost. A solid blow knocks it out of his hand, and he
  stands there for 1.5 s, sad and open (2.2 times).
- **The change**, at 60%, 4.5 s, and nothing reaches him meanwhile. He looks at the sandwich on the floor, the smile goes, the music stops. "Okay." The room goes dark, light
  climbs up him, and on the beat he stands there in a golden breastplate with a six-pack hammered into it. Same face, serious.
- **Three punches.** Marked dashes across the room, with 0.7, 0.52 and 0.42 s of warning.
- **Flex.** 1.3 s inside a wide golden circle, then a blast that hurts and throws whoever isn't holding on to an anchor in the floor.
- **His anchor.** On a chain like the diver's, marked on the way out and on the way back. While it is stuck, a full haul across the chain pulls him over for about 1.4 s, 2.2 times the damage.
- **Breath.** A punch costs 14%, a flex 30%, a throw 26%, half of it when it hits the diver, and 1.3 times as much in the last stretch. His face gets redder in three
  steps, sweat runs off him and he breathes slower and deeper. With none left he is round again for 2 s and takes double damage.
- **Last stretch.** Both at once: two punches and then the flop, or a throw, a flex and another throw without a pause.
- **The end.** Round again, he shrugs, smiles, waves and swims off.

### The Twin Kings

In the old story five pairs of twin kings ruled Atlantis. These are the last pair: bronze-skinned mermen in white linen. The elder is broad, bearded and gold, with a long spear; the
younger is slim, long-haired and turquoise, with a bowl of lightning. They get up from two thrones in a wide hall. Phases at 62% and 28%.

- **The elder** comes close. Marked thrusts, two and later three in a row; a leap that ends point first in a marked ring; a charge that turns once at the far end, each stretch marked
  before he runs it. A tight chain across the way trips him, as it does the Undertaker.
- **The younger** keeps his distance. His lightning forks in three after 58 px and lies on the floor as thin red lines for 0.5 to 0.7 s first. His ring of 26 sparks closes round the diver in
  2 s, slowly at first, with a gap of 60 to 77 degrees that points at open floor. Nobody starts anything else for the first second of it.
- **Together**, from phase 2, every 9 to 12 s: the elder leaps and plants the spear, the younger strikes it, and 6 or 7 lines run out from it over the floor, 0.85 s after they are marked. The next
  set lies between the lines of the last. Knocking either of them down puts it out.
- **Poise.** Each has 18 of it. A solid throw or haul takes 1, a Heave or a slam 1.5, the whale 5, and it comes back after 5 s of peace. On his feet a king takes 35% of the damage: he gives with
  the blow. At nothing he goes down for 5 s and takes 1.2 times the damage.
- **Brothers.** The one who still stands walks over and lifts the other in 1.1 s. A solid blow drives him off, but he answers it with a thrust or a fork before he tries again. Both down at
  once: 3.2 s, twice the damage, then a marked blow clears the floor round them.
- **Bound.** The chain has to be tight, the anchor in the floor and the diver running. It catches on the first king it touches for 1.6 s, and if it touches the other in that time both are pulled together
  for 1.2 s and lose 7 poise each. They don't fall for it again for 7 s. The first thing the fight explains is this.
- **One crown**, last phase: whoever wears it is golden and nothing hurts him. After 6.5 s he throws it to his brother. It does nothing for a king who is lifting, bound or down.
- They die together: they find each other, kneel back to back and put the crown on the floor.

### Atlas

The first king of Atlantis, a giant on one knee at the north end, with the glass dome over the city across his neck. White beard, bronze skin, tired and proud. He has no way
to win and no way to stop. 7000 health, phases at 65% and 30%. The arena is one screen, 28 by 14 tiles.

- **The columns.** The anchor has to lie on a plate for 1.4 s. Then its column stands for 13 s, later 12, after the anchor is gone. Each takes a quarter off the falling glass and stops
  his hand and his boulders. With all three up he slumps forward: his head is on the floor after a second and stays there for 4.8, 4.4 or 4 s, and takes 5.6 times the damage. Standing he takes
  half, and his arms less. When he gets up a marked circle clears the ground round him, and the plates rest for 7 s.
- **The price.** No weapon in hand, and he feels it: his next blow comes at once, and two to four panes come loose above the diver. Every set ends with a breather of 2.8, 2.5 or 2.2 s, both hands
  on the dome, when nothing falls and nothing strikes. That is the time for a plate.
- **One arm at a time**, because the other holds. A slam that follows the diver, twice in a row from phase 2. A sweep along a marked bow round his shoulder: step in or out. A boulder, flicked along
  a marked way, which bounces once from phase 2. The fist lies there for a moment after a blow.
- **The dome sags** whenever an arm is away: panes fall in marked spots and break into splinters, and after some of them the sea pours in for 3 s. The water pushes outwards and hurts in the middle, one
  shaft at a time, later two. Glass never falls on a plate, next to another pane or a shaft, or where a blow is about to land. Now and then he shrugs and a whole row comes down.
- **It falls**, a part with every phase, after 2.2 s of red floor: first three tiles on each side, then two along the bottom. 22 by 12 tiles are left, with all three plates and room round them.
- **Both hands**, last phase: the dome lies on one shoulder, both arms strike, sometimes together. The columns crack after one use and need 7 s.
- **The end.** Nobody dies. He looks up, the columns rise, he sets the dome on them, walks aside and sits down. Then a voice from further down: "Who let them in?"

### Harder, not longer

Compared with 1.0.0 every boss hits more often, leaves shorter openings and has a second pattern overlapping the first in its last phase. The
fair bot at skill 0.8 should need about 70 to 180 s and lose clearly more air than before.

Health: Shipworm 3000, Bosun 3000, Morning Star 3100, Mother-of-Pearl 3200, Countess 3400, Undertow 5500, Stargazer 5000, Lantern 5500, Undertaker 4300, ??? 5000, Twin Kings 5500 between them, Atlas 7000, Sleeper 15000, Poseidon 15000. In its last phase a boss takes 10% less damage (`Boss.HIDE`), except the Undertaker, the Sleeper and Poseidon, who have armour of their own. Every stun a boss suffers is 40% of what it
was (`Boss.STUN`), about a second: time for a blow or two. The length is meant to be earned back: every
boss takes extra damage while it lies open, and leaves 1 air behind with each phase that is broken, except the Countess.

## The Sleeper

The last and hardest boss, drawn with Cthulhu in mind: a mountain of a head with a beard of tendrils, clawed hands that grip the edge of
the world, ragged wings, and a drowned city built at wrong angles.

### How you reach it

Beat the Undertow and the run is won and saved. Then two hatches open: **surface**, which ends the run with the normal victory, or
**deeper**: a Drop into **The Midnight** (depth 3, theme `midnight`), two fights, the Stargazer, two fights, the Lantern, a rest and
the Undertaker, and from there a last one into **The Sunless Throne**
(depth 4, theme `city`), one rest room with the shop, then the Sleeper. Each of the two refills all air and lifts any curse. Losing there, abandoning or closing the game still counts as a win over the Undertow, and the record
time is the moment the Undertow fell.

### The fight

About 5 to 9 minutes, 15000 health, because a run gets here with around 26 charms. Harder than everything before it, never unfair: every
attack has a tell, a safe spot and an answer that uses the anchor. It takes 40, 30 and 20% less damage in its three phases. No bot has beaten it at this health: at skill 0.8
it takes 42 hits on average before the Sleeper goes down, at 1.0 it takes 32.

The arena is one screen: a chasm along the top, four pillars, 28 tiles wide. Each new idea is shown once alone before it is combined.
Every phase change leaves one air behind.

- **Phase 1, Dreaming (100 to 65%).** Its eyes are shut. Two hands grip the edge of the chasm. They slam, pound three times, rake across the whole
  room, or clap together. After a blow a hand is stuck for a moment, and then it takes 1.4 times the damage. Haul the anchor through a stuck
  hand twice and it slips: the head comes down for 1.4 s and takes 1.9 times the damage.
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

60 brass, its own ending, a title screen where a huge eye opens in the dark water, and a fourth anchor in the Locker:
`star`, **Star Iron**, "It was never iron. Shields don't stop it." damage 1.1, speed 1.05, range 1.15, radius 1.05. Its throws and hauls ignore
shields, though not a siren's ward, and do 0.35 times the damage to a boss that is shut. It can't be bought, only earned.

## Poseidon

The end of the road through Atlantis, and the Sleeper's equal: as long, as hard, and nothing like it. The Sleeper is a place that hates you. Poseidon is a duel
with an old king who happens to own the sea: bronze and foam, a crown of living coral, a robe of moving water.

Two rooms, depth 7, theme `tide`. The drop there is quiet, between golden walls with water running down them, and he grows out of the light below. The hall is dark blue marble and gold
under the moon, one screen, with his throne against the north wall and the sea in its upper corners.

15000 health, phases at 65 and 30%, 40, 30 and 20% less damage in the three of them. Each broken phase leaves one air.

- **The trident.** While he holds it he turns aside three quarters of every blow, a little less while he swings it. He thrusts two to four times along a marked line, strides in
  for a sweep, and throws it. A thrown trident stands in the floor for about three seconds before he walks up to it or calls it back along a marked line.
- **The tug of war.** Hook it and the two of you pull. He heaves for 0.8 s (red, arrows toward him, the diver is dragged along), then draws breath for 0.6 s (gold, "Haul!"). One haul
  counts per breath, three tear it loose; a haul against his heave makes that heave longer. If it reaches his feet, or after 9 s, he has it and sweeps. Torn loose, he is on his knees for 3 to 3.6 s
  and takes nearly everything. Most of his health goes in those seconds.
- **Outranked.** The first thing he does, still sitting, is take the whale: she rises beside the diver, swims over to him and turns red. From then on meter and dial are red and fill up with
  her own colour, at 65% of the usual pace. Full, the whale key calls her back. She comes up under him for 3% of his health and puts him on his knees for about four seconds.
  After 18 s he takes her again.
- **Phase 2, the sea.** Sharks down marked lanes, with a free one always next to the diver's; swordfish that each show their line; and the whale, in red circles that follow the
  diver for the first 0.45 s of 1.25. The sea does something of its own every five seconds, but never while he is on his knees.
- **Phase 3, the flood.** The four corners break off after 1.7 s of warning, the water comes in, and he stands a head taller. The water turns round the hall at 46 px/s; before it
  runs the other way it flashes and stops. The Undertow's wave and whirlpool are his as well, and each one answered costs him his footing. Nothing in the water carries anyone over an edge.
- **The last blow.** Nothing the diver throws can finish him. At the end he goes down, throws the trident once more and holds on with both hands. Four hauls, and his own pull
  brings it home through him. If he wins the tug he throws again.

Beating him gives 60 brass, an ending of its own, a trident in the sand of the title screen, and a fifth anchor: `trident`, **The Trident**, damage 1.1, speed 1.15, range 1.15, radius 1.0. Each enemy a throw
runs through adds 50% for the next, up to three. Alone against one enemy it hits like Star Iron, but shields stop it.

Measured with 28 random charms and no damage taken, next to the Sleeper under the same conditions:

| Bot skill | Poseidon | The Sleeper |
|---|---|---|
| 0.8 | 589 and 470 s, 62 and 47 hits | 706 s, 70 hits |
| 1.0 | 399 and 386 s, 28 and 32 hits | 409 s, 27 hits |

In ordinary rooms of the Trench and Atlantis the bots needed 72 s (0.8) and 71 s (1.0) with the Trident, 70 and 65 s with Star Iron, 78 and 69 s with the Bower Anchor.

In a fair fight he beat both of them six times out of six, after 42 to 132 s, and bots that hammer the buttons every time.

## Balance targets

Measured with the test bot, starting from default progress and without god mode. It sees every telegraph but plays without cunning.

| Bot skill | Wins against the Undertow | Last measured |
|---|---|---|
| 0.8, good | about 15% | 1 of 20 runs |
| 1.0, expert | about 25% | 6 of 20 runs |

In 1.2.0, with six rooms per depth and 28 charms, it was 0 of 23 and 7 of 24. Eight rooms and 40 charms made it 6 of 24 and 7 of 24, even with shop prices up by 70%, so two rooms per depth stopped paying charms and the crew got more health. With 15 and 30% more health it was 2 of 12 and 0 of 12, so that came down to 10 and 20%: 2 of 7 and 1 of 7. Then the anchor stopped breaking shots and lost most of its damage up close, the Shipworm and the Morning Star got faster, and every boss hardened in its last phase. That made it 0 of 7 and 0 of 7 in 1.3.1. Taking the extra health off the crew again changed nothing, because runs end at bosses, with little air left. Two air in every third and fifth room did: the figures above. Runs end all over the first three stages.

With 22 random charms and full air the bot beats the man in Atlantis 11 times out of 24 at skill 0.8 and 19 out of 24 at 1.0, in about 110 s. The Stargazer, at the same
depth and with the same charms, went down 2 times out of 10 and 5 out of 10, the Lantern 2 out of 10 at 0.8.

One boss at a time, bot at 0.8 with the charms a run has by then. Hits are counted with no damage taken, so every fight is seen to the end.

| Boss | Time | Hits taken | In 1.0.0 | Hammering both buttons |
|---|---|---|---|---|
| The Shipworm | about 100 s | 2 to 4 | | loses every time |
| The Bosun | 87 s | 1.0 | 34 s, 0.4 | loses every time |
| The Morning Star | 139 s | 3.3 | | loses every time |
| Mother-of-Pearl | about 170 s | 9 | 56 s, 0.3 | loses every time |
| The Countess | about 150 s | 5 | | loses every time |
| The Undertow | 145 s | 7.5 | 66 s, 2.3 | loses every time |
| The Stargazer | 86 s | 5 | | loses every time |
| The Lantern | 185 s | 6 | | loses every time |
| The Undertaker | 222 s | 9 | | loses every time |
| ??? | 153 s | 7 | | loses every time |
| Atlas | 139 s | 6 | | loses every time |
| The Sleeper | 626 s | 56 | | loses every time |
| The Twin Kings | 178 s | 8 | | loses every time |

- Clicking attack every 0.12 s (`--spam=left`) builds no streak, and at arm's length does 9 damage a second, against 38 for full throws and hauls (it was 20). With the bot's own dodging it still wins some single fights, always slower.
- The Sleeper is optional and meant to be the wall at the end: very few should beat it. Last measured: 0 of 8 with the bot at 0.8 and 1.0. At 7000 health it was 4 of 38.
- A winning run should end with under about 100 pearls left. Last measured: 40 on average, with 84 brass and 19 charms.
