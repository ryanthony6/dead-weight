class_name WarmLight
extends Feature
## The Lantern's light grown into a wide circle that glides over the floor. For once it is the only safe
## place: whatever stands outside is bitten, and eyes and teeth show in the dark before each bite.

const JAWS := 35.0
const TELL := 0.75  ## seconds the eyes show before the jaws
const CELL := Vector2(128, 96)
const FORE := Vector2(21, 1)  ## from the middle of the drawn fish to its mouth, facing right


class Snap:
	var at := Vector2.ZERO
	var wait := TELL
	var edge := false  ## round the light, not after the diver
	var shut := 0.0  ## seconds the closed jaws still show
	var mark: Fx.Mark


var source := ""
var on := false
var biting := false
var middle := Vector2.ZERO
var r := 0.0
var full := 60.0
var heading := Vector2.RIGHT
var pace := 1.0  ## seconds between bites round the edge
var list: Array[Snap] = []
var _next := 0.0
var _out := 0.0  ## how long the diver has been in the dark
var _age := 0.0
var _floor := Node2D.new()
var _dark := Node2D.new()
var _lamp: PointLight2D


static func install(w: World, title: String) -> WarmLight:
	var s := WarmLight.new()
	s.world = w
	s.land = w.terrain
	s.source = title
	w.terrain.add_child(s)
	w.terrain.parts.append(s)
	s._floor.material = Art.unlit(true)
	s._floor.draw.connect(s._draw_floor)
	w.fx.floor_layer.add_child(s._floor)
	s._dark.material = Art.unlit()
	s._dark.z_index = 1
	s._dark.draw.connect(s._draw_dark)
	w._actors.add_child(s._dark)
	s._lamp = w._add_light(s, Color("ffd98a"), 0.0, 1.5)
	return s


func open(at: Vector2, size: float, every: float) -> void:
	on = true
	biting = false
	middle = at
	full = size
	pace = every
	r = 0.0
	_out = 0.0
	list.clear()


## Out of the way of the walls, and now the dark may bite.
func let_bite() -> void:
	biting = true
	_next = 0.0


## The bites stop, the light stays a little.
func calm() -> void:
	biting = false
	_forget()


func shut() -> void:
	on = false
	biting = false
	r = 0.0
	_forget()
	_lamp.energy = 0.0
	_floor.queue_redraw()
	_dark.queue_redraw()


func remove() -> void:
	shut()
	world.terrain.parts.erase(self)
	_floor.queue_free()
	_dark.queue_free()
	queue_free()


func _forget() -> void:
	for s in list:
		if s.mark:
			world.fx.cancel(s.mark)
	list.clear()


func covers(at: Vector2) -> bool:
	return on and at.distance_to(middle) < r + 3.0


func tick(dt: float) -> void:
	if not on:
		return
	_age += dt
	r = move_toward(r, full, full * 1.6 * dt)
	_lamp.position = middle
	_lamp.energy = 1.1 * r / full
	if biting:
		_hunt(dt)
	for s: Snap in list.duplicate():
		if s.shut > 0.0:
			s.shut -= dt
			if s.shut <= 0.0:
				list.erase(s)
			continue
		if s.edge and s.at.distance_to(middle) < full + JAWS * 0.4:  # the light turned that way; it backs off
			world.fx.cancel(s.mark)
			list.erase(s)
			continue
		s.wait -= dt
		if s.wait <= 0.0:
			_bite(s)
	_floor.queue_redraw()
	_dark.queue_redraw()


func _hunt(dt: float) -> void:
	var p := world.player.global_position
	_out = maxf(0.0, _out - dt) if covers(p) else _out + dt
	if _out > 0.3:
		_out = -0.5
		_snap_at(p)
	_next -= dt
	if _next > 0.0:
		return
	_next = pace
	for i in 6:  # round the edge, never where the light is going
		var dir := Vector2.from_angle(randf() * TAU)
		var at := middle + heading * 34.0 + dir * (full + JAWS + 6.0)
		if dir.dot(heading) < 0.2 and world.room.rect.grow(-8.0).has_point(at):
			_snap_at(at)
			list[-1].edge = true
			return


## The jaws at the edge that can be struck right now.
func face() -> Snap:
	for s in list:
		if s.edge and (s.shut > 0.0 or s.wait < TELL - 0.1):
			return s
	return null


func _snap_at(at: Vector2) -> void:
	var s := Snap.new()
	s.at = at
	s.mark = world.fx.warn_circle(at, JAWS, TELL)
	list.append(s)
	Sfx.play(&"clam_open", 0.1, -9.0, 0.7)


func _bite(s: Snap) -> void:
	s.shut = 0.4
	Sfx.play(&"jaws", 0.08, -5.0)
	world.shake(1.5)
	world.fx.ring(s.at, JAWS + 4.0, Art.CREAM, 0.2, 3.0)
	world.smash_props(s.at, JAWS)
	if not covers(world.player.global_position):
		world.hurt_player_circle(s.at, JAWS - 2.0, source)


# --------------------------------------------------------------------- drawing
func _draw_floor() -> void:
	if not on:
		return
	var beat := 0.5 + 0.5 * sin(_age * 4.0)
	_floor.draw_circle(middle, r, Color(Art.GOLD, 0.16))
	_floor.draw_circle(middle, r * 0.72, Color(Art.GOLD, 0.09))
	_floor.draw_circle(middle, r * 0.4, Color(Art.CREAM, 0.07))
	_floor.draw_arc(middle, r, 0.0, TAU, 56, Color(Art.GOLD, 0.7 + 0.3 * beat), 2.0)
	if biting:  # which way it is going
		for i in 3:
			var k := fposmod(_age * 1.2 + i / 3.0, 1.0)
			var at := middle + heading * r * (0.45 + 0.5 * k)
			var side := heading.orthogonal() * 5.0
			for s: Vector2 in [side, -side]:
				_floor.draw_line(at, at - heading * 5.0 + s, Color(Art.GOLD, 0.8 * sin(k * PI)), 1.5)


func _draw_dark() -> void:
	var sheet := Art.tex("lantern")
	for s in list:
		var way := 1.0 if middle.x > s.at.x else -1.0
		var frame := 5 if s.shut > 0.0 else 8
		var seen := minf(1.0, (TELL - s.wait) * 5.0) if s.shut <= 0.0 else minf(1.0, s.shut / 0.26)
		_dark.draw_set_transform(s.at, 0.0, Vector2(way, 1.0))
		_dark.draw_texture_rect_region(sheet, Rect2(-CELL / 2.0 - FORE, CELL), Rect2(CELL.x * frame, 0, CELL.x, CELL.y), Color(1, 1, 1, seen))
	_dark.draw_set_transform(Vector2.ZERO)
