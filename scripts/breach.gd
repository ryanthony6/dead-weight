class_name Breach
extends Node2D
## The ghost whale. Breach.new().go(world, at) is all it takes: it adds itself to the room and cleans up after.
## come_for_diver() is the same whale while somebody else has her.

const RADIUS := 70.0
const DAMAGE := 60.0
const STUN := 1.2
const BOSS_STUN := 0.4
const WAIT := 25.0  ## seconds before she can be called again, however fast the meter fills
const RUSH := 0.2  ## the breach sound needs 0.3 s before the whale is out
const IMPACT := 0.5
const SPLASH := 1.25
const LAST := 1.6
const CELL := Vector2(160, 96)
const FOOT := Vector2(80, 86)  ## where it leaves the water, inside a frame
const LANDING := 36.0  ## it goes under this far ahead of where it came out


class Drip:
	var at: Vector2  ## on the floor
	var high := 0.0
	var vel: Vector2
	var up: float
	var size: float
	var tone: Color


var world: World
var _age := 0.0
var _done := {}
var _way := 1.0  ## 1 leaps to the right, -1 to the left
var _drops: Array[Drip] = []
var _shadow: Sprite2D
var _whale: Sprite2D
var _light: PointLight2D
var _radius := RADIUS
var _hunter := ""  ## who sent her after the diver, for the end page. Empty when she is the diver's own
var _tones := [Art.MINT, Art.FOAM, Color.WHITE, Color("2b8a83")]


static func can(run: Variant) -> bool:
	return run != null and run.breach >= 1.0 and run.whale_wait <= 0.0 and run.curse != &"calm"


func go(w: World, at: Vector2) -> void:
	Game.run.breach = 0.0
	Sfx.play(&"whale_call", 0.0, -1.0)
	_begin(w, at)


func come_for_diver(w: World, at: Vector2, radius: float, title: String) -> void:
	_radius = radius
	_hunter = title
	_tones = [Color("f67d72"), Color("d1424e"), Color("ffc0a8"), Color("8e1f38")]
	_begin(w, at)


func _begin(w: World, at: Vector2) -> void:
	world = w
	var room := world.room.rect
	position = at.clamp(room.position + Vector2(12, 12), room.end - Vector2(12, 8)).round()
	_way = -1.0 if position.x < world.player.global_position.x else 1.0
	if absf(room.get_center().x - position.x) > room.size.x * 0.22:  # leap toward the middle, not off the screen
		_way = signf(room.get_center().x - position.x)
	material = Art.unlit()
	world.fx.get_parent().add_child(self)

	var sheet := "whale" if _hunter == "" else "whale_his"
	_shadow = Art.sprite(sheet, 6, false, false)
	_shadow.position = position
	_shadow.offset.y = -8
	_shadow.flip_h = _way < 0.0
	_shadow.modulate.a = 0.0
	world.fx.floor_layer.add_child(_shadow)
	_whale = Art.sprite(sheet, 6, false, false)
	_whale.centered = false
	_whale.offset = -FOOT
	_whale.scale.x = _way
	_whale.visible = false
	add_child(_whale)
	_light = PointLight2D.new()
	_light.texture = Art.tex("light")
	_light.color = _tones[1]
	_light.energy = 0.0
	_light.texture_scale = 1.4
	add_child(_light)
	world.fx.ring(position, _radius * 1.5, Color(_tones[1], 0.7), 0.45, 1.0)


func _exit_tree() -> void:
	if is_instance_valid(_shadow):
		_shadow.queue_free()


func _physics_process(dt: float) -> void:
	if world._freeze > 0.0:  # hitstop holds the whale in the air too
		return
	_age += dt
	if _once(&"rush", RUSH):
		Sfx.play(&"breach", 0.0, 0.0)
	if _once(&"impact", IMPACT):
		_burst_out()
	if _once(&"splash", SPLASH):
		_go_under()
	_tick_drops(dt)
	_pose()
	queue_redraw()
	if _age >= LAST and _drops.is_empty():
		queue_free()


func _once(what: StringName, when: float) -> bool:
	if _age < when or _done.has(what):
		return false
	_done[what] = true
	return true


## Everything it does to the room happens on this one step.
func _burst_out() -> void:
	if _hunter != "":
		world.hurt_player_circle(position, _radius - 4.0, _hunter)
	else:
		_strike_crew()
	world.smash_props(position, _radius * 0.8)
	world.shake(6.0)
	world.hitstop(0.1)
	world.fx.ring(position, _radius * 1.25, _tones[0], 0.4, 5.0)
	world.fx.ring(position, _radius * 2.4, Color(_tones[1], 0.6), 0.6, 2.0)
	world.fx.disc(position, _radius * 0.55, Color(_tones[0], 0.7), 0.1)
	world.fx.bubbles(position, 26)
	_spray(position, 90, 200.0)
	_crack(position, 5)
	if Ambience.live:
		Ambience.live.ripple(position, 3.0)
		Ambience.live.disturb(position, 190.0, 1.6)


