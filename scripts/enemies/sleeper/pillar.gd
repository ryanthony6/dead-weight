class_name Pillar
extends Node2D
## A column of the drowned city. Stops the anchor, bullets and the gaze until a hand comes down on it.

const WIDE := 11.0  ## half the width of the shelter it gives

var world: World
var cell: Vector2i
var up := 0.0  ## 0 under the floor, 1 standing
var standing := false
var rubble := false

var _sprite: Sprite2D
var _body: StaticBody2D
var _doomed := false


func setup(w: World, c: Vector2i) -> void:
	world = w
	cell = c
	position = w.room.centre(c)
	_sprite = Art.sprite("pillar_city", 3)
	_sprite.region_enabled = false
	_sprite.offset = Vector2(0, -15)
	_sprite.visible = false
	add_child(_sprite)
	_body = StaticBody2D.new()
	_body.collision_mask = 0
	_body.collision_layer = 0
	var shape := RectangleShape2D.new()
	shape.size = Vector2(16, 14)
	var cs := CollisionShape2D.new()
	cs.shape = shape
	_body.add_child(cs)
	add_child(_body)


## Comes up out of the floor over a second. Whoever stands there is moved aside.
func rise() -> void:
	rubble = false
	_doomed = false
	up = 0.001
	_sprite.visible = true
	_sprite.frame = 0
	world.fx.warn_circle(position, 12.0, 0.5)
	world.fx.bubbles(position, 10)
	Sfx.play(&"box_drag", 0.05, -3.0, 0.7)


## A hand is on its way: show the cracks early.
func doom() -> void:
	_doomed = true
	_sprite.frame = 1


func fall() -> void:
	if not standing:
		return
	standing = false
	rubble = true
	up = 0.0
	world.room._put(cell, 0)
	_body.collision_layer = 0
	_sprite.frame = 2
	world.shake(3.0)
	Sfx.play(&"plank_break", 0.05, 0.0, 0.7)
	world.fx.burst(position + Vector2(0, -12), Art.SILVER, 22, 150.0, {size = 3.0})
	world.fx.burst(position, Color("2b8a83"), 12, 110.0, {size = 3.0})


func tick(dt: float) -> void:
	if up <= 0.0 or standing:
		return
	up = minf(1.0, up + dt * 1.6)
	if up > 0.35 and _body.collision_layer == 0:
		var p := world.player
		if p.global_position.distance_to(position) < 15.0:
			p.shove += (position.direction_to(p.global_position) if p.global_position != position else Vector2.DOWN) * 220.0
		else:
			world.room._put(cell, Room.WALL)
			_body.collision_layer = 1
	if up >= 1.0 and _body.collision_layer == 1:
		standing = true
		world.shake(1.5)
		Sfx.play(&"thunk", 0.05, -3.0, 0.6)
	elif up >= 1.0:
		up = 0.99
	queue_redraw()
	_sprite.scale.y = maxf(0.05, up)
	_sprite.offset.y = -15.0
	_sprite.position = Vector2(sin(up * 60.0), (1.0 - up) * 8.0) if not standing else Vector2.ZERO


func _draw() -> void:
	if up > 0.0:
		draw_set_transform(Vector2(0, 6), 0.0, Vector2(1.0, 0.45))
		draw_circle(Vector2.ZERO, 13.0 * up, Color(Art.INK, 0.45))
