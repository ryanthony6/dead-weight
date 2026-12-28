extends Node
## Autoload "Game": the current run, what is kept between runs, settings and saving.

const ROOMS_PER_DEPTH := 6
const DEPTH_NAMES := ["The Wreck", "The Reef", "The Trench", "The Drowned City"]
const THEMES := ["wreck", "reef", "trench", "city"]
const CITY := 3  ## below the last real depth: one rest, then the Sleeper

## Permanent upgrades bought with brass. `costs` has one entry per level.
const LOCKER := {
	&"tank": {name = "Bigger Tank", text = "Start with one more air.", costs = [40, 100]},
	&"purse": {name = "Coin Purse", text = "Start with 20 more pearls.", costs = [15, 30, 60]},
	&"reroll": {name = "Loaded Dice", text = "One more charm reroll each run.", costs = [20, 40, 80]},
	&"keepsake": {name = "Keepsake", text = "Start with a random common charm.", costs = [80]},
	&"medic": {name = "Ship's Medic", text = "Get 2 air back after each boss.", costs = [50]},
	&"wind": {name = "Second Wind", text = "Once a run, get back up with 2 air.", costs = [150]},
}

## damage/speed/range/radius multiply the player's base throw; bounces are added.
const ANCHORS := {
	&"anchor": {name = "Bower Anchor", text = "The one that sank with you.", cost = 0,
		damage = 1.0, speed = 1.0, range = 1.0, radius = 1.0, bounces = 0},
	&"grapnel": {name = "Grapnel", text = "Light and quick. Bounces once, hits softer.", cost = 60,
		damage = 0.72, speed = 1.35, range = 1.1, radius = 0.85, bounces = 1},
	&"stone": {name = "Mooring Stone", text = "Slow and short, but it flattens things.", cost = 90,
		damage = 1.55, speed = 0.78, range = 0.8, radius = 1.4, bounces = 0},
	&"star": {name = "Star Iron", text = "It was never iron. Shields don't stop it.", cost = -1,  # taken from the Sleeper, never sold
		damage = 1.1, speed = 1.05, range = 1.15, radius = 1.05, bounces = 0},
}


class Run:
	var depth := 0  ## 0..2
	var room := 0  ## 0..5; 4 is the rest stop, 5 is the boss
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
	var curse := &""  ## murk, crew or thin
	var curse_rooms := 0  ## rooms left on the curse
	var curse_live := false  ## off in the room where the idol was touched
	var objective := &""  ## this room's goal: "", bells, salvage or crossing
	var goals := []  ## per depth: {room, kind, idol}, drawn up by Objective
	var last_feature := &""

	func kind() -> StringName:  ## fight, rest or boss
		if depth == CITY:
			return &"rest" if room == 0 else &"boss"
		return {4: &"rest", 5: &"boss"}.get(room, &"fight")

	func stacks(id: StringName) -> int:
		return charms.get(id, 0)

	## 0..17 across the whole run; drives enemy count and toughness.
	func level() -> int:
		return depth * ROOMS_PER_DEPTH + room


var save_path := "user://save.json"
var run: Run
var settings := {music = 0.7, sfx = 0.8, shake = 1.0, fullscreen = false}
var meta := {
	brass = 0, locker = {}, anchors = ["anchor"], anchor = "anchor",
	runs = 0, wins = 0, best_level = 0, best_time = 0.0, sleeper_wins = 0, tutorial_done = false, hints = [],
}


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():  # test runs leave the player's save alone and start from nothing
		save_path = "user://dev_save.json"
	if args.is_empty() or "--keep" in args:
		load_save()
	apply_settings()


func new_run() -> Run:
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


func add_charm(id: StringName) -> void:
	run.charms[id] = run.stacks(id) + 1
	if id == &"lung":
		run.max_hp += 1
		run.hp = mini(run.hp + 1, run.max_hp)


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
	meta.brass += run.brass - run.banked
	run.banked = run.brass
	meta.best_level = maxi(meta.best_level, run.level())
	save()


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
	if id == &"star" and meta.sleeper_wins <= 0:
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
		for k in ["brass", "runs", "wins", "best_level", "sleeper_wins"]:  # JSON turns ints into floats
			meta[k] = int(meta[k])
