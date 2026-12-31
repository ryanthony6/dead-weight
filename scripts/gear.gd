class_name Gear
extends Node2D
## What some charms put into the room: splinters and spines, shots sent back, remoras, boiling wakes, tentacles and
## lightning. None of it is a blow of the diver's own: no hitstop, nothing for the whale or the streak, and no other
## charm sets off from it.

const SPLINTERS := 4
const SPINES := 12
const SPLINTER := 5.0  ## damage from here on, all of it scaled like any other blow
const SPINE := 7.0
const RETURNED := 12.0
const BITE := 5.0
const SCALD := 5.0
const LASH := 10.0
const BOLT := 24.0
const STORM_EVERY := 6
const ORBIT := Vector2(27, 21)  ## how far from the diver a remora swims
const BITE_REST := 0.55
const WAKE_TIME := 1.4
const SCALD_EVERY := 0.3
const ARM_TIME := 3.0
const ARM_REACH := 64.0
const LASH_EVERY := 0.65
const LASH_STUN := 0.35  ## not for bosses
const SHOVE := 62.0  ## how far out the spines clear shots and push the crew back
const STEAM := Color("f6edd2")


class Dart:  ## a splinter, a spine, or a shot on its way back
	var pos: Vector2
	var vel: Vector2
	var left: float
	var damage: float
	var tone: Color
	var shot := &""  ## kind of the returned shot; those find their own way


class Wake:
	var a: Vector2
	var b: Vector2
	var left := WAKE_TIME
	var wait := 0.0


class Arm:
	extends Node2D

	var left := ARM_TIME
	var wait := 0.3
	var lash := 0.0  ## 1 as it strikes, then back to 0
	var to := Vector2.UP  ## where it struck

	func _draw() -> void:
		var up := minf(1.0, minf((ARM_TIME - left) / 0.25, left / 0.3))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
		draw_circle(Vector2.ZERO, 11.0, Color(Art.INK, 0.5))
		draw_arc(Vector2.ZERO, 12.0 + sin(left * 7.0), 0, TAU, 24, Color(Art.FOAM, 0.6), 1.0)
		draw_set_transform(Vector2.ZERO)
		var sheet := Art.tex("tentacle")
		for i in 11:
			var t := i / 10.0
			var stand := Vector2(sin(t * 3.4 + left * 5.0) * 8.0 * t, -44.0 * t * up)
			var at := stand.lerp(to * t, lash)
			draw_texture_rect_region(sheet, Rect2((at - Vector2(9, 9)).round(), Vector2(18, 18)),
				Art.cell(sheet, mini(int(i * 7.0 / 11.0), 6), 7), Color(0.75, 1.7, 1.15))


var world: World
var _darts: Array[Dart] = []
var _wakes: Array[Wake] = []
var _arms: Array[Arm] = []
var _turn := 0.0
var _bite: Array[float] = [0.0, 0.0, 0.0]
var _hits := 0  ## toward the next bolt


func setup(w: World) -> void:
	world = w
	material = Art.unlit()
	w.fx.floor_layer.draw.connect(_draw_wakes)


func _nick(e: Enemy, damage: float, from: Vector2, kind := &"chain") -> bool:
	var hit := Hit.new(kind, damage * world.player.damage_scale(), from.direction_to(e.global_position), 0.0, from)
	if _shut(e, hit):
		return false
	var fresh := e.fresh
	var landed := e.hurt(hit)
	e.fresh = fresh  # Cheap Shot waits for a real blow
	if landed:
		Sfx.play(&"hit", 0.15, -10.0)
	return landed


## Shielded, or the Lantern showing its face: that takes a blow that was meant.
func _shut(e: Enemy, hit: Hit) -> bool:
	return e.warded or e.blocks(hit) or (e is Lantern and (e as Lantern).state == &"eyes")


# ------------------------------------------------------------------- setting off
## The anchor has struck a wall at `at` on its way along `dir`.
func splinter(at: Vector2, dir: Vector2) -> void:
	var n := Game.run.stacks(&"splinter")
	for i in SPLINTERS if n else 0:
		_dart(at, (-dir).rotated((i - 1.5) * 0.42 + randf_range(-0.1, 0.1)) * randf_range(230.0, 290.0), 0.38, SPLINTER * n, Art.CREAM)


