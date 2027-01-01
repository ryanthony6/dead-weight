extends Node
## Autoload "Game": the current run, what is kept between runs, settings and saving.

const ROOMS_PER_DEPTH := 8
const DEPTH_NAMES := ["The Wreck", "The Reef", "The Trench", "The Midnight", "The Sunless Throne", "", "Atlantis", "The Throne of Tides"]
const THEMES := ["wreck", "reef", "trench", "midnight", "city", "base", "atlantis", "tide"]
const MIDNIGHT := 3  ## below the Undertow, for those who go on: a stage with three bosses
const CITY := 4  ## one rest, then the Sleeper
const BASE := 5  ## no depth at all: the lobby, where the diver lives between runs
const ATLANTIS := 6  ## the other way on from the Undertow, beside the Midnight and as hard
const TIDE := 7  ## below Atlantis as the city is below the Midnight: one rest, then Poseidon
const TIER := [0, 1, 2, 3, 4, 0, 3, 4]  ## how far down each depth counts as. Everything that gets harder goes by this, not by its number

## `card` is a frame of portraits.png, `weakness` a key of WEAKNESSES.
const BOSSES := {
	&"bosun": {card = 0, name = "The Bosun", line = "He still wants the decks clean", weakness = &"leaden"},
	&"clam": {card = 1, name = "Mother-of-Pearl", line = "Everyone looks inside once", weakness = &"brittle"},
	&"undertow": {card = 2, name = "The Undertow", line = "It took the ship", weakness = &"waterlogged"},
	&"sleeper": {card = 3, name = "The Sleeper", line = "Do not wake it", weakness = &"dread"},
	&"countess": {card = 4, name = "The Countess", line = "She dresses for dinner", weakness = &"bleeding"},
	&"lantern": {card = 5, name = "The Lantern", line = "Such a small, warm light", weakness = &"drawn"},
	&"starfish": {card = 6, name = "The Morning Star", line = "It points at everyone", weakness = &"dazzled"},
	&"barreleye": {card = 7, name = "The Stargazer", line = "It sees you through its own skull", weakness = &"watched"},
	&"isopod": {card = 8, name = "The Undertaker", line = "Everything sinks to him in the end", weakness = &"rusted"},
	&"shipworm": {card = 9, name = "The Shipworm", line = "It is eating the ship", weakness = &"frayed"},
	&"merman": {card = 10, name = "???", line = "Just a random man", weakness = &"random"},
	&"kings": {card = 11, name = "The Twin Kings", line = "One crown was never enough", weakness = &"divided"},
	&"atlas": {card = 12, name = "Atlas", line = "He has never once put it down", weakness = &"burdened"},
	&"poseidon": {card = 13, name = "Poseidon", line = "Every drop of it is his", weakness = &"outranked"},
}

## Laid on the diver for as long as the boss lives. The order is the frame order of weaknesses.png.
const WEAKNESSES := {
	&"leaden": {name = "Leaden", text = "You walk slower."},
	&"bleeding": {name = "Bleeding", text = "Her hits heal her. No air until she's gone."},
	&"brittle": {name = "Brittle", text = "The Heave window is shorter."},
	&"drawn": {name = "Drawn", text = "You drift toward its light."},
	&"waterlogged": {name = "Waterlogged", text = "Zips take longer to come back."},
	&"dread": {name = "Dread", text = "The whale meter fills half as fast."},
	&"dazzled": {name = "Dazzled", text = "Rolls take longer to come back."},
	&"watched": {name = "Watched", text = "Shots bend toward you."},
	&"rusted": {name = "Rusted", text = "The anchor comes home slower."},
	&"frayed": {name = "Frayed", text = "Your throws reach 20% less."},
	&"random": {name = "???", text = "Nobody knows. It keeps changing."},  # RandomMan lays one of the others
	&"divided": {name = "Divided", text = "Charms with more than one copy count one less."},
	&"burdened": {name = "Burdened", text = "The anchor flies slower."},
	&"outranked": {name = "Outranked", text = "The whale answers to him, until you win her back."},
}
const ROOMS := [8, 8, 8, 8, 2, 1, 8, 2]  ## per depth
const BOSS_ROOMS := [{5: &"shipworm", 7: &"bosun"}, {5: &"starfish", 7: &"clam"}, {5: &"countess", 7: &"undertow"}, {2: &"barreleye", 5: &"lantern", 7: &"isopod"}, {1: &"sleeper"}, {}, {2: &"merman", 5: &"kings", 7: &"atlas"}, {1: &"poseidon"}]  ## per depth

