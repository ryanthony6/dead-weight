class_name HisWhale
extends Node2D
## The diver's whale while she answers to Poseidon. She circles under the floor in his colours, comes up under the
## diver in marked circles, and leaves the diver's side in plain sight whenever he takes her.

const RADIUS := 52.0
const TELL := 1.25  ## from the first mark until she is out
const FOLLOW := 0.45  ## how much of that the mark still moves with the diver
const TAKING := 1.5

var world: World
var king: Poseidon
var his := false
var _due: Array[float] = []  ## seconds until each breach shows its mark
var _tell := 0.0
var _at := Vector2.ZERO
var _mark: Fx.Mark
var _up: Breach
var _age := 0.0
var _where := Vector2.ZERO  ## her shadow
var _taken := -1.0  ## time into being taken, -1 when nobody is
var _from := Vector2.ZERO
var shadow: Sprite2D
var ghost: Sprite2D


func setup(w: World, k: Poseidon) -> void:
	world = w
	king = k
	material = Art.unlit()
	z_index = 4
	shadow = Art.sprite("whale", 6, false, false)
	shadow.modulate.a = 0.0
	world.fx.floor_layer.add_child(shadow)
	ghost = Art.sprite("whale", 6, false, false)
	ghost.frame = 3
	ghost.visible = false
	add_child(ghost)
	_where = world.room.rect.get_center()


## She rises from beside the diver, goes over to him, and turns his colour on the way.
func take() -> void:
	_taken = 0.0
	_from = world.player.global_position
	Sfx.play(&"whale_taken", 0.0)


func let_her_go() -> void:
	his = false
	calm()


func calm() -> void:
	_due.clear()
	if _tell > 0.0:
		_tell = 0.0
		world.fx.cancel(_mark)


func busy() -> bool:
	return _tell > 0.0 or not _due.is_empty()


func hunt(times: int, gap: float) -> void:
	for i in times:
		_due.append(i * gap)


func tick(dt: float) -> void:
	_age += dt
	if _taken >= 0.0:
		_go_over(dt)
	for i in _due.size():
		_due[i] -= dt
	if his and _tell <= 0.0 and not _due.is_empty() and _due[0] <= 0.0:
		_due.pop_front()
		_tell = TELL
		_at = world.player.global_position
		_mark = world.fx.warn_circle(_at, RADIUS, TELL)
	if _tell > 0.0:
		var was := _tell
		_tell -= dt
		if TELL - _tell < FOLLOW:
			_at = _at.move_toward(world.player.global_position, 150.0 * dt)
			_mark.a = _at
		if was > Breach.IMPACT and _tell <= Breach.IMPACT:
			_up = Breach.new()
			_up.come_for_diver(world, _at, RADIUS, king.title)
	_swim(dt)


func _swim(dt: float) -> void:
	var r := world.room.rect
	var goal := r.get_center() + Vector2(cos(_age * 0.5) * r.size.x * 0.36, sin(_age * 0.8) * r.size.y * 0.3)
	if _tell > 0.0:
		goal = _at
	var before := _where
	_where = _where.lerp(goal, 1.0 - exp(-(5.0 if _tell > 0.0 else 1.2) * dt))
	if absf(_where.x - before.x) > 0.05:
		shadow.flip_h = _where.x < before.x
	shadow.position = _where.round()
	var hunting := _tell > 0.0  # red water means danger; while she only circles she is a dark shape
	shadow.texture = Art.tex("whale_his" if hunting else "whale")
	var a := move_toward(shadow.modulate.a, (1.0 if hunting else 0.55) if his else 0.0, dt * 2.4)
	shadow.modulate = Color(1.0, 1.0, 1.0, a) if hunting else Color(0.16, 0.2, 0.42, a)


func _go_over(dt: float) -> void:
	_taken += dt
	var k := clampf((_taken - 0.35) / (TAKING - 0.35), 0.0, 1.0)
	var to := king.global_position + Vector2(0, -40)
	var at := _from.lerp(to, k * k * (3.0 - 2.0 * k)) + Vector2(0, -34.0 - 30.0 * sin(k * PI))
	ghost.visible = true
	ghost.position = at.round()
	ghost.flip_h = to.x < _from.x
	ghost.modulate.a = minf(1.0, _taken * 3.0) * (1.0 - smoothstep(0.85, 1.0, k))
	if k > 0.45 and not his:
		his = true
		ghost.texture = Art.tex("whale_his")
		world.fx.ring(at, 60.0, Art.CORAL, 0.4, 4.0)
		world.fx.burst(at, Art.CORAL, 30, 180.0)
		world.fx.text(world.player.global_position + Vector2(0, -26), "He has her", Art.CORAL, 10, 1.6)
		king.has_her()
	if randf() < dt * 30.0:
		world.fx.burst(at + Vector2(randf_range(-50, 50), 10), Art.CORAL if his else Art.MINT, 1, 30.0, {life = 0.7})
	if k >= 1.0:
		_taken = -1.0
		ghost.visible = false
		ghost.texture = Art.tex("whale")
		_where = king.global_position


func _exit_tree() -> void:
	if is_instance_valid(shadow):
		shadow.queue_free()
