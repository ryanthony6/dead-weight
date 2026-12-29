class_name RollPath
extends Node2D
## The way something round is about to roll, bounces and all, painted on the floor before it sets off.
## The Undertaker and his empty shell both follow one.

const LEAST := 0.14  ## a bounce never runs flatter than this along a wall
const CROSS := 0.42  ## how squarely the chain has to lie across the way, as a sine

var world: World
var points := PackedVector2Array()
var here := Vector2.ZERO
var leg := 0
var fill := 0.0  ## 0..1 while it winds up
var wide := 38.0
var seen := 9  ## how many stretches ahead are painted
var strength := 1.0
var _age := 0.0


## Works the whole way out from the start. `last` is how far it goes after the final bounce.
static func lay(w: World, from: Vector2, dir: Vector2, bounces: int, size: float, last := 900.0) -> RollPath:
	var r := RollPath.new()
	r.world = w
	r.here = from
	r.points.append(from)
	var at := from
	var way := dir.normalized()  # the first stretch goes exactly where it was aimed
	for i in bounces + 1:
		var most := last if i == bounces else 900.0
		var gone := 0.0
		while gone < most and not _blocked(w, at + way * 4.0, size):
			at += way * 4.0
			gone += 4.0
		r.points.append(at)
		if i == bounces:
			break
		var flat := _blocked(w, at + Vector2(way.x * 4.0, 0), size)
		var level := _blocked(w, at + Vector2(0, way.y * 4.0), size)
		if flat or not level:
			way.x = -way.x
		if level or not flat:
			way.y = -way.y
		var to_diver := way.angle_to(at.direction_to(w.player.global_position))
		way = _steep(way.rotated(clampf(to_diver, -0.5, 0.5)))
		if _blocked(w, at + way * 4.0, size):  # bent back into the wall
			way = _steep(at.direction_to(w.room.rect.get_center()))
	w.fx.floor_layer.add_child(r)
	return r


static func _steep(dir: Vector2) -> Vector2:
	var d := dir.normalized()
	if absf(d.x) < LEAST:
		d.x = LEAST * (1.0 if d.x >= 0.0 else -1.0)
	if absf(d.y) < LEAST:
		d.y = LEAST * (1.0 if d.y >= 0.0 else -1.0)
	return d.normalized()


static func _blocked(w: World, at: Vector2, size: float) -> bool:
	for i in 12:
		if w.room.wall_at(at + Vector2.from_angle(i * TAU / 12.0) * size):
			return true
	return false


## True when the diver's tight chain lies across the way of something rolling at `at`.
static func tripped(w: World, at: Vector2, way: Vector2, size: float) -> bool:
	var a := w.player.anchor
	if not a.taut():
		return false
	var hand := w.player.global_position
	if absf(hand.direction_to(a.global_position).cross(way)) < CROSS:
		return false
	return Feature.near_segment(at, hand, a.global_position) < size


func heading() -> Vector2:
	return points[leg].direction_to(points[leg + 1]) if not done() else Vector2.ZERO


func done() -> bool:
	return leg >= points.size() - 1


## Moves on. True on the step where it meets a wall and turns.
func advance(far: float) -> bool:
	var to := points[leg + 1]
	here = here.move_toward(to, far)
	if here.distance_to(to) > 0.1:
		return false
	leg += 1
	return not done()


func finish() -> void:
	queue_free()


func _process(dt: float) -> void:
	_age += dt
	queue_redraw()


func _draw() -> void:
	for i in range(leg, mini(points.size() - 1, leg + seen)):
		var a := here if i == leg else points[i]
		var b := points[i + 1]
		var near := maxf(0.4, 1.0 - 0.3 * (i - leg)) * strength
		draw_line(a, b, Color(Art.RED, 0.17 * near), wide)
		if i == leg:
			draw_line(a, b, Color(Art.RED, 0.24 * strength), wide * fill)
		var side := a.direction_to(b).orthogonal() * wide / 2.0
		for s: float in [-1.0, 1.0]:
			draw_line(a + side * s, b + side * s, Color(Art.RED, 0.55 * near), 1.0)
		var way := a.direction_to(b)
		var x := 10.0 + fmod(_age * 60.0, 34.0)
		while x < a.distance_to(b) - 6.0:  # arrows running the way it will go
			var p := a + way * x
			draw_polyline(PackedVector2Array([p - way * 8.0 + side * 0.55, p, p - way * 8.0 - side * 0.55]), Color(Art.CORAL, 0.6 * near), 2.0)
			x += 34.0


## For the bot: how bad `at` will be within the next `seconds`.
func peril(at: Vector2, pace: float, seconds: float) -> float:
	var far := pace * seconds
	for i in range(leg, points.size() - 1):
		var a := here if i == leg else points[i]
		var b := points[i + 1]
		var long := a.distance_to(b)
		if Feature.near_segment(at, a, a.move_toward(b, far)) < wide / 2.0 + 9.0:
			return 1.8
		far -= long
		if far <= 0.0:
			break
	return 0.0