## Permanent upgrades bought with brass. `costs` has one entry per level.
const LOCKER := {
	&"tank": {name = "Bigger Tank", text = "Start with one more air.", costs = [40, 100]},
	&"purse": {name = "Coin Purse", text = "Start with 20 more pearls.", costs = [15, 30, 60]},
	&"reroll": {name = "Loaded Dice", text = "One more charm reroll each run.", costs = [20, 40, 80]},
	&"keepsake": {name = "Keepsake", text = "Start with a random common charm.", costs = [80]},
	&"medic": {name = "Ship's Medic", text = "Get 2 air back after each boss.", costs = [50]},
	&"wind": {name = "Second Wind", text = "Once a run, get back up with 2 air.", costs = [150]},
}

## damage/speed/range/radius multiply the player's base throw; bounces are added. A cost of -1 is one a last boss gives up, `hint` says which.
const ANCHORS := {
	&"anchor": {name = "Bower Anchor", text = "The one that sank with you.", cost = 0,
		damage = 1.0, speed = 1.0, range = 1.0, radius = 1.0, bounces = 0},
	&"grapnel": {name = "Grapnel", text = "Light and quick. Bounces once, hits softer.", cost = 60,
		damage = 0.72, speed = 1.35, range = 1.1, radius = 0.85, bounces = 1},
	&"stone": {name = "Mooring Stone", text = "Slow and short, but it flattens things.", cost = 90,
		damage = 1.55, speed = 0.78, range = 0.8, radius = 1.4, bounces = 0},
	&"star": {name = "Star Iron", text = "It was never iron. Shields don't stop it.", cost = -1, hint = "Beat what sleeps below.",  # never sold
		damage = 1.1, speed = 1.05, range = 1.15, radius = 1.05, bounces = 0},
	&"trident": {name = "The Trident", text = "Runs them through, each one in the row harder.", cost = -1, hint = "A king below Atlantis still holds it.",
		damage = 1.1, speed = 1.15, range = 1.15, radius = 1.0, bounces = 0},
}


class Run:
	var depth := 0  ## 0..2, then MIDNIGHT and CITY, or ATLANTIS and TIDE
	var room := 0  ## 0..7; 6 is the rest stop, 7 the depth's boss. See BOSS_ROOMS for the others
	var reward := &"charm"  ## what this room pays: charm, air, pearls, elite, shop, boss
	var hp := 5
	var max_hp := 5
	var shield := 0
	var pearls := 0
	var brass := 0  ## earned this run
	var banked := 0  ## how much of it is already in the save
	var counted := false  ## the run is in the records
	var record := false  ## and it was a new best
	var charms := {}  ## StringName -> stacks
	var anchor := &"anchor"
	var rerolls := 0
	var revive := false
	var kills := 0
	var streak := 0  ## Heaves in a row
	var best_streak := 0
	var rooms_cleared := 0
	var time := 0.0
	var won_at := 0.0  ## when the Undertow went down, 0 before that
	var killer := ""  ## display name of whatever landed the last hit
	var breach := 0.0  ## 0..1, the whale meter
	var whale_wait := 0.0  ## seconds until she can be called again
	var weakness := &""  ## what this room's boss has laid on the diver
	var beaten: Array[StringName] = []  ## bosses put down this run
	var curse := &""  ## a key of UiKit.CURSES
	var last_curse := &""  ## the last one an idol had to offer
	var curse_rooms := 0  ## rooms left on the curse
	var curse_live := false  ## off in the room where the idol was touched
	var objective := &""  ## this room's goal: "", bells, salvage or crossing
	var goals := []  ## per depth: {room, kind, idol}, drawn up by Objective
	var last_feature := &""

	func kind() -> StringName:  ## fight, rest, boss or lobby
		if depth == BASE:
			return &"lobby"
		if boss_kind() != &"":
			return &"boss"
		return &"rest" if room == (0 if ROOMS[depth] == 2 else ROOMS_PER_DEPTH - 2) else &"fight"

	func boss_kind() -> StringName:  ## empty when nobody special lives here
		return BOSS_ROOMS[depth].get(room, &"")

	func stacks(id: StringName) -> int:
		var n: int = charms.get(id, 0)
		return n - 1 if n > 1 and weakness == &"divided" else n

	## How far down this is, counted in rooms.
	func level() -> int:
		return depth * ROOMS_PER_DEPTH + room

	func tier() -> int:
		return TIER[depth]

	## Drives enemy count and toughness: 6 more with every tier, however many rooms a depth has.
	func strength() -> float:
		return tier() * 6.0 + room * (1.0 if ROOMS[depth] == 2 else 6.0 / ROOMS_PER_DEPTH)

	## Everything above as plain data, and back again.
	func pack() -> Dictionary:
		var out := {}
		for p in get_property_list():
			if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
				var v: Variant = get(p.name)
				out[p.name] = v.duplicate(true) if v is Array or v is Dictionary else v
		return out

	func unpack(from: Dictionary) -> void:
		for k: String in from:
			var v: Variant = get(k)
			if v is Array:
				v.assign(from[k].duplicate(true))
			elif k in self:
				set(k, from[k].duplicate(true) if from[k] is Dictionary else from[k])