func spike(at: Vector2) -> void:
	var n := Game.run.stacks(&"spikes")
	for i in SPINES if n else 0:
		_dart(at, Vector2.from_angle(i * TAU / SPINES) * 250.0, 0.34, SPINE * n, Art.CORAL)
	if n:
		Sfx.play(&"spine")
		world.later(0.0, _shove.bind(at))  # not in the middle of the hit: it may have come from the list of shots


func _shove(at: Vector2) -> void:
	world.bullets.cut(at, at, SHOVE)
	for e in world.enemies_near(at, SHOVE):
		if not e.boss:
			e.knock = at.direction_to(e.global_position) * 200.0 / e.weight


func send_back(s: Bullets.Shot) -> void:
	var foe := _nearest(s.pos, 400.0)
	var way := s.pos.direction_to(foe.global_position) if foe else -s.vel.normalized()
	_dart(s.pos, way * 240.0, 1.6, RETURNED, Art.MINT).shot = s.kind
	world.fx.ring(s.pos, 12.0, Art.MINT, 0.2)
	Sfx.play(&"block", 0.08, -2.0, 1.7)


func wake(a: Vector2, b: Vector2) -> void:
	if Game.run.stacks(&"wake") and a.distance_to(b) > 16.0:
		var w := Wake.new()
		w.a = a
		w.b = b
		_wakes.append(w)


## Behind the diver, so it doesn't hide them.
func raise_arm(at: Vector2) -> void:
	if not Game.run.stacks(&"kraken"):
		return
	var arm := Arm.new()
	arm.position = world.room.nearest_fit(at + Vector2(0, -12), 5.0)
	world._actors.add_child(arm)
	_arms.append(arm)
	Sfx.play(&"tentacle", 0.08, -6.0, 1.3)
	world.fx.bubbles(arm.position, 10)


## One more real blow has landed.
func count_hit() -> void:
	var n := Game.run.stacks(&"storm")
	if not n:
		return
	_hits += 1
	if _hits < STORM_EVERY:
		return
	var probe := Hit.new(&"bolt", 0.0)
	var foe: Enemy = null
	for e in world.enemies:
		if not e.gone and not e.dead and (foe == null or e.hp > foe.hp) and not _shut(e, probe):
			foe = e
	if foe == null:  # nobody it can reach: the next hit tries again
		return
	_hits = 0
	var at := foe.global_position
	for i in 2:
		world.fx.bolt(at + Vector2(randf_range(-22, 22), -150), at, Color("fdeea0"))
	world.fx.disc(at, 15.0, Color("fdeea0"), 0.12)
	world.fx.ring(at, 26.0, Color("fdeea0"), 0.25)
	Sfx.play(&"zap", 0.05, 0.0, 0.8)
	_nick(foe, BOLT * n, at, &"bolt")


func _dart(at: Vector2, vel: Vector2, left: float, damage: float, tone: Color) -> Dart:
	var d := Dart.new()
	d.pos = at
	d.vel = vel
	d.left = left
	d.damage = damage
	d.tone = tone
	_darts.append(d)
	return d


func _nearest(at: Vector2, most: float) -> Enemy:
	var best: Enemy = null
	for e in world.enemies:
		var far := e.global_position.distance_to(at) - e.radius
		if not e.gone and not e.dead and far < most:
			most = far
			best = e
	return best


# ----------------------------------------------------------------------- running
func tick(dt: float) -> void:
	_tick_darts(dt)
	_tick_wakes(dt)
	_tick_arms(dt)
	_tick_remoras(dt)
	queue_redraw()


func _tick_darts(dt: float) -> void:
	for d: Dart in _darts.duplicate():
		if d.shot:
			var foe := _nearest(d.pos, 400.0)
			if foe:
				d.vel = d.vel.rotated(clampf(d.vel.angle_to(foe.global_position - d.pos), -5.0 * dt, 5.0 * dt))
		var before := d.pos
		d.pos += d.vel * dt
		d.left -= dt
		var struck := world.touching(before, d.pos, 4.0 if d.shot else 2.0)
		if struck:
			_nick(struck[0], d.damage, before, &"bolt" if d.shot else &"chain")
		if struck or d.left <= 0.0 or world.room.wall_at(d.pos):
			world.fx.burst(d.pos, d.tone, 3, 60.0)
			_darts.erase(d)


