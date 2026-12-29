class_name Objective
extends Node2D
## A room that asks for something other than killing everyone. One per depth.

const KINDS: Array[StringName] = [&"bells", &"salvage", &"crossing"]

var world: World
var _wait := 2.4  ## until the next reinforcement
var _first := true


# ------------------------------------------------------------------ planning a run
## Which room of each depth has a goal, which goal, and which room holds the idol.
static func _draw_up(run: Game.Run) -> void:
	var kinds := KINDS.duplicate()
	kinds.shuffle()
	for depth in 3:
		var at := randi_range(1, 2 if Game.BOSS_ROOMS[depth].has(3) else 3)
		var rest := [0, 1, 2].filter(func(r: int) -> bool: return r != at and depth + r > 0)
		run.goals.append({room = at, kind = kinds[depth], idol = rest.pick_random()})


static func _goal_at(run: Game.Run, depth: int, room: int) -> StringName:
	if run.goals.is_empty():
		_draw_up(run)
	if depth > 2 or run.goals[depth].room != room:
		return &""
	return run.goals[depth].kind


static func here(run: Game.Run) -> StringName:
	return _goal_at(run, run.depth, run.room)


## The goal of the room behind this one's doors.
static func ahead(run: Game.Run) -> StringName:
	return _goal_at(run, run.depth, run.room + 1) if run.room < 3 else &""


static func idol_here(run: Game.Run) -> bool:
	if Terrain.force.has("idol"):
		return true
	if run.goals.is_empty():
		_draw_up(run)
	return run.depth < run.goals.size() and run.goals[run.depth].idol == run.room


static func make(kind: StringName) -> Objective:
	return load("res://scripts/objectives/%s.gd" % kind).new()


# --------------------------------------------------------------------- for each goal
func setup() -> void:
	pass


func tick(_dt: float) -> void:
	pass


func anchor_hit(_anchor: Anchor, _from: Vector2, _to: Vector2) -> bool:
	return false


func slam_at(_pos: Vector2, _radius: float) -> void:
	pass


## Where the room's reward turns up.
func pay_spot() -> Vector2:
	return world.room.rect.get_center()


func hint() -> String:
	return ""


## For the dev bot: where to go, and what to hit from there.
func bot_goal() -> Vector2:
	return Vector2.INF


## Where to stand for it.
func bot_stand() -> Vector2:
	return bot_goal()


func marks(what: String) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for c: Vector2i in world.room.marks:
		if world.room.marks[c] == what:
			out.append(world.room.centre(c))
	return out


## Keeps them coming, never more than `most` at once.
func reinforce(dt: float, most: int, every: float) -> void:
	var run := Game.run
	if run.curse == &"crew":
		most = ceili(most * 1.5)
	if _first:
		_first = false
		for w: Dictionary in Waves.plan(run)[0]:
			world.spawn(w.kind, world.spawn_spot(w.kind), {elite = w.elite})
		return
	_wait -= dt
	if _wait <= 0.0 and world.enemies.size() + world._rising.size() < most:
		_wait = every
		var kind := Waves.choose(run, {}, 3.0)
		world.spawn(kind, world.spawn_spot(kind))
