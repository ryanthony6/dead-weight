extends Feature
## The ship rolls. It creaks and the lamps swing, then everything loose slides to one side.

const EVERY := 9.0
const WARN := 1.2
const LEAN := 2.5
const PULL := 52.0

var dir := Vector2.RIGHT
var amount := 0.0  ## 0..1, how far over it is
var _left := 5.0
var _phase := 0  ## 0 level, 1 creaking, 2 leaning
var _swing := 0.0
var _dust: Array[Vector2] = []


func tick(dt: float) -> void:
	_left -= dt
	match _phase:
		0:
			if _left <= 0.0:
				_phase = 1
				_left = WARN
				dir = -dir if randf() < 0.75 else dir
				Sfx.play(&"creak", 0.0, 2.0)
				world.shake(1.0)
		1:
			if randf() < dt * 30.0:
				var r := world.room.rect
				world.fx.burst(Vector2(randf_range(r.position.x, r.end.x), r.position.y + 4.0), Color(Art.CREAM, 0.5), 1, 14.0, {life = 0.9, rise = -90.0})
			if _left <= 0.0:
				_phase = 2
				_left = LEAN
				Sfx.play(&"deck_roll", 0.0, 1.0)
				world.shake(2.0)
		2:
			for p in world._props:
				if amount > 0.6:
					p.skid(Vector2i(dir))
			if _left <= 0.0:
				_phase = 0
				_left = EVERY
	amount = move_toward(amount, 1.0 if _phase == 2 else 0.0, dt * 2.6)
	var want := 0.0
	if _phase == 1:
		want = sin(_left * 13.0) * 0.28 - dir.x * 0.25 * (1.0 - _left / WARN)
	elif amount > 0.0:
		want = -dir.x * 0.75 * amount
	_swing = lerpf(_swing, want, 1.0 - exp(-9.0 * dt))
	for l in world._lamps:
		(l.get_parent() as Node2D).rotation = _swing
	world._tilt = dir * 9.0 * amount
	if amount > 0.05 or _phase == 1:
		_blow(dt)
		queue_redraw()
	elif not _dust.is_empty():
		_dust.clear()
		queue_redraw()


func push_at(_pos: Vector2, afloat: bool) -> Vector2:
	return Vector2.ZERO if afloat else dir * PULL * amount


## Streaks across the boards, so you can see which way it is going.
func _blow(dt: float) -> void:
	var r := world.room.rect
	while _dust.size() < 46:
		_dust.append(Vector2(randf_range(r.position.x, r.end.x), randf_range(r.position.y, r.end.y)))
	for i in _dust.size():
		_dust[i] += dir * (60.0 + float(i % 7) * 22.0) * maxf(amount, 0.12) * dt
		if not r.has_point(_dust[i]):
			_dust[i] = Vector2(r.position.x if dir.x > 0.0 else r.end.x - 1.0, randf_range(r.position.y, r.end.y))


func _draw() -> void:
	for i in _dust.size():
		if not world.room.solid_at(_dust[i]):
			var long := (4.0 + float(i % 5) * 3.0) * maxf(amount, 0.25)
			draw_rect(Rect2(_dust[i].round() - Vector2(long if dir.x > 0.0 else 0.0, 0.0), Vector2(long, 1)), Color(Art.CREAM, 0.1 + 0.3 * amount))
