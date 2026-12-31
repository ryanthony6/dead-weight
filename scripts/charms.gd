class_name Charms
## Every charm in the game. The order here is the frame order in charms.png.

enum { COMMON, RARE, EPIC }

const LIST := {
	&"fluke": {name = "Heavy Fluke", text = "Anchor hits deal 20% more damage.", tier = COMMON, max = 4},
	&"chain": {name = "Long Chain", text = "Throw 20% further.", tier = COMMON, max = 2},
	&"grease": {name = "Whale Grease", text = "Throw and haul 20% faster. Hauls hit 15% harder.", tier = COMMON, max = 3},
	&"boots": {name = "Cork Boots", text = "Move 10% faster. Roll and zip again sooner.", tier = COMMON, max = 2},
	&"lung": {name = "Spare Lung", text = "One more air, filled right away.", tier = COMMON, max = 3},
	&"barbs": {name = "Barbed Chain", text = "The chain cuts enemies that touch it.", tier = RARE, max = 3},
	&"skip": {name = "Skipping Stone", text = "Throws bounce off walls one more time.", tier = RARE, max = 2},
	&"twin": {name = "Twin Flukes", text = "Throws send out two ghost anchors.", tier = EPIC, max = 2},
	&"elmo": {name = "St. Elmo's Fire", text = "Hits arc lightning to 2 nearby enemies.", tier = EPIC, max = 3},
	&"undertow": {name = "Riptide", text = "Hauling drags enemies along with the anchor.", tier = RARE, max = 1},
	&"cold": {name = "Black Ice", text = "Hits chill enemies and slow them by 30%.", tier = COMMON, max = 2},
	&"powder": {name = "Powder Slam", text = "Slams are 20% wider and set enemies alight.", tier = RARE, max = 3},
	&"depth": {name = "Depth Charge", text = "Zipping leaves a bomb where you stood.", tier = RARE, max = 2},
	&"whirl": {name = "Whirlpool", text = "At rest, the anchor pulls enemies in.", tier = RARE, max = 2},
	&"bell": {name = "Diving Bell", text = "Start each room with a shield for one hit.", tier = RARE, max = 2},
	&"leech": {name = "Leech Tooth", text = "Every 14 kills give back 1 air.", tier = RARE, max = 2},
	&"rhythm": {name = "Shanty Rhythm", text = "The Heave window lasts 35% longer.", tier = COMMON, max = 2},
	&"chorus": {name = "Chorus", text = "Your Heave streak counts 60% more.", tier = RARE, max = 1},
	&"crusher": {name = "Hull Breaker", text = "Wall smacks deal double damage.", tier = COMMON, max = 2},
	&"last": {name = "Last Breath", text = "At 1 air, deal 50% more damage.", tier = RARE, max = 1},
	&"magpie": {name = "Magpie", text = "30% more pearls, and they fly to you.", tier = COMMON, max = 2},
	&"cheap": {name = "Cheap Shot", text = "The first hit on a fresh enemy deals 50% more.", tier = COMMON, max = 2},
	&"echo": {name = "Echo", text = "Slams strike a second time.", tier = EPIC, max = 2},
	&"ballast": {name = "Ballast", text = "Deal 30% more damage, but move 12% slower.", tier = RARE, max = 1},
	&"horn": {name = "Whaler's Horn", text = "The whale meter fills 30% faster.", tier = COMMON, max = 2},
	&"tripwire": {name = "Tripwire", text = "Tripped enemies stay down longer and take damage.", tier = RARE, max = 2},
	&"gaff": {name = "Gaff Hook", text = "Things you fling hit 60% harder.", tier = RARE, max = 2},
	&"pirate": {name = "Walk the Plank", text = "Overboard enemies pay 70% more and fill the whale meter.", tier = COMMON, max = 1},
	&"splinter": {name = "Splinters", text = "Throws that hit a wall spray splinters.", tier = COMMON, max = 3},
	&"running": {name = "Running Start", text = "A hit after a roll deals 35% more and halves its wait.", tier = COMMON, max = 2},
	&"spikes": {name = "Spiked Suit", text = "Getting hit sets off spines and keeps you safe longer.", tier = COMMON, max = 2},
	&"haggle": {name = "Haggler", text = "The shop charges 15% less.", tier = COMMON, max = 2},
	&"mirror": {name = "Polished Iron", text = "Rolling through a shot sends it back.", tier = RARE, max = 1},
	&"taut": {name = "Taut Line", text = "The longer the chain, the harder the haul, up to 35%.", tier = RARE, max = 2},
	&"remora": {name = "Remora", text = "A fish circles you, bites enemies and eats shots.", tier = RARE, max = 3},
	&"wake": {name = "Boiling Wake", text = "Zipping leaves a trail that scalds and stops shots.", tier = RARE, max = 2},
	&"miser": {name = "Miser's Purse", text = "1% more damage for every 3 pearls, up to 40%.", tier = RARE, max = 1},
	&"kraken": {name = "Kraken's Arm", text = "A full slam raises a tentacle that hits and stuns.", tier = EPIC, max = 2},
	&"storm": {name = "Storm Glass", text = "Every 6th hit calls lightning on the toughest enemy.", tier = EPIC, max = 2},
	&"helmet": {name = "Glass Helmet", text = "Deal 50% more damage, but hold 1 less air.", tier = EPIC, max = 1},
}

const TIER_NAMES := ["Common", "Rare", "Epic"]


static func index(id: StringName) -> int:
	return LIST.keys().find(id)


## Picks `count` different charms the run can still take. `luck` 0..1 shifts the odds toward rarer ones, 2 leaves the common ones out.
static func roll(owned: Dictionary, count: int, luck := 0.0) -> Array[StringName]:
	var pool := {}
	for id: StringName in LIST:
		if owned.get(id, 0) < LIST[id].max:
			pool[id] = [10.0 * minf(1.0, 2.0 - luck), 5.0 + 6.0 * luck, 1.6 + 5.0 * luck][LIST[id].tier]
	var out: Array[StringName] = []
	while out.size() < count and not pool.is_empty():
		var total := 0.0
		for w: float in pool.values():
			total += w
		var r := randf() * total
		for id: StringName in pool:
			r -= pool[id]
			if r <= 0.0:
				out.append(id)
				pool.erase(id)
				break
	return out
