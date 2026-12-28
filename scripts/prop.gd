class_name Prop
extends StaticBody2D
## A crate that breaks or a powder keg that goes off. Fills one tile of the room.

const FUSE := 0.45

var world: World
var kind: StringName
var cell: Vector2i
var sprite: Sprite2D
var gone := false
var _fuse := -1.0
var _slide := Vector2i.ZERO
var _slide_left := 0.0


func setup(w: World, k: StringName, c: Vector2i) -> void:
	world = w
	kind = k
	cell = c
	position = w.room.centre(c)
	collision_layer = 1
	collision_mask = 0
	var shape := RectangleShape2D.new()
	shape.size = Vector2(15, 14)
	var cs := CollisionShape2D.new()
	cs.shape = shape
	add_child(cs)
	sprite = Art.sprite(String(k), 2 if k == &"keg" else 1, true)
	sprite.position = Vector2(0, -4)
	add_child(sprite)
	w.room.set_prop(c, true)


func smash() -> void:
	if gone:
		return
	if kind == &"keg":
		if _fuse < 0.0:
			_fuse = FUSE
			sprite.frame = 1
			world.fx.warn_circle(position, 54.0, FUSE)
			Sfx.play(&"inflate", 0.05, -4.0, 1.5)
		return
	_remove()
	Sfx.play(&"crate")
	world.fx.burst(position, Art.WOOD, 10, 110.0, {size = 3.0})
	world.fx.burst(position, Color("ad8c63"), 6, 90.0)
	if randf() < 0.4:
		world.drop(&"pearl", position, randi_range(1, 2))


## The deck has tipped: skids a tile that way if there is room.
func skid(dir: Vector2i) -> void:
	if gone or _slide_left > 0.0 or world.room.value(cell + dir) != 0:
		return
	if world.room.cell(world.player.global_position) == cell + dir and world.player.anchor.holding():
		return
	world.room.set_prop(cell, false)
	cell += dir
	world.room.set_prop(cell, true)
	_slide = dir
	_slide_left = float(Room.T)


func _skid(dt: float) -> void:
	_slide_left = maxf(0.0, _slide_left - 78.0 * dt)
	position = world.room.centre(cell) - Vector2(_slide) * _slide_left
	for e in world.enemies_near(position, 8.0):
		if not e.flying and not e.boss and e.weight < 50.0:
			e.hurt(Hit.new(&"blast", 9.0 * world.terrain.power(), Vector2(_slide), 150.0, position))
			if kind == &"crate":
				smash()
				return


func tick(dt: float) -> void:
	if _slide_left > 0.0 and not gone:
		_skid(dt)
	if _fuse < 0.0 or gone:
		return
	_fuse -= dt
	(sprite.material as ShaderMaterial).set_shader_parameter("flash", 0.7 if int(_fuse * 24.0) % 2 else 0.0)
	if _fuse <= 0.0:
		_remove()
		Sfx.play(&"keg")
		world.explode(position, 54.0, 40.0, true, "a powder keg")


func can_lift() -> bool:
	return not gone and _fuse < 0.0 and _slide_left <= 0.0


## Off the floor and onto the hook.
func lift() -> void:
	_remove()


func _remove() -> void:
	gone = true
	visible = false
	world.room.set_prop(cell, false)
