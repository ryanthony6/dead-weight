extends Objective
## Three bells that stay dumb while anyone is up. Put a wave down, then ring all three before the first one dies
## away. Three times, with more of them and less time each round.

const PITCH := [1.0, 1.125, 1.335]
const WINDOW := [12.0, 10.0, 8.5]
const SHOUT := ["Ring the bells", "Again", "Last time"]
const GROW := [1.5, 2.4, 3.4]  ## size of each wave, next to an ordinary one
const LATE := 0.5  ## and of the crowd that comes when the bells were rung too slowly
const CROWD := 8  ## most of them up at once; the rest wait their turn


class Bell:
	var pos: Vector2
	var pitch: float
	var rung := false
	var swing := 0.0
	var sprite: Sprite2D
	var glow: Sprite2D


var bells: Array[Bell] = []
var left := 0.0
var peal := 0
var awake := false  ## the wave is down and the bells can ring
var _due: Array = []  ## of this wave, still to come up
var _until := 1.0  ## a breath before the next wave
var _age := 0.0


func hint() -> String:
	return "Clear the wave, then ring all three before the first goes quiet"


func setup() -> void:
	for at in marks("B"):
		var b := Bell.new()
		b.pos = at
		b.pitch = PITCH[bells.size()]
		b.sprite = Art.sprite("bell", 3, false, false)
		b.sprite.position = at + Vector2(0, 8)
		b.sprite.offset = Vector2(0, -14)
		world._actors.add_child(b.sprite)
		b.glow = Sprite2D.new()
		b.glow.texture = Art.tex("glow")
		b.glow.material = Art.unlit(true)
		b.glow.position = Vector2(0, -14)
		b.glow.scale = Vector2(1.3, 1.3)
		b.glow.modulate = Color(Art.GOLD, 0.0)
		b.sprite.add_child(b.glow)
		world.terrain.block(world.room.cell(at))
		bells.append(b)
	_tell()


func rung() -> int:
	return bells.filter(func(b: Bell) -> bool: return b.rung).size()


func _tell() -> void:
	if awake:
		world.goal_changed.emit("%s %d/3" % [SHOUT[peal], rung()], left / WINDOW[peal] if left > 0.0 else -1.0)
	else:
		world.goal_changed.emit("Wave %d of 3" % (peal + 1) if _until > 0.0 else "Wave %d of 3: %d left" % [peal + 1, _alive()], -1.0)


func _alive() -> int:
	return _due.size() + world.enemies.size() + world._rising.size()


func _call_wave(size: float) -> void:
	awake = false
	left = 0.0
	for b in bells:
		b.rung = false
	var run := Game.run
	_due = Waves._fill((2.7 + run.strength() * 0.42) * size * (1.5 if run.curse == &"crew" else 1.0), run)


## Brings them up a few at a time. True once the whole wave is down.
func _fight(dt: float) -> bool:
	if _until > 0.0:
		_until -= dt
		if _until <= 0.0 and _due.is_empty():
			_call_wave(GROW[peal])
		return false
	while not _due.is_empty() and world.enemies.size() + world._rising.size() < CROWD + Game.run.depth:
		var w: Dictionary = _due.pop_front()
		world.spawn(w.kind, world.spawn_spot(w.kind), {elite = w.elite})
	return _alive() == 0


func _wake() -> void:
	awake = true
	Sfx.play(&"bell", 0.0, -8.0, 0.75)
	world.fx.text(world.player.global_position + Vector2(0, -26), SHOUT[peal], Art.GOLD, 10, 1.2)
	for b in bells:
		world.fx.ring(b.pos + Vector2(0, -6), 30.0, Art.GOLD, 0.5, 2.0)


func tick(dt: float) -> void:
	if not awake and _fight(dt):
		_wake()
	_sway(dt)
	if left > 0.0:
		left -= dt
		if left <= 0.0:
			Sfx.play(&"deny", 0.0, -3.0, 0.7)
			world.fx.text(world.player.global_position + Vector2(0, -22), "Too slow", Art.CORAL)
			_call_wave(GROW[peal] * LATE)
	_tell()


## The last peal swings out after the room is won, and they still answer the anchor.
func idle(dt: float) -> void:
	_sway(dt)


func _sway(dt: float) -> void:
	_age += dt
	for b in bells:
		b.swing = maxf(0.0, b.swing - dt * 0.7)
		b.sprite.frame = 0 if b.swing <= 0.0 else (1 if sin(b.swing * 24.0) > 0.0 else 2)
		b.glow.modulate.a = move_toward(b.glow.modulate.a, 0.6 if b.rung else (0.25 + 0.1 * sin(_age * 3.0) if awake and not world.is_clear else 0.0), dt * 4.0)
		b.sprite.self_modulate = Color.WHITE if awake or world.is_clear else Color(0.5, 0.52, 0.62)
	queue_redraw()


func anchor_hit(anchor: Anchor, from: Vector2, to: Vector2) -> bool:
	for b in bells:
		if Feature.near_segment(b.pos, from, to) < anchor.size() + 8.0:
			_ring(b)
	return false


func slam_at(pos: Vector2, radius: float) -> void:
	for b in bells:
		if b.pos.distance_to(pos) < radius + 8.0:
			_ring(b)


func _ring(b: Bell) -> void:
	if b.swing > 0.75:
		return
	b.swing = 1.0
	if not awake and not world.is_clear:
		Sfx.play(&"thunk", 0.05, -4.0, 0.8)
		world.fx.text(b.pos + Vector2(0, -26), "Clear the wave first", Art.SILVER, 10, 0.9)
		return
	Sfx.play(&"bell", 0.0, 0.0, b.pitch)
	world.fx.ring(b.pos + Vector2(0, -6), 40.0, Art.GOLD, 0.5, 2.0)
	for e in world.enemies_near(b.pos, 46.0):  # it hurts their ears
		if not e.boss:
			e.stun = maxf(e.stun, 0.7)
	if b.rung or world.is_clear:
		return
	b.rung = true
	world.shake(1.5)
	world.charge(0.02)
	if left <= 0.0:
		left = WINDOW[peal]
	if rung() == bells.size():
		_peal()
	else:
		_tell()


func _peal() -> void:
	peal += 1
	left = 0.0
	world.shake(4.0)
	world.hitstop(0.08)
	for i in 3:
		world.later(0.14 * i, func() -> void: Sfx.play(&"bell", 0.0, 1.0, PITCH[i]))
	for b in bells:
		world.fx.ring(b.pos, 120.0, Art.GOLD, 0.7, 3.0)
		b.rung = false
		b.swing = 1.0
	if peal >= WINDOW.size():
		world.finish_goal()
		return
	awake = false
	_until = 1.3  # and then more of them answer
	_tell()


func bot_goal() -> Vector2:
	var best := Vector2.INF
	if not awake:
		return best
	for b in bells:
		if not b.rung and b.pos.distance_to(world.player.global_position) < best.distance_to(world.player.global_position):
			best = b.pos
	return best


## Rings on the floor under a bell that still wants ringing.
func _draw() -> void:
	for b in bells:
		if awake and not b.rung and not world.is_clear:
			var k := fmod(_age * 0.7, 1.0)
			draw_arc(b.pos + Vector2(0, 6), 14.0 + 12.0 * k, 0, TAU, 28, Color(Art.GOLD, 0.45 * (1.0 - k)), 1.0)
