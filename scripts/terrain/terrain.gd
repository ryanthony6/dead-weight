class_name Terrain
extends Node2D
## What a room does besides hold walls: rolling decks, currents, mines, pits and the rest.
## Picks the layout and features for a room, then passes hits and pushes on to them.

const FEATURES := {
	&"deck": preload("res://scripts/terrain/deck.gd"),
	&"cannon": preload("res://scripts/terrain/cannons.gd"),
	&"planks": preload("res://scripts/terrain/pits.gd"),
	&"current": preload("res://scripts/terrain/currents.gd"),
	&"coral": preload("res://scripts/terrain/coral.gd"),
	&"geyser": preload("res://scripts/terrain/geysers.gd"),
	&"dark": preload("res://scripts/terrain/crystals.gd"),
	&"mine": preload("res://scripts/terrain/mines.gd"),
	&"chasm": preload("res://scripts/terrain/pits.gd"),
	&"snare": preload("res://scripts/terrain/snares.gd"),
	&"plate": preload("res://scripts/terrain/plates.gd"),
	&"spears": preload("res://scripts/terrain/spears.gd"),
}
const BY_DEPTH := [[&"deck", &"cannon", &"planks"], [&"current", &"coral", &"geyser"], [&"dark", &"mine", &"chasm"], [&"dark", &"mine", &"chasm"],
	[], [], [&"plate", &"spears", &"chasm"]]
const NEEDS_LAYOUT := [&"chasm"]  ## can't be dropped into just any room
const MARKS := {"C": &"cannon", "r": &"planks", "b": &"coral", "v": &"geyser", "x": &"dark", "m": &"mine", "y": &"snare", "P": &"plate", "L": &"plate", "s": &"spears",
	"<": &"current", ">": &"current", "^": &"current", "w": &"current"}
const BOSS_HELP := {&"undertow": &"dark"}  ## what each arena gives the diver to work with
const HINTS := {
	&"deck": "When the deck rolls, a planted anchor holds you still",
	&"cannon": "Hit a cannon and it fires",
	&"planks": "Slam rotten planks and they give way",
	&"current": "Currents carry everything. A planted anchor holds you",
	&"coral": "The anchor bounces off coral and hits harder",
	&"geyser": "Hit a vent to set it off",
	&"dark": "Hit a crystal for light. Lurkers can't stand it",
	&"mine": "Hook a mine, haul, and let it fly past you",
	&"chasm": "Throw across, then {dodge}. Knock them in while you're at it",
	&"snare": "Some lights have teeth. Set them off with the anchor",
	&"plate": "Let the anchor rest on a plate and its lions breathe light. Stay out of it",
	&"spears": "When the holes light up, step off them. Others won't",
}

static var force := {}  ## dev: features, objective, layout, curse

var world: World
var parts: Array[Feature] = []
var names: Array[StringName] = []
var cargos: Array[Cargo] = []
var pits: Feature
var idol: Idol


# --------------------------------------------------------------- choosing a room
## {id, rows, features} for the next room. Also settles which goal it has, if any.
static func plan(run: Game.Run, kind: StringName, avoid: String) -> Dictionary:
	run.objective = &""
	if kind != &"fight":
		var p := Layouts.pick(kind) if kind == &"rest" else Layouts.arena(run.boss_kind())
		var help: Array[StringName] = []
		if BOSS_HELP.has(run.boss_kind()):
			help.append(BOSS_HELP[run.boss_kind()])
		return {id = String(kind), rows = p.rows, features = help}
	run.objective = StringName(force.get("objective", &"" if force.has("features") else Objective.here(run)))
	var out := {}
	for i in 6:
		out = _draw_plan(run)
		if out.id != avoid:
			break
	return out