func _tick_wakes(dt: float) -> void:
	var n := Game.run.stacks(&"wake")
	for w: Wake in _wakes.duplicate():
		w.left -= dt
		w.wait -= dt
		world.bullets.cut(w.a, w.b, 5.0)
		if randf() < dt * 40.0:
			world.fx.bubbles(w.a.lerp(w.b, randf()), 1)
		if w.wait <= 0.0:
			w.wait = SCALD_EVERY
			for e in world.touching(w.a, w.b, 7.0):
				if _nick(e, SCALD * n, w.a.lerp(w.b, 0.5), &"burn"):
					world.fx.burst(e.global_position, STEAM, 4, 40.0, {rise = 90.0})
		if w.left <= 0.0:
			_wakes.erase(w)


func _tick_arms(dt: float) -> void:
	for arm: Arm in _arms.duplicate():
		arm.left -= dt
		arm.wait -= dt
		arm.lash = move_toward(arm.lash, 0.0, dt * 4.0)
		arm.queue_redraw()
		if arm.left <= 0.0:
			_arms.erase(arm)
			arm.queue_free()
			continue
		if arm.wait > 0.0 or arm.left < 0.3:
			continue
		var foe := _nearest(arm.position, ARM_REACH)
		if foe and _nick(foe, LASH * Game.run.stacks(&"kraken"), arm.position):
			arm.wait = LASH_EVERY
			if not foe.boss:
				foe.stun = maxf(foe.stun, LASH_STUN)
			arm.lash = 1.0
			arm.to = foe.global_position + Vector2(0, -6) - arm.position
			world.fx.burst(foe.global_position + Vector2(0, -5), Art.FOAM, 6, 110.0)
			Sfx.play(&"tentacle", 0.1, -11.0, 1.7)


func _remora(i: int) -> Vector2:
	var angle := _turn + i * TAU / Game.run.stacks(&"remora")
	return world.player.global_position + Vector2(0, -4) + Vector2.from_angle(angle) * ORBIT


func _tick_remoras(dt: float) -> void:
	_turn = fmod(_turn + dt * 3.4, TAU)
	for i in Game.run.stacks(&"remora"):
		_bite[i] -= dt
		if _bite[i] > 0.0 or world.over:
			continue
		var at := _remora(i)
		if world.bullets.cut(at, at, 6.0) > 0:
			_bite[i] = BITE_REST
			continue
		for e in world.enemies_near(at, 5.0):
			if _nick(e, BITE, at):
				_bite[i] = BITE_REST
				world.fx.burst(at, Art.CREAM, 4, 60.0)
				break


# ----------------------------------------------------------------------- drawing
func _draw() -> void:
	var shots := Art.tex("bullets")
	for d in _darts:
		if d.shot:
			draw_texture_rect(Art.tex("glow"), Rect2(d.pos - Vector2(13, 13), Vector2(26, 26)), false, Color(d.tone, 0.6))
			draw_texture_rect_region(shots, Rect2((d.pos - Vector2(6, 6)).round(), Vector2(12, 12)),
				Art.cell(shots, Bullets.KINDS[d.shot], Bullets.FRAMES), Color(0.75, 1.2, 1.0))
		else:
			var tail := d.pos - d.vel.normalized() * 9.0
			draw_line(tail, d.pos, Art.INK, 4.0)
			draw_line(tail, d.pos, d.tone, 2.0)
	if world.over:
		return
	var fish := Art.tex("remora")
	for i in Game.run.stacks(&"remora"):
		var at := _remora(i).round()
		var left := sin(_turn + i * TAU / Game.run.stacks(&"remora")) > 0.0
		draw_set_transform(at, 0.0, Vector2(-1.0 if left else 1.0, 1.0))
		draw_texture_rect_region(fish, Rect2(-8, -5, 16, 10), Art.cell(fish, int(_turn * 3.0) % 2, 2))
	draw_set_transform(Vector2.ZERO)


## On the floor layer, under everyone's feet.
func _draw_wakes() -> void:
	var on := world.fx.floor_layer
	for w in _wakes:
		var k := w.left / WAKE_TIME
		on.draw_line(w.a, w.b, Color(Art.FOAM, 0.3 * k), 13.0)
		on.draw_line(w.a, w.b, Color(STEAM, 0.4 * k), 5.0)
		var way := w.a.direction_to(w.b)
		for i in int(w.a.distance_to(w.b) / 7.0):  # simmering
			var at := w.a + way * (i * 7.0 + 3.0) + way.orthogonal() * sin(i * 2.4 + w.left * 11.0) * 5.0
			on.draw_circle(at.round(), 1.0 + absf(sin(i * 1.7 + w.left * 9.0)) * 1.5, Color(Art.MINT, 0.8 * k))
