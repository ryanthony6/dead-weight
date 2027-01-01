class_name AtlasColumns
extends Feature
## Three bronze columns under the dome, each beside the weight plate that works it. Rest the anchor on a plate and its column
## comes up and takes a share of the load. It stays up for a while after the anchor has gone. When all three stand, he can let go.

signal rose(standing: int)
signal pushes  ## one has begun to come up

const RAISE := 1.4  ## seconds the anchor has to lie there
const STANDS := [13.0, 12.0, 12.0]  ## and how long the column then holds by itself, per phase
const REST := 7.0  ## after all three have been used, and in the last phase after every use
const LATE := 4.0  ## the ring turns red for the last of it
const TALL := 84.0
const PLACES := [[Vector2(-128, 112), Vector2(-152, 72)], [Vector2(128, 112), Vector2(152, 72)], [Vector2(0, 160), Vector2(56, 168)]]  ## plate, column, from the middle of the north edge

enum { DOWN, UP, SPENT }


class Column:
	var plate: WeightPlate
	var at: Vector2
	var cell: Vector2i
	var state := DOWN
	var up := 0.0
	var left := 0.0
	var cracked := false
	var solid := false
	var sprite: Sprite2D
	var body: StaticBody2D


var list: Array[Column] = []
var phase := 1
var working := true  ## off while he is down or the dome is falling: the plates do nothing then
var _over := Node2D.new()  ## rings, over everyone's feet
var _age := 0.0


static func install(w: World, top: Vector2) -> AtlasColumns:
	var f := AtlasColumns.new()
	f.world = w
	f.land = w.terrain
	w.terrain.add_child(f)
	w.terrain.parts.append(f)
	for place: Array in PLACES:
		var c := Column.new()
		c.plate = WeightPlate.put(w, top + place[0])
		c.at = top + place[1]
		c.cell = w.room.cell(c.at)
		c.sprite = Art.sprite("atlas_pillar", 3)
		c.sprite.region_enabled = true
		c.sprite.hframes = 1
		c.sprite.centered = false
		c.sprite.position = c.at + Vector2(-16, 10)
		c.sprite.visible = false
		w._actors.add_child(c.sprite)
		c.body = StaticBody2D.new()
		c.body.position = c.at
		c.body.collision_mask = 0
		c.body.collision_layer = 0
		var shape := RectangleShape2D.new()
		shape.size = Vector2(18, 14)
		var cs := CollisionShape2D.new()
		cs.shape = shape
		c.body.add_child(cs)
		f.add_child(c.body)
		f.list.append(c)
	f._over.material = Art.unlit()
	f._over.z_index = 1
	f._over.draw.connect(f._draw_over)
	f.add_child(f._over)
	return f


## How many of them are holding something up.
func standing() -> int:
	var n := 0
	for c in list:
		n += int(c.state == UP)
	return n


## The anchor is busy bringing one up.
func working_on() -> bool:
	return working and list.any(func(c: Column) -> bool: return c.state == DOWN and c.plate.pressed)


## Something solid of ours within `r` of the segment, if it stands.
func met(a: Vector2, b: Vector2, r: float) -> Column:
	for c in list:
		if c.solid and near_segment(c.at, a, b) < r + 8.0:
			return c
	return null


## They all go down again and need a while.
func give_out(crack: bool) -> void:
	for c in list:
		if c.state == UP or crack:
			_spend(c, crack and c.up > 0.4)


## For the end: they come up by themselves, and stay.
func rise_for_good() -> void:
	working = false
	for i in list.size():
		var c := list[i]
		c.plate.tired = false
		c.plate.wanted = false
		c.cracked = false
		world.later(i * 0.3, func() -> void:
			c.state = UP
			Sfx.play(&"pillar_rise", 0.04))


## All three up already, for a room he has been beaten in.
func stand_for_good() -> void:
	working = false
	for c in list:
		c.state = UP
		c.up = 1.0
		_pose(c)


func tick(dt: float) -> void:
	_age += dt
	for c in list:
		match c.state:
			DOWN:
				if c.plate.pressed and working:
					if c.up <= 0.0:
						Sfx.play(&"pillar_rise", 0.04, -2.0, 0.72 / RAISE)
						world.fx.bubbles(c.at, 8)
						pushes.emit()
					c.up = minf(1.0, c.up + dt / RAISE)
					if randf() < dt * 30.0:
						world.fx.burst(c.at + Vector2(randf_range(-12, 12), 4), Art.CREAM, 1, 40.0)
					if c.up >= 1.0:
						_stand(c)
				elif c.up > 0.0:
					c.up = maxf(0.0, c.up - dt * 1.4)
			UP:
				c.up = minf(1.0, c.up + dt * 1.4)
				if not working:
					pass  # nobody is counting
				elif c.plate.pressed:
					c.left = STANDS[phase - 1]
				else:
					c.left -= dt
					if c.left <= 0.0:
						if phase == 3:
							_spend(c, true)
						else:
							c.state = DOWN
							Sfx.play(&"plate_up", 0.05, 0.0, 0.7)
							world.fx.burst(c.at, Art.SILVER, 8, 70.0)
			SPENT:
				c.up = maxf(0.0, c.up - dt * 1.8)
				if not c.plate.pressed and working:
					c.left -= dt
				c.plate.rested = 1.0 - c.left / REST
				if c.left <= 0.0:
					c.state = DOWN
					c.cracked = false
					c.plate.tired = false
		_set_solid(c)
		_pose(c)
	queue_redraw()
	_over.queue_redraw()