static func _draw_plan(run: Game.Run) -> Dictionary:
	if run.objective != &"":
		var o := LayoutsExtra.pick(String(run.objective), int(force.get("layout", -1)))
		return {id = o.id, rows = o.rows, features = [] as Array[StringName]}
	var picked := choose_features(run)
	if picked.is_empty() or (picked[0] not in NEEDS_LAYOUT and not force.has("layout") and randf() < 0.22):
		var p := Layouts.pick(&"fight")
		return {id = "plain %d" % p.index, rows = p.rows, features = picked}
	var pools := run.depth == Game.ATLANTIS and picked[0] == &"chasm"  # it has its own, laid out like a city
	var made := LayoutsExtra.pick("pools" if pools else String(picked[0]), int(force.get("layout", -1)))
	return {id = made.id, rows = made.rows, features = picked}


## One feature, two from the third room on. The same one never leads twice running.
static func choose_features(run: Game.Run) -> Array[StringName]:
	var out: Array[StringName] = []
	if force.has("features"):
		out.assign(force.features)
		return out
	if run.level() == 0 and not Game.meta.tutorial_done:
		return out
	if run.depth == Game.MIDNIGHT and run.room == 0:
		out.append(&"snare")
		return out
	var pool: Array = BY_DEPTH[run.depth].duplicate()
	pool.shuffle()
	if pool[0] == run.last_feature:
		pool.push_back(pool.pop_front())
	out.append(pool.pop_front())
	run.last_feature = out[0]
	if run.depth == Game.MIDNIGHT:
		out.append(&"snare")
	elif run.room >= 2 and run.depth == Game.ATLANTIS and out[0] == &"chasm":
		out.append(&"plate")  # the walks between its pools are too narrow for spears
	elif run.room >= 2:
		out.append(pool[0] if pool[0] not in NEEDS_LAYOUT else pool[1])
	return out


# -------------------------------------------------------------------------- setup
func setup(features: Array[StringName]) -> void:
	names = features
	var cells := {}
	for c: Vector2i in world.room.marks:
		var f: StringName = MARKS.get(world.room.marks[c], &"")
		if f != &"":
			if not cells.has(f):
				cells[f] = [] as Array[Vector2i]
			cells[f].append(c)
	for f: StringName in cells:  # a layout can carry more than its headline feature
		if f not in features:
			_add(f, cells[f])
	for f in features:
		_add(f, cells.get(f, [] as Array[Vector2i]))
	if pits == null and world.room.has_pits:
		_add(&"chasm", [] as Array[Vector2i])


func _add(f: StringName, cells: Array[Vector2i]) -> void:
	var script: Script = FEATURES[f]
	if script == FEATURES[&"chasm"] and pits != null:
		return
	var p: Feature = script.new()
	p.world = world
	p.land = self
	p.name = String(f)
	add_child(p)
	parts.append(p)
	if script == FEATURES[&"chasm"]:
		pits = p
		if cells.is_empty() and f == &"planks":
			cells = pits.call(&"scatter")
	p.setup(cells)


## How dark the room starts out, 0..1.
func darkness() -> float:
	return 0.78 if &"dark" in names and Game.run.kind() != &"boss" else 0.0


func hints() -> Array:
	var out := []
	if world.goal:
		out.append([StringName("goal_" + String(Game.run.objective)), world.goal.hint()])
	for f in names:
		if HINTS.has(f) and Game.run.kind() == &"fight":
			out.append([f, HINTS[f]])
	return out.filter(func(h: Array) -> bool: return String(h[0]) not in Game.meta.hints)


## Makes toys and traps keep up with tougher enemies.
func power() -> float:
	return 1.0 + 0.11 * Game.run.strength()


## Once per depth, in a room without a goal.
func place_idol() -> void:
	if world.goal or not Objective.idol_here(Game.run):
		return
	var at := open_spots(1, 0.0, true)
	if at.is_empty():
		return
	idol = Idol.new()
	idol.setup(world, at[0])
	block(at[0])
	world._actors.add_child(idol)


func block(c: Vector2i) -> void:
	if parts.is_empty():
		var f := Feature.new()
		f.world = world
		f.land = self
		add_child(f)
		parts.append(f)
	parts[0].block(c)


