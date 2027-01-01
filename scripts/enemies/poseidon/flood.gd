class_name KingsFlood
extends Feature
## The last phase: the hall under water, and the water going round. Before it turns the other way it stops for a
## moment. A planted anchor holds against it, and it never carries anyone over the edge.

const PULL := 46.0
const TURN := 1.1  ## from the warning until it runs the other way
const STOPS := 0.55  ## as long as the sound says

var level := 0.0  ## 0 dry, 1 flooded
var target := 0.0
var spin := 1.0
var wave: TidalWave
var pools: Whirlpools
var _turning := 0.0
var _age := 0.0
var _slip := 0.0
var _specks: Array[Vector2] = []  ## angle, share of the way out


static func install(w: World, by: Array) -> KingsFlood:
	var f := KingsFlood.new()
	f.world = w
	f.land = w.terrain
	f.wave = by[0]
	f.pools = by[1]
	f.material = Art.unlit()
	w.terrain.add_child(f)
	w.terrain.parts.append(f)
	for i in 70:
		f._specks.append(Vector2(randf() * TAU, randf_range(0.2, 1.0)))
	return f


func turn() -> void:
	if level > 0.5 and _turning <= 0.0:
		_turning = TURN
		Sfx.play(&"current_turn", 0.0)


func turning() -> bool:
	return _turning > 0.0


## How hard it runs right now, with its direction.
func power() -> float:
	if _turning <= 0.0:
		return spin * level
	var t := TURN - _turning
	if t < STOPS:
		return spin * level * (1.0 - t / STOPS)
	return -spin * level * clampf((t - STOPS) / (TURN - STOPS), 0.0, 1.0)


func tick(dt: float) -> void:
	_age += dt
	level = move_toward(level, target, dt / 2.4)
	if _turning > 0.0:
		_turning -= dt
		if _turning <= 0.0:
			spin = -spin
	if level > 0.0:
		_slip += power() * dt
		for i in _specks.size():
			_specks[i].x += power() * dt * (0.3 + 0.25 * float(i % 4))
		queue_redraw()


func _round(pos: Vector2) -> Vector2:
	var out := pos - world.room.rect.get_center()
	if out.length() < 1.0:
		return Vector2.ZERO
	return out.normalized().orthogonal() * -PULL * power() * smoothstep(16.0, 80.0, out.length())


## Terrain adds up what all its parts say, so this one also takes back what the wave and the whirlpools would do at the edge.
func push_at(pos: Vector2, afloat: bool) -> Vector2:
	if level <= 0.0 or afloat:
		return Vector2.ZERO
	var mine := _round(pos)
	var all := mine + wave.push_at(pos, afloat) + pools.push_at(pos, afloat)
	if all != Vector2.ZERO:
		var way := all.normalized()
		for reach: float in [8.0, 16.0, 24.0]:
			if world.room.pit_at(pos + way * reach):
				return mine - all
	return mine


func _draw() -> void:
	if level <= 0.0:
		return
	var r := world.room.rect
	draw_rect(r, Color(0.05, 0.25, 0.45, 0.24 * level))
	var mid := r.get_center()
	var tone := Color(Art.MINT, 0.8 * level)
	if _turning > 0.0 and int(_age * 12.0) % 2:
		tone = Color(Art.CORAL, 0.9)
	for i in _specks.size():
		var s := _specks[i]
		var reach := r.size * 0.5 * s.y
		var at := mid + Vector2.from_angle(s.x) * reach
		var way := (at - mid).normalized().orthogonal() * -signf(power())
		var long := 4.0 + absf(power()) * (6.0 + float(i % 4) * 3.0)
		draw_line(at.round(), (at - way * long).round(), Color(Art.MINT, 0.5 * level), 1.0)
	for i in 10:  # arrows on the floor, so which way it runs can be read at a glance
		var a := i * TAU / 10.0 + _slip * 0.35
		var at := mid + Vector2.from_angle(a) * r.size * 0.36
		var way := (at - mid).normalized().orthogonal() * -(signf(power()) if power() != 0.0 else spin)
		var side := way.orthogonal()
		for edge: float in [2.0, 0.0]:
			draw_colored_polygon(PackedVector2Array([at - side * (7.0 + edge) - way * edge, at + way * (9.0 + edge * 1.5), at + side * (7.0 + edge) - way * edge, at + way * (2.0 - edge)]),
				Color(Art.INK if edge > 0.0 else tone, tone.a * (0.3 + 0.7 * absf(power()))))
