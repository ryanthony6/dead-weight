class_name Masts
extends Feature
## The two masts by the side walls. Once the Shipworm has eaten through one, it comes down across the
## room along the lane it is marked with, on whoever is there: the diver, or the worm.

const TELL := 2.3  ## seconds from the first creak to the floor
const HALF := 13.0  ## half the width of the lane
const LONG := 262.0
const TOPPLE := 0.42  ## seconds of actual falling

enum { SOUND, EATEN, FALLING, DOWN, STUMP }


class Mast:
	var foot := Vector2.ZERO
	var way := 1.0  ## 1 falls to the right
	var state: int = SOUND
	var left := 0.0
	var trunk: Sprite2D
	var log: Sprite2D


signal landed(mast: Mast)

var source := ""
var list: Array[Mast] = []
var _floor := Node2D.new()
var _age := 0.0


## One stands on every pair of solid tiles that sticks out of a side wall.
static func install(w: World, title: String) -> Masts:
	var f := Masts.new()
	f.world = w
	f.land = w.terrain
	f.source = title
	w.terrain.add_child(f)
	w.terrain.parts.append(f)
	f._floor.draw.connect(f._draw_lane)
	w.fx.floor_layer.add_child(f._floor)
	var r := w.room.rect
	for y in range(int(r.position.y) + 8, int(r.end.y), Room.T):
		for side: float in [1.0, -1.0]:
			var x := r.position.x + 16.0 if side > 0.0 else r.end.x - 16.0
			if not w.room.wall_at(Vector2(x, y)):
				continue
			var m := Mast.new()
			m.foot = Vector2(x, y + 7.0)
			m.way = side
			m.trunk = Art.sprite("mast", 3)
			m.trunk.position = m.foot
			m.trunk.offset = Vector2(0, -50)
			w._actors.add_child(m.trunk)
			m.log = Art.sprite("mast_down")
			m.log.position = m.foot
			m.log.scale.x = side
			m.log.offset = Vector2(136, 0)
			m.log.visible = false
			m.log.z_index = 1  # over whatever it falls on
			w._actors.add_child(m.log)
			f.list.append(m)
	return f


## The standing one whose lane is nearest to `y`, or null.
func pick(y: float) -> Mast:
	var best: Mast = null
	for m in list:
		if m.state == SOUND and (best == null or absf(m.foot.y - y) < absf(best.foot.y - y)):
			best = m
	return best


func gnaw(m: Mast) -> void:
	m.state = EATEN
	m.trunk.frame = 1


func fell(m: Mast) -> void:
	m.state = FALLING
	m.left = TELL
	Sfx.play(&"deck_roll", 0.0, 0.0, 0.8)


func falling() -> Mast:
	for m in list:
		if m.state == FALLING:
			return m
	return null


func tip(m: Mast) -> Vector2:
	return m.foot + Vector2(m.way * LONG, 0)


## None that is on its way comes down any more.
func call_off() -> void:
	for m in list:
		if m.state in [EATEN, FALLING]:
			_break(m)


func tick(dt: float) -> void:
	_age += dt
	for m in list:
		match m.state:
			EATEN:
				m.trunk.position.x = m.foot.x + sin(_age * 50.0)
			FALLING:
				_fall(m, dt)
			DOWN:
				m.left -= dt
				if m.left <= 0.0:
					_break(m)
	_floor.queue_redraw()


func _fall(m: Mast, dt: float) -> void:
	m.left -= dt
	if m.left > TOPPLE:
		m.trunk.position.x = m.foot.x + sin(_age * 34.0) * 1.5
		m.trunk.rotation = m.way * 0.07 * (1.0 - m.left / TELL)
		if randf() < dt * 16.0:
			world.fx.burst(m.foot + Vector2(0, -14), Art.WOOD, 2, 70.0)
		return
	m.trunk.frame = 2
	m.trunk.position = m.foot
	m.trunk.rotation = 0.0
	m.log.visible = true
	var k := clampf(1.0 - m.left / TOPPLE, 0.0, 1.0)
	m.log.rotation = -PI / 2.0 * m.way * (1.0 - k * k)
	m.log.position = m.foot + Vector2(0, -12.0 * (1.0 - k))
	if m.left > 0.0:
		return
	m.state = DOWN
	m.left = 0.7
	world.shake(7.0)
	Sfx.play(&"boss_slam", 0.0, 0.0, 0.8)
	Sfx.play(&"plank_break", 0.0, 0.0, 0.7)
	for i in 14:
		world.fx.burst(m.foot.lerp(tip(m), i / 13.0), Art.WOOD if i % 2 else Art.CREAM, 5, 130.0)
	world.hurt_player_segment(m.foot, tip(m), HALF - 2.0, source)
	landed.emit(m)


func _break(m: Mast) -> void:
	if m.log.visible:
		for i in 16:
			world.fx.burst(m.foot.lerp(tip(m), i / 15.0), Art.WOOD, 4, 90.0, {size = 3.0})
		Sfx.play(&"crate")
	m.state = STUMP
	m.log.visible = false
	m.trunk.frame = 2
	m.trunk.position = m.foot
	m.trunk.rotation = 0.0


func _draw_lane() -> void:
	for m in list:
		if m.state != FALLING:
			continue
		var k := 1.0 - m.left / TELL
		var far := tip(m)
		_floor.draw_line(m.foot, far, Color(Art.RED, 0.16), HALF * 2.0)
		_floor.draw_line(m.foot, m.foot.lerp(far, k), Color(Art.RED, 0.26), HALF * 2.0)
		for sd: float in [-HALF, HALF]:
			_floor.draw_line(m.foot + Vector2(0, sd), far + Vector2(0, sd), Color(Art.RED, 0.85), 1.0)
		for i in 9:  # which way it goes
			var x := fposmod(_age * 60.0 + i * LONG / 9.0, LONG)
			var at := m.foot + Vector2(m.way * x, 0)
			_floor.draw_polyline(PackedVector2Array([at + Vector2(-m.way * 5.0, -6), at, at + Vector2(-m.way * 5.0, 6)]), Color(Art.CORAL, 0.7), 1.0)


# ------------------------------------------------------------------- for the bot
func peril(at: Vector2) -> float:
	var m := falling()
	if m and m.left < 1.0 and near_segment(at, m.foot, tip(m)) < HALF + 8.0:
		return 1.8
	return 0.0