## Free tiles away from the start, the doors and each other. `roomy` ones have clear floor all round.
func open_spots(count: int, gap: float, roomy := false) -> Array[Vector2i]:
	var room := world.room
	var out: Array[Vector2i] = []
	for i in 160:
		if out.size() >= count:
			break
		var c := Vector2i(randi_range(2, room.size.x - 3), randi_range(5, room.size.y - 4))
		var p := room.centre(c)
		if room.value(c) != 0 or room.marks.has(c) or p.distance_to(room.start) < 60.0 or crowded(p):
			continue
		if roomy and Room.DIRS.any(func(d: Vector2i) -> bool: return room.value(c + d) != 0):
			continue
		if out.any(func(o: Vector2i) -> bool: return room.centre(o).distance_to(p) < gap):
			continue
		out.append(c)
	return out


# ------------------------------------------------------------------------ running
func tick(dt: float) -> void:
	for p in parts:
		p.tick(dt)
	for i in range(cargos.size() - 1, -1, -1):
		cargos[i].tick(dt)
		if cargos[i].gone:
			cargos[i].queue_free()
			cargos.remove_at(i)
	if idol:
		idol.tick(dt)


func push_at(pos: Vector2, afloat := false) -> Vector2:
	var out := Vector2.ZERO
	for p in parts:
		out += p.push_at(pos, afloat)
	return out


func pit_at(pos: Vector2) -> bool:
	return world.room.pit_at(pos)


func anchor_hit(anchor: Anchor, from: Vector2, to: Vector2) -> bool:
	if world.goal and world.goal.anchor_hit(anchor, from, to):
		return true
	if anchor.state == Anchor.FLYING:
		for c in cargos:
			if c.can_hook() and Feature.near_segment(c.global_position, from, to) < anchor.size() + c.radius:
				anchor.global_position = c.global_position
				anchor.hook(c)
				return true
		if not anchor.heave:  # a Heave just sets the keg off
			for p in world._props:
				if p.kind == &"keg" and p.can_lift() and Feature.near_segment(p.position, from, to) < anchor.size() + 7.0:
					anchor.global_position = p.position
					anchor.hook(LooseKeg.lift(world, p))
					return true
	for p in parts:
		if p.anchor_hit(anchor, from, to):
			return true
	return false


func slam_at(pos: Vector2, radius: float) -> void:
	for p in parts:
		p.slam_at(pos, radius)
	for c in cargos:
		if not c.gone and c.global_position.distance_to(pos) < radius + 6.0:
			c.jolt()
	if world.goal:
		world.goal.slam_at(pos, radius)


func crowded(pos: Vector2) -> bool:
	for p in parts:
		if p.crowded(pos):
			return true
	return idol != null and idol.position.distance_to(pos) < 26.0


func add_cargo(c: Cargo, at: Vector2) -> void:
	c.world = world
	c.position = at
	world._actors.add_child(c)
	cargos.append(c)


# --------------------------------------------------------------------------- pits
## Whether a pit takes this one. Swimmers and the very heavy stay up.
func catches(e: Enemy) -> bool:
	return not (e.flying or e.boss or e.gone or e.weight >= 50.0 or e.kind == &"siren")


## An enemy has dropped out of sight. The tough climb back out, hurt.
func swallow(e: Enemy) -> void:
	var at := e.global_position
	e.falling = 0.0
	world.fx.bubbles(at, 10)
	if e.elite:
		e.gone = false
		e.sprite.modulate = Color.WHITE
		e.sprite.rotation = 0.0
		e.sprite.position = Vector2.ZERO
		e.knock = Vector2.ZERO
		e.global_position = world.room.nearest_fit(at, minf(e.radius, 8.0))
		e.stun = 1.2
		e.hurt(Hit.new(&"wall", e.max_hp * 0.45))
		return
	var plank := Game.run.stacks(&"pirate") > 0
	if not e.no_drop and Game.run.curse != &"famine":
		e.no_drop = true
		for p in world.drop(&"pearl", at, int((e.pearls + 1) * (1.7 if plank else 1.0) + randf())):
			p.rush = true
	world.fx.text(at, "Overboard", Art.MINT, 10, 0.9)
	world.charge(0.12 if plank else 0.02)
	e.die(Hit.new(&"pit", 0.0))