const ASIDE := 1  ## goes up when dives put aside by an older version can't be picked up any more

var save_path := "user://save.json"
var run: Run
## The run as it was when this room began, with the seed and the layout before it, so the room can be built again.
## For the drop between two depths there is only the run.
var entry := {}
## A dive that was put aside: its entry, `now` for the run as it was left, and `left` for what a room already won still held.
var aside := {}
var settings := {music = 0.7, sfx = 0.8, shake = 1.0, fullscreen = false}
var meta := {
	brass = 0, locker = {}, anchors = ["anchor"], anchor = "anchor",
	runs = 0, wins = 0, best_level = 0, best_time = 0.0, sleeper_wins = 0, tide_wins = 0, tutorial_done = false, hints = [], stages = 5, rooms = ROOMS_PER_DEPTH,
	found = [], fresh = [],  ## the book: ids of charms, curses and weaknesses met, and those not looked at yet
}


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():  # test runs leave the player's save alone and start from nothing
		save_path = "user://dev_save.json"
	if args.is_empty() or "--keep" in args:
		load_save()
		_load_aside()
	apply_settings()


func new_run() -> Run:
	entry = {}
	run = Run.new()
	run.anchor = StringName(meta.anchor)
	run.max_hp += locker_level(&"tank")
	run.hp = run.max_hp
	run.pearls = 20 * locker_level(&"purse")
	run.rerolls = locker_level(&"reroll")
	run.revive = locker_level(&"wind") > 0
	if locker_level(&"keepsake") > 0:
		var commons: Array = Charms.LIST.keys().filter(
			func(id: StringName) -> bool: return Charms.LIST[id].tier == Charms.COMMON)
		add_charm(commons.pick_random())
	return run


## A stand-in for the lobby, so the room and the diver have something to read. It never ends, so it is never on record.
func idle_run() -> void:
	entry = {}
	run = Run.new()
	run.depth = BASE
	run.anchor = StringName(meta.anchor)


## Writes a charm, curse or weakness in the book, and saves at once: it stays found however the run goes.
func discover(id: StringName) -> void:
	if String(id) not in meta.found:
		meta.found.append(String(id))
		meta.fresh.append(String(id))
		save()


func add_charm(id: StringName) -> void:
	discover(id)
	run.charms[id] = run.charms.get(id, 0) + 1
	if id == &"lung":
		run.max_hp += 1
		run.hp = mini(run.hp + 1, run.max_hp)
	elif id == &"helmet":
		run.max_hp = maxi(1, run.max_hp - 1)
		run.hp = mini(run.hp, run.max_hp)


## Puts a won run on record while it may still go on: the win, the time and the brass so far.
## Calling it again only adds what was earned since.
func bank() -> void:
	if not run.counted:
		run.counted = true
		meta.runs += 1
		meta.wins += 1
		var time := run.won_at if run.won_at > 0.0 else run.time  # going deeper doesn't cost the record
		run.record = meta.best_time == 0.0 or time < meta.best_time
		if run.record:
			meta.best_time = time
	_pocket()


## The end of the run, however it ended. Returns true on a new best. Harmless when called twice.
func end_run(won: bool) -> bool:
	_forget_aside()
	if won:
		bank()
		return run.record
	if not run.counted:
		run.counted = true
		meta.runs += 1
		run.record = run.level() > meta.best_level
	_pocket()
	return run.record


func _pocket() -> void:
	if run.brass != run.banked:
		_forget_aside()  # or the same brass could be had twice
	meta.brass += run.brass - run.banked
	run.banked = run.brass
	meta.best_level = maxi(meta.best_level, run.level())
	save()


# ------------------------------------------------------------ a dive put aside
## Puts this run away for another day. `left` is empty when the room starts over.
func put_aside(left: Dictionary) -> void:
	if run.won_at > 0.0:
		bank()
	aside = entry.duplicate(true)
	aside.merge({version = ASIDE, now = run.pack(), left = left}, true)
	var f := FileAccess.open(_aside_path(), FileAccess.WRITE)
	if f:
		f.store_var(aside)


