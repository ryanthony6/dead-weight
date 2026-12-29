class_name Pickup
extends Node2D
## Pearls, brass, air bubbles and the reward chest.

const FRAMES := {&"pearl": 4, &"brass": 4, &"air": 4, &"chest": 2}

var world: World
var kind: StringName
var worth := 1
var luck := 0.0  ## chest only
var rush := false  ## fly to the diver from anywhere
var gone := false

var _vel := Vector2.ZERO
var _age := randf() * 0.5
var _wait := 0.35  ## can't be collected while it pops out
var _hop := 0.0
var sprite: Sprite2D


func setup(w: World, k: StringName, at: Vector2) -> void:
	world = w
	kind = k
	# whatever died over a wall must not leave its things inside it
	position = w.room.nearest_fit(at, 4.0) if w.room.solid_at(at) and not w.room.pit_at(at) else at
	sprite = Art.sprite(String(k), FRAMES[k], false, k == &"chest")
	add_child(sprite)
	if k == &"chest":
		_wait = 0.5
		sprite.position.y = -6.0
	else:
		_vel = Vector2.from_angle(randf() * TAU) * randf_range(30.0, 95.0)
		_hop = 1.0


func tick(dt: float) -> void:
	_age += dt
	_wait -= dt
	if kind == &"chest":
		if _wait <= 0.0 and not gone and _reach() < 20.0:
			gone = true
			sprite.frame = 1
			Sfx.play(&"chest")
			world.fx.burst(position + Vector2(0, -8), Art.GOLD, 16, 110.0, {rise = 60.0})
			world.chest_opened.emit(luck)
		return
	sprite.frame = int(_age * 8.0) % 4
	_hop = maxf(0.0, _hop - dt * 2.4)
	sprite.position.y = -4.0 - sin(_hop * PI) * 10.0
	var pull := 38.0
	if Game.run.stacks(&"magpie") and kind != &"air":
		pull = 400.0
	if kind == &"air" and ((Game.run.hp >= Game.run.max_hp and Game.run.shield > 0) or Game.run.weakness == &"bleeding"):
		pull = 0.0
	if world.room.pit_at(position):  # the floor went from under it
		rush = true
	elif kind != &"chest":
		var tow := world.terrain.push_at(position) * dt
		if not world.room.solid_at(position + tow):
			position += tow
	if _wait <= 0.0 and (rush or _reach() < pull):
		_vel = _vel.move_toward(position.direction_to(world.player.global_position) * 330.0, 1500.0 * dt)
	else:
		_vel = _vel.move_toward(Vector2.ZERO, 220.0 * dt)
	var next := position + _vel * dt
	if not rush and world.room.solid_at(next):
		_vel = -_vel * 0.5
	else:
		position = next
	if _wait <= 0.0 and _reach() < 11.0 and world.player.state != Player.DEAD:
		_collect()


func _reach() -> float:
	return position.distance_to(world.player.global_position)


func _collect() -> void:
	var run := Game.run
	match kind:
		&"pearl":
			run.pearls += worth
			Sfx.play(&"pearl", 0.12, -4.0)
		&"brass":
			run.brass += worth
			Sfx.play(&"brass")
		&"air" when run.weakness == &"bleeding":
			return
		&"air":
			if run.hp < run.max_hp:
				run.hp += 1
				world.fx.text(position + Vector2(0, -14), "+1 air", Art.MINT)
			elif run.shield < 1:
				run.shield += 1
				world.fx.text(position + Vector2(0, -14), "Shield", Art.SKY)
			else:
				return
			Sfx.play(&"air")
			world.fx.bubbles(position, 8)
	world.fx.burst(position, {&"pearl": Art.CREAM, &"brass": Art.GOLD, &"air": Art.MINT}[kind], 5, 60.0)
	gone = true


func _draw() -> void:
	draw_set_transform(Vector2(0, 2), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 11.0 if kind == &"chest" else 4.0, Color(Art.INK, 0.35))
