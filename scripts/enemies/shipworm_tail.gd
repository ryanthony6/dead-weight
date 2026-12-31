class_name ShipwormTail
extends Enemy
## The other end of the Shipworm. It sweeps an arc in front of its hole; one good blow, and the head comes
## up to see about it.

const REACH := 62.0
const WEDGE := 1.0  ## half the angle it sweeps
const TELL := 0.85

var worm: Shipworm
var sweeps := 2
var left := 0.7  ## until it does the next thing
var winding := false
var aim := Vector2.RIGHT
var swing := 0.0  ## seconds left of a sweep, for looks
var _marks := Node2D.new()


func ready_up() -> void:
	title = "the Shipworm"
	max_hp = 1.0
	radius = 13.0
	weight = 5000.0
	touch = false
	flying = true
	pearls = 0
	collision_mask = 0
	set_sprite("shipworm_tail", 3, Vector2(0, -28))
	_marks.draw.connect(_draw_arc)
	world.fx.floor_layer.add_child(_marks)


func begin(of: Shipworm, times: int) -> void:
	worm = of
	sweeps = times
	squash(-0.3)


func think(dt: float) -> void:
	left -= dt
	swing = maxf(0.0, swing - dt)
	attacking = winding
	sprite.frame = 2 if swing > 0.0 else int(age * (9.0 if winding else 4.0)) % 2
	if swing > 0.0:
		sprite.flip_h = aim.x < 0.0
	_marks.position = global_position
	_marks.queue_redraw()
	if left > 0.0:
		return
	if winding:
		_sweep()
	elif sweeps > 0:
		winding = true
		left = TELL
		aim = to_player().normalized()
		Sfx.play(&"whistle", 0.0, -9.0, 0.6)
	else:
		leave()


func _sweep() -> void:
	winding = false
	sweeps -= 1
	left = 0.75
	swing = 0.3
	squash(-0.15)
	world.shake(2.5)
	Sfx.play(&"tentacle", 0.06)
	for i in 9:
		var dir := aim.rotated(lerpf(-WEDGE, WEDGE, i / 8.0))
		world.fx.streak(global_position + dir * 18.0, global_position + dir * REACH, Color(Art.CREAM, 0.7), 0.16, 4.0)
		world.fx.burst(global_position + dir * REACH * 0.85, Art.WOOD, 3, 100.0)
	if reaches(world.player.global_position):
		world.player.take_hit(global_position, title)


func reaches(at: Vector2, more := 0.0) -> bool:
	var d := at - global_position
	return d.length() < REACH + more and (absf(aim.angle_to(d)) < WEDGE + more * 0.02 or d.length() < 16.0 + more)


func hurt(hit: Hit) -> bool:
	if dead or hit.kind in [&"burn", &"chain", &"bolt"]:
		return false
	_flash = 1.0
	world.fx.burst(global_position + Vector2(0, -20), Art.CREAM, 14, 150.0)
	worm.tail_struck()
	leave()
	return true


func leave() -> void:
	if dead:
		return
	dead = true
	_marks.queue_free()
	world.fx.burst(global_position, Art.WOOD, 10, 90.0)
	world.enemies.erase(self)
	queue_free()


func die(_hit: Hit) -> void:
	leave()


func _move(_motion: Vector2) -> void:
	pass


func _draw() -> void:
	pass


func _draw_arc() -> void:
	if not winding:
		return
	var k := 1.0 - left / TELL
	for r: float in [REACH, REACH * k]:
		if r < 3.0:
			continue
		var pts := PackedVector2Array([Vector2.ZERO])
		for i in 17:
			pts.append(aim.rotated(lerpf(-WEDGE, WEDGE, i / 16.0)) * r)
		_marks.draw_colored_polygon(pts, Color(Art.RED, 0.18))
		if r == REACH:
			pts.append(Vector2.ZERO)
			_marks.draw_polyline(pts, Color(Art.RED, 0.8), 1.0)