## The run as its room began. What the diver had used up by the time they left is taken off again with wear().
func pick_up() -> void:
	entry = {}
	run = Run.new()
	run.unpack(aside.run)


## A room that starts over gives nothing back: no air, no whale and no time.
func wear(now: Dictionary) -> void:
	run.hp = mini(run.hp, now.hp)
	run.shield = mini(run.shield, now.shield)
	run.breach = minf(run.breach, now.breach)
	run.whale_wait = now.whale_wait
	run.revive = now.revive
	run.time = now.time


## Ends the dive that was put aside, as if it had been abandoned: its brass is kept.
func settle_aside() -> void:
	run = left_run()
	end_run(run.won_at > 0.0)


func left_run() -> Run:
	var r := Run.new()
	r.unpack(aside.now)
	return r


func _forget_aside() -> void:
	aside = {}
	if FileAccess.file_exists(_aside_path()):
		DirAccess.remove_absolute(_aside_path())


func _load_aside() -> void:
	if FileAccess.file_exists(_aside_path()):
		var data: Variant = FileAccess.open(_aside_path(), FileAccess.READ).get_var()
		if data is Dictionary and data.get("version", 0) == ASIDE:
			aside = data


func _aside_path() -> String:
	return save_path.trim_suffix(".json") + "_dive.dat"


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and run and run.won_at > 0.0:
		bank()


func locker_level(id: StringName) -> int:
	return int(meta.locker.get(String(id), 0))


## Price of the next level, or -1 when maxed.
func locker_cost(id: StringName) -> int:
	var costs: Array = LOCKER[id].costs
	var lvl := locker_level(id)
	return costs[lvl] if lvl < costs.size() else -1


func buy_locker(id: StringName) -> bool:
	var cost := locker_cost(id)
	if cost < 0 or meta.brass < cost:
		return false
	meta.brass -= cost
	meta.locker[String(id)] = locker_level(id) + 1
	save()
	return true


func owns_anchor(id: StringName) -> bool:
	return String(id) in meta.anchors


## Buys the anchor if needed, then equips it. False when it can't be afforded.
func choose_anchor(id: StringName) -> bool:
	if ANCHORS[id].cost < 0 and not owns_anchor(id):  # earned, never bought
		return false
	if not owns_anchor(id):
		if meta.brass < ANCHORS[id].cost:
			return false
		meta.brass -= ANCHORS[id].cost
		meta.anchors.append(String(id))
	meta.anchor = String(id)
	save()
	return true


func apply_settings() -> void:
	for pair in [["Music", settings.music], ["SFX", settings.sfx]]:
		var bus := AudioServer.get_bus_index(pair[0])
		if bus >= 0:
			AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(pair[1], 0.0001)))
	if DisplayServer.get_name() != "headless":
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if settings.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		var now := DisplayServer.window_get_mode()
		if (now == DisplayServer.WINDOW_MODE_FULLSCREEN) != settings.fullscreen:
			DisplayServer.window_set_mode(want)


func save() -> void:
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({settings = settings, meta = meta}, "\t"))


func load_save() -> void:
	if not FileAccess.file_exists(save_path):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if data is Dictionary:
		settings.merge(data.get("settings", {}), true)
		meta.merge(data.get("meta", {}), true)
		if not data.get("meta", {}).has("rooms"):
			_lengthen(data.get("meta", {}).has("stages"))
		for k in ["brass", "runs", "wins", "best_level", "sleeper_wins", "tide_wins"]:  # JSON turns ints into floats
			meta[k] = int(meta[k])


## A save from when every depth had six rooms. Its best time was set on a shorter way down, so it is put aside.
func _lengthen(knows_midnight: bool) -> void:
	var old := int(meta.best_level)
	if not knows_midnight and old >= 18:  # saved before the Midnight was found
		old += 6
	@warning_ignore("integer_division")
	var depth := mini(old / 6, CITY)
	var at := old - depth * 6
	if depth < CITY:
		at = [[0, 1, 2, 3, 6, 7], [0, 1, 2, 5, 6, 7], [0, 1, 2, 5, 6, 7], [0, 2, 3, 5, 6, 7]][depth][at]
	meta.best_level = depth * ROOMS_PER_DEPTH + at
	if meta.best_time > 0.0:
		meta.best_time_short = meta.best_time
		meta.best_time = 0.0