func _stand(c: Column) -> void:
	c.state = UP
	c.left = STANDS[phase - 1]
	world.shake(2.5)
	world.charge(0.02)
	world.fx.ring(c.at, 30.0, Art.GOLD, 0.35, 3.0)
	world.fx.burst(c.at + Vector2(0, -TALL), Art.GOLD, 12, 110.0)
	rose.emit(standing())


func _spend(c: Column, crack: bool) -> void:
	c.state = SPENT
	c.cracked = crack
	c.left = REST
	c.plate.tired = true
	if crack:
		Sfx.play(&"pillar_crack", 0.06, -2.0)
		world.shake(2.0)
		world.fx.burst(c.at + Vector2(0, -30), Art.GOLD, 14, 130.0, {size = 3.0})
	else:
		world.fx.burst(c.at, Art.SILVER, 8, 70.0)


## In the way once it is a third of the way out, unless the diver is standing there.
func _set_solid(c: Column) -> void:
	var want := c.up > 0.35
	if want == c.solid:
		return
	var p := world.player
	if want and p.global_position.distance_to(c.at) < 16.0:
		p.shove += (c.at.direction_to(p.global_position) if p.global_position != c.at else Vector2.DOWN) * 220.0
		return
	c.solid = want
	world.room._put(c.cell, Room.WALL if want else 0)
	c.body.collision_layer = 1 if want else 0


func _pose(c: Column) -> void:
	c.sprite.visible = c.up > 0.0
	if not c.sprite.visible:
		return
	var high := roundf(TALL * c.up)
	var frame := 1 if c.cracked else (2 if c.state == UP else 0)
	c.sprite.region_rect = Rect2(frame * 32, 0, 32, high)
	c.sprite.offset = Vector2(sin(_age * 60.0) if c.up < 1.0 else 0.0, -high)
	var hides := _behind(c, world.player.global_position)
	for p in world._pickups:
		hides = hides or _behind(c, p.position)
	c.sprite.modulate.a = move_toward(c.sprite.modulate.a, 0.45 if hides else 1.0, 0.08)


func _behind(c: Column, at: Vector2) -> bool:
	return absf(at.x - c.at.x) < 22.0 and at.y < c.at.y and at.y > c.at.y - TALL


func crowded(pos: Vector2) -> bool:
	return list.any(func(c: Column) -> bool: return c.at.distance_to(pos) < 26.0)


# ------------------------------------------------------------------------ looks
## A lane of stones from the plate to its column, lit while that stands.
func _draw() -> void:
	var t := Art.tex("atlas_socket")
	for c in list:
		var tone: Color = Color("f8c450") if c.state == UP else (Color("7f9cae") if c.state == SPENT else Color("977a4c"))
		var from := c.plate.position
		var way := from.direction_to(c.at)
		for i in range(3, int(from.distance_to(c.at) / 8.0) - 1):
			var p := (from + way * i * 8.0).round()
			draw_rect(Rect2(p - Vector2(3, 3), Vector2(7, 7)), Color("6f8ca0"))
			draw_rect(Rect2(p - Vector2(2, 2), Vector2(5, 5)), tone)
		draw_texture(t, c.at + Vector2(-18, -11))


func _draw_over() -> void:
	for c in list:
		if c.state == DOWN and c.up > 0.0:  # filling up while the anchor lies there
			_over.draw_arc(c.plate.position, 22.0, 0.0, TAU, 32, Color(Art.INK, 0.6), 4.0)
			_over.draw_arc(c.plate.position, 22.0, -PI / 2.0, -PI / 2.0 + TAU * c.up, 32, Art.GOLD, 2.0)
		elif c.state == UP and working:  # running out
			var share := clampf(c.left / STANDS[phase - 1], 0.0, 1.0)
			var tone := Art.GOLD if c.left > LATE or int(_age * 8.0) % 2 else Art.RED
			_over.draw_set_transform(c.at + Vector2(0, 2), 0.0, Vector2(1.0, 0.6))
			_over.draw_arc(Vector2.ZERO, 20.0, 0.0, TAU, 32, Color(Art.INK, 0.7), 5.0)
			_over.draw_arc(Vector2.ZERO, 20.0, -PI / 2.0, -PI / 2.0 + TAU * share, 32, tone, 3.0)
			_over.draw_set_transform(Vector2.ZERO)