func _strike_crew() -> void:
	var dmg := DAMAGE * (1.0 + 0.25 * Game.run.tier())
	for e: Enemy in world.enemies.duplicate():
		if e.dead:
			continue
		var d := e.global_position - position
		if d.length() < RADIUS + e.radius and not e.gone:
			e.hurt(Hit.new(&"whale", dmg, d.normalized() if d.length() > 1.0 else Vector2.UP, 260.0, e.global_position))
		if not e.dead:
			e.stun = maxf(e.stun, BOSS_STUN if e.boss else STUN)
	world.bullets.clear()
	world.player.iframes = maxf(world.player.iframes, 0.8)  # kegs and puffers it sets off are on the house


func _go_under() -> void:
	var at := position + Vector2(LANDING * _way, 0)
	world.shake(3.5)
	world.fx.ring(at, 56.0, Color(_tones[0], 0.8), 0.45, 3.0)
	world.fx.bubbles(at, 18)
	_spray(at, 60, 150.0)
	if Ambience.live:
		Ambience.live.ripple(at, 1.4)
		Ambience.live.disturb(at, 110.0, 0.8)


func _pose() -> void:
	var rise := clampf(_age / IMPACT, 0.0, 1.0)
	_shadow.visible = _age < IMPACT + 0.1
	_shadow.modulate.a = ease(rise, 0.6) * 0.95
	_shadow.scale = Vector2.ONE * lerpf(0.45, 1.0, ease(rise, 0.5)) * (1.0 + 0.03 * sin(_age * 40.0) * rise)
	_light.energy = 1.5 * maxf(0.0, 1.0 - absf(_age - IMPACT - 0.1) / 0.75)

	_whale.visible = _age > IMPACT - 0.07
	if not _whale.visible:
		return
	var frame := 1
	var shift := Vector2.ZERO
	var stretch := Vector2.ONE
	if _age >= SPLASH:
		var k := (_age - SPLASH) / (LAST - SPLASH)
		frame = 5
		shift = Vector2(LANDING * _way, 6.0 * k)
		stretch = Vector2(1.0 + 0.10 * k, 1.12 - 0.35 * k)
		_whale.modulate.a = clampf(1.6 - 1.6 * k, 0.0, 1.0)
	elif _age >= SPLASH - 0.18:
		frame = 4
		shift.y = 5.0 * (_age - SPLASH + 0.18) / 0.18
	elif _age >= IMPACT + 0.16:
		# hangs at the top of its leap
		var k := (_age - IMPACT - 0.16) / (SPLASH - IMPACT - 0.34)
		frame = 3
		shift = Vector2((k - 0.5) * 16.0 * _way, -7.0 * sin(k * PI) + 2.0)
	elif _age >= IMPACT + 0.02:
		var k := (_age - IMPACT - 0.02) / 0.14
		frame = 2
		stretch = Vector2(1.0 - 0.08 * (1.0 - k), 1.0 + 0.16 * (1.0 - k))
	_whale.frame = frame
	_whale.position = shift.round()
	_whale.scale = Vector2(stretch.x * _way, stretch.y)


# ----------------------------------------------------------------- water and stone
func _spray(at: Vector2, count: int, power: float) -> void:
	for i in count:
		var d := Drip.new()
		var dir := Vector2.from_angle(randf() * TAU)
		d.at = at + dir * Vector2(16, 8) * randf()
		d.vel = dir * Vector2(1.0, 0.55) * power * randf_range(0.1, 0.75)
		d.up = power * randf_range(0.55, 1.65)
		d.size = randf_range(1.0, 3.4)
		d.tone = _tones[randi() % 4]
		_drops.append(d)


func _tick_drops(dt: float) -> void:
	for i in range(_drops.size() - 1, -1, -1):
		var d := _drops[i]
		d.at += d.vel * dt
		d.up -= 520.0 * dt
		d.high += d.up * dt
		if d.high <= 0.0 and d.up < 0.0:
			_drops.remove_at(i)


func _draw() -> void:
	if _age < IMPACT:  # the light goes out of the water above it
		var k := ease(_age / IMPACT, 0.6)
		for i in 3:
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
			draw_circle(Vector2.ZERO, (74.0 - i * 13.0) * k, Color(0.01, 0.05, 0.09, 0.2 * k))
		draw_set_transform(Vector2.ZERO)
	for d in _drops:
		var s := maxf(1.0, roundf(d.size))
		var long := s + (roundf(absf(d.up) / 90.0) if d.size > 1.6 else 0.0)
		draw_rect(Rect2((d.at - position - Vector2(s / 2.0, d.high + long / 2.0)).round(), Vector2(s, long)), Color(d.tone, 0.9))


## Cracks stay on the floor until the room is left.
func _crack(at: Vector2, count: int) -> void:
	for i in count:
		var s := Art.sprite("cracks", 3)
		s.frame = i % 3
		s.position = at if i == 0 else at + Vector2.from_angle(i * TAU / (count - 1) + randf()) * Vector2(34, 20)
		s.position = s.position.round()
		s.flip_h = randf() < 0.5
		s.flip_v = randf() < 0.5
		s.modulate = Color(1, 1, 1, 0.9 if i == 0 else 0.6)
		world.fx.decal_layer.add_child(s)
