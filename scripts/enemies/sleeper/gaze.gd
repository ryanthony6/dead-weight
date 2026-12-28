class_name Gaze
extends Node2D
## The Sleeper looks across the room. Standing behind a pillar is safe, everything else isn't.
## While the eyes light up, the sheltered ground is marked; then the beam goes over it.

const HALF := 0.17  ## half the width of the beam, radians
const FROM := 0.05  ## first and last angle, just outside the floor
const TO := PI - 0.05
const FAR := 420.0

enum { OFF, WIND, SWEEP }

var world: World
var pillars: Array[Pillar] = []
var eye := Vector2.ZERO
var state: int = OFF
var angle := 0.0
var seen := false  ## it has caught the diver on this pass

var _left := 0.0
var _span := 1.0
var _sweep_time := 2.0
var _way := 1.0
var _again := 0
var _age := 0.0
var _title := ""
var _heard := false
var _shade := Node2D.new()  ## the safe ground, drawn on the floor


func setup(w: World, title: String) -> void:
	world = w
	_title = title
	material = Art.unlit(true)
	_shade.material = Art.unlit()
	_shade.draw.connect(_draw_shade)
	w.fx.floor_layer.add_child(_shade)


## `wind` seconds of warning, then `sweep` seconds from one side to the other, `times` over.
func look(wind: float, sweep: float, times := 1) -> void:
	_sweep_time = sweep
	_again = times - 1
	_way = 1.0 if world.player.global_position.x < eye.x else -1.0  # starts on the far side
	_enter(WIND, wind)
	angle = _first()
	_heard = false


func stop() -> void:
	state = OFF


func busy() -> bool:
	return state != OFF


## Seconds until the beam first moves, for the bot.
func warning_left() -> float:
	return _left if state == WIND else 0.0


func _first() -> float:
	return FROM if _way > 0.0 else TO


func _enter(next: int, seconds: float) -> void:
	state = next
	_left = seconds
	_span = seconds


func tick(dt: float) -> void:
	_age += dt
	if state != OFF:
		_left -= dt
		match state:
			WIND:
				var speed := 2.0 / _sweep_time
				if not _heard and _left <= 0.6 / speed:  # the sound gathers for 0.6 s, then sweeps for 2
					_heard = true
					Sfx.play(&"gaze", 0.0, 0.0, speed)
				if _left <= 0.0:
					_enter(SWEEP, _sweep_time)
					seen = false
			SWEEP:
				var k := clampf(1.0 - _left / _span, 0.0, 1.0)
				angle = lerpf(FROM, TO, k if _way > 0.0 else 1.0 - k)
				_scorch()
				if caught(world.player.global_position) and world.player.take_hit(eye, _title):
					seen = true
				if _left <= 0.0:
					if _again > 0:
						_again -= 1
						_way = -_way
						_enter(WIND, 0.7)
						_heard = false
					else:
						state = OFF
	queue_redraw()
	_shade.queue_redraw()


func caught(at: Vector2) -> bool:
	return state == SWEEP and absf(angle_difference(angle, eye.angle_to_point(at))) < HALF and not sheltered(at)


## Whether a pillar stands between the eyes and this spot.
func sheltered(at: Vector2) -> bool:
	for p in pillars:
		if p.standing and p.position.distance_to(at) > 4.0:
			var near := Geometry2D.get_closest_point_to_segment(p.position, eye, at)
			if near.distance_to(p.position) < Pillar.WIDE and eye.distance_to(at) > eye.distance_to(p.position):
				return true
	return false


## The closest place to stand behind a pillar, or INF.
func shelter(near: Vector2) -> Vector2:
	var best := Vector2.INF
	for p in pillars:
		if not p.standing:
			continue
		for reach: float in [16.0, 24.0]:
			var at := p.position + eye.direction_to(p.position) * reach
			if world.room.fits(at, 5.0) and at.distance_to(near) < best.distance_to(near):
				best = at
	return best


func _scorch() -> void:
	var dir := Vector2.from_angle(angle)
	var at := eye + dir * randf_range(40.0, 260.0)
	if world.room.rect.has_point(at) and not world.room.solid_at(at) and not sheltered(at):
		world.fx.burst(at, Rift.TONES[0], 2, 60.0, {rise = 60.0})


# ---------------------------------------------------------------------- drawing
func _reach(dir: Vector2) -> float:
	var far := FAR
	for p in pillars:
		if not p.standing:
			continue
		var to := p.position - eye
		var along := to.dot(dir)
		var off := absf(to.cross(dir))
		if along > 0.0 and off < Pillar.WIDE:
			far = minf(far, along - sqrt(Pillar.WIDE * Pillar.WIDE - off * off) + 4.0)
	return far


func _draw() -> void:
	if state == WIND:
		var k := 1.0 - _left / _span
		var edge := Vector2.from_angle(_first())
		draw_line(eye, eye + edge * _reach(edge), Color(Rift.TONES[0], 0.25 + 0.5 * k), 1.0 + 2.0 * k)
		return
	if state != SWEEP:
		return
	for part: Vector2 in [Vector2(1.0, 0.16), Vector2(0.7, 0.16), Vector2(0.35, 0.22)]:  # share of the width, brightness
		var pts := PackedVector2Array([eye])
		for i in 19:
			var dir := Vector2.from_angle(angle + lerpf(-HALF, HALF, i / 18.0) * part.x)
			pts.append(eye + dir * _reach(dir))
		var tone := Rift.TONES[0].lerp(Color("fdeea0"), 1.0 - part.x)
		for from: Vector2 in SleeperLook.EYES:  # both eyes look at the same place
			var root := eye + Vector2(from.x, 0)
			for i in range(1, pts.size() - 1):
				draw_colored_polygon(PackedVector2Array([root, pts[i], pts[i + 1]]), Color(tone, part.y * 0.6))


func _draw_shade() -> void:
	if state == OFF:
		return
	var shown := clampf(3.0 * (1.0 - _left / _span), 0.0, 1.0) if state == WIND else 1.0
	for p in pillars:
		if not p.standing:
			continue
		var out := eye.direction_to(p.position)
		var side := out.orthogonal() * (Pillar.WIDE - 1.0)
		var a := p.position + side
		var b := p.position - side
		var far_a := a + eye.direction_to(a) * 260.0
		var far_b := b + eye.direction_to(b) * 260.0
		var area := Rect2(world.room.rect)
		var shape := Geometry2D.intersect_polygons(PackedVector2Array([a, far_a, far_b, b]),
			PackedVector2Array([area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)]))
		for poly in shape:
			_shade.draw_colored_polygon(poly, Color(0.05, 0.16, 0.24, 0.55 * shown))
			poly.append(poly[0])
			_shade.draw_polyline(poly, Color(Art.MINT, (0.45 + 0.25 * sin(_age * 8.0)) * shown), 1.0)
