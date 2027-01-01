class_name Anchor
extends Node2D
## The one weapon. Held, flying out, stuck in the floor, or coming home on its chain.

enum { HELD, FLYING, STUCK, RETURNING }

const SPEED := 360.0  ## Whale Grease and the Grapnel are what make it quick
const REACH := 130.0
const THROW_DAMAGE := 10.0
const HAUL_DAMAGE := 12.0
const HIT_RADIUS := 8.0
const RUN_UP := 56.0  ## it needs this much chain to hit with its full weight
const SHORT := 0.4  ## what is left of a blow with none
const TAP := 0.1  ## and what is left of its damage: far less, so clicking away at close range gets nowhere
const YANKED := 0.2  ## and of a haul that starts before the anchor has landed
const HAUL_START := 165.0
const HAUL_PULL := 1500.0
const HAUL_SPEED := 510.0
const LINK := 5.0
const TAUT := 0.35  ## Taut Line: what a haul from full reach gains per copy
const SKEWER := 0.5  ## the Trident: what each enemy already run through by a throw adds for the next
const SKEWERED := 3  ## up to this many
const ANGLES := 16  ## drawn directions in anchor_rot.png, clockwise from right
const KINDS := [&"anchor", &"grapnel", &"stone", &"star", &"trident"]


class Echo:  ## ghost anchor from Twin Flukes
	var pos: Vector2
	var dir: Vector2
	var left: float
	var hit := {}


var world: World
var player: Player
var state := HELD
var dir := Vector2.RIGHT
var heave := false
var sprite: Sprite2D
var cargo: Cargo  ## what the hook has hold of
var spring := 1.0  ## bouncing off coral makes it hit harder
var swing := 1.0  ## how much weight is behind the blow being struck, SHORT to 1
var bite := 1.0  ## and how much of its damage that does, TAP to 1
var stretch := 0.0  ## 0..1, how far out the anchor lay when the haul began
var full := false  ## the haul started from rest at the end of a real length of chain; only that sets up a Heave
var folds: Array[Rift.Fold] = []  ## wrong doors the chain runs through, from the diver outwards

var _left := 0.0  ## throw distance still to go
var _reach := 0.0
var _bounces := 0
var _pace := 0.0  ## return speed
var _hit := {}
var _dragged: Array[Enemy] = []
var _echoes: Array[Echo] = []
var _spec: Dictionary
var _barb := 0.0
var _bend := Vector2.ZERO  ## where the middle of the chain hangs, springy
var _bend_vel := Vector2.ZERO
var _tick := 0


func setup(w: World, p: Player) -> void:
	world = w
	player = p
	refit()
	sprite = Art.sprite("anchor_rot", ANGLES)
	sprite.vframes = KINDS.size()
	add_child(sprite)


## Reads which anchor this is.
func refit() -> void:
	_spec = Game.ANCHORS[Game.run.anchor]


func throw(direction: Vector2, is_heave: bool) -> void:
	var run := Game.run
	dir = direction
	heave = is_heave
	spring = 1.0
	folds.clear()
	state = FLYING
	global_position = player.global_position + dir * 6.0
	if world.room.wall_at(global_position):
		global_position = player.global_position
	_reach = REACH * _spec.range * (1.0 + 0.2 * run.stacks(&"chain")) * (1.25 if heave else 1.0) * (0.8 if run.weakness == &"frayed" else 1.0)
	_left = _far_ledge(_reach) if world.room.has_pits else _reach
	_bounces = _spec.bounces + run.stacks(&"skip")
	_hit.clear()
	_bend = player.global_position
	_bend_vel = dir.orthogonal() * randf_range(-160, 160)
	for i in run.stacks(&"twin"):
		for side: float in [-1.0, 1.0]:
			var e := Echo.new()
			e.pos = global_position
			e.dir = dir.rotated(side * 0.36 * (i + 1))
			e.left = _reach * 0.9
			_echoes.append(e)


## A throw that would end over a pit stops at the last platform it crossed, if it crossed one.
func _far_ledge(reach: float) -> float:
	if not world.room.pit_at(global_position + dir * reach):
		return reach
	var over := false
	var ledge := 0.0
	for i in int(reach / 4.0):
		var p := global_position + dir * i * 4.0
		if world.room.wall_at(p):
			return reach
		if world.room.pit_at(p):
			over = true
		elif over:
			ledge = i * 4.0
	return ledge if ledge > 0.0 else reach


## A short swing has no weight behind it. Through a wrong door it always has.
func _heft() -> float:
	if not folds.is_empty():
		return 1.0
	return lerpf(SHORT, 1.0, clampf(global_position.distance_to(player.global_position) / RUN_UP, 0.0, 1.0))


## Damage falls off faster than weight does: half the run-up is a third of the damage.
func _bite() -> float:
	return lerpf(TAP, 1.0, pow(inverse_lerp(SHORT, 1.0, _heft()), 2.0))


func _grease() -> float:
	return 1.0 + 0.2 * Game.run.stacks(&"grease")


func haul() -> void:
	if state == STUCK and cargo and cargo.resists():
		return
	swing = _heft() * (YANKED if state == FLYING else 1.0)
	bite = _bite() * (YANKED if state == FLYING else 1.0)
	full = swing >= 1.0
	stretch = 0.0
	if full:
		stretch = clampf((global_position.distance_to(player.global_position) - RUN_UP) / (REACH - RUN_UP), 0.0, 1.0) if folds.is_empty() else 1.0
	if state == FLYING:  # the ghosts turn back with it
		_echoes.clear()
	state = RETURNING
	heave = false
	spring = 1.0
	if cargo:
		cargo.fling(player.global_position)
		cargo = null
	_pace = HAUL_START
	_hit.clear()
	_dragged.clear()
	Sfx.play(&"haul")


## Stops wherever it is, so the diver can zip to it.
func plant() -> void:
	state = STUCK


## Jams the anchor at `at`, even in mid-flight. Haul and zip work as usual afterwards.
func pin(at: Vector2) -> void:
	global_position = at
	state = STUCK


## Latches onto a mine, a keg or a strongbox. Hauling sends it on its way.
func hook(what: Cargo) -> void:
	cargo = what
	state = STUCK
	what.hooked = true
	Sfx.play(&"hook")
	world.shake(1.0)
	world.fx.burst(what.global_position, Art.GOLD, 6, 80.0)


## Bounce coral sends it off again, harder.
func launch(direction: Vector2, gain: float) -> void:
	dir = direction
	spring += gain
	_left = maxf(_left, _reach * 0.8)
	_reach = maxf(_reach, _left)
	_hit.clear()


## Dug in: nothing can push the diver around.
func holding() -> bool:
	return state == STUCK and (cargo == null or cargo.heavy) and not world.room.pit_at(global_position)


## The chain is pulled tight enough to trip over.
func taut() -> bool:
	return state == STUCK and folds.is_empty() and _hand().distance_to(global_position) > 74.0


## Goes into a fold and comes out of its other side.
func _enter_fold(f: Rift.Fold) -> void:
	folds.append(f)
	global_position = f.exit
	_left = maxf(_left, 60.0)
	if f.heading != Vector2.ZERO:
		dir = f.heading
		_left = maxf(_left, 135.0)


## The diver went through a fold: the chain now starts on the other side.
func follow(f: Rift.Fold) -> void:
	if state == HELD:
		return
	if not folds.is_empty() and folds[0].key == f.key:
		folds.pop_front()
	else:
		folds.push_front(f.reversed())
	_bend = player.global_position


## Straight runs of chain, from the diver to the anchor.
func legs() -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	var from := _hand()
	for f in folds:
		out.append(PackedVector2Array([from, f.enter]))
		from = f.exit
	out.append(PackedVector2Array([from, global_position + Vector2(0, -4)]))
	return out


func _past_the_head() -> bool:
	return not folds.is_empty() and folds[-1].seal


func grab() -> void:
	folds.clear()
	if cargo:
		cargo.hooked = false
		cargo = null
	state = HELD
	_hit.clear()


## Seconds until it reaches the diver's hand.
func eta() -> float:
	var way := global_position.distance_to(player.global_position)
	if not folds.is_empty():
		way = 0.0
		for l in legs():
			way += l[0].distance_to(l[1])
	return maxf(0.0, way - 9.0) / maxf(_pace, 1.0)


func size() -> float:
	return HIT_RADIUS * _spec.radius


func tick(dt: float) -> void:
	_tick += 1
	match state:
		HELD:
			# slung over the shoulder, behind the diver unless we see their back
			var side := -1.0 if player.sprite.flip_h else 1.0
			var back := player.aim.y < -0.45
			global_position = player.global_position + Vector2(0, 1.0 if back else -1.0)
			sprite.position = Vector2(-7.0 * side, -11.0)
			_turn(-PI / 2 - 0.55 * side)
		FLYING: _fly(dt)
		STUCK: _rest()
		RETURNING: _return(dt)
	_tick_echoes(dt)
	if state != HELD:
		_swing_chain(dt)
		_cut_with_chain(dt)
		_trip()
	queue_redraw()


func _turn(angle: float) -> void:
	sprite.frame = _angle_frame(angle)


func _angle_frame(angle: float) -> int:
	return KINDS.find(Game.run.anchor) * ANGLES + posmod(roundi(angle / TAU * ANGLES), ANGLES)


func _fly(dt: float) -> void:
	var ease_out := clampf(_left / (_reach * 0.3), 0.35, 1.0)
	var load_on := 0.75 if Game.run.weakness == &"burdened" else 1.0
	var go: float = minf(SPEED * _spec.speed * _grease() * (1.25 if heave else 1.0) * load_on * ease_out * dt, _left)
	_left -= go
	var start := global_position
	while go > 0.0 and state == FLYING:
		var step := minf(go, 5.0)
		go -= step
		var next := global_position + dir * step
		var fold := world.rift.cross(global_position, next) if world.rift else null
		if fold:
			_hit_enemies(start, next)
			if state != FLYING:
				break
			_enter_fold(fold)
			start = global_position
			continue
		if world.terrain.anchor_hit(self, global_position, next):
			_hit_enemies(start, global_position)
			start = global_position
			continue
		world.smash_props(next, size())
		if world.room.wall_at(next + dir * 4.0) and not _past_the_head():
			_hit_enemies(start, global_position)
			start = global_position
			if state == FLYING:
				_meet_wall(next)
		else:
			global_position = next
	if state == FLYING:
		_hit_enemies(start, global_position)
	sprite.position = Vector2(0, -4)
	_turn(dir.angle())
	if heave or _tick % 2 == 0:
		world.fx.ghost(sprite, Art.GOLD if heave else Color(Art.SILVER, 0.5), 0.14)
	if state == FLYING and _left <= 0.1:
		state = STUCK
		if world.room.pit_at(global_position):  # hangs over the edge, holding nothing
			Sfx.play(&"haul", 0.05, -6.0, 0.7)
			return
		Sfx.play(&"land")
		world.fx.burst(global_position, Color(Art.CREAM, 0.7), 5, 50.0)
		if heave:
			world.terrain.slam_at(global_position, 16.0)


func _meet_wall(next: Vector2) -> void:
	world.gear.splinter(global_position, dir)
	if _bounces > 0:
		_bounces -= 1
		var turned := false
		if world.room.wall_at(Vector2(next.x + dir.x * 4.0, global_position.y)):
			dir.x = -dir.x
			turned = true
		if world.room.wall_at(Vector2(global_position.x, next.y + dir.y * 4.0)):
			dir.y = -dir.y
			turned = true
		if not turned:  # clipped a corner
			dir = -dir
		_left = maxf(_left, _reach * 0.55)
		_hit.clear()
		Sfx.play(&"thunk", 0.06, -4.0, 1.4)
		world.fx.burst(next, Art.GOLD, 6, 110.0, {dir = dir, spread = 2.0})
		return
	state = STUCK
	Sfx.play(&"thunk")
	world.shake(1.2)
	world.fx.burst(next, Art.CREAM, 7, 90.0, {dir = -dir, spread = 2.2})


func _hit_enemies(a: Vector2, b: Vector2) -> void:
	for e in world.touching(a, b, size()):
		if _hit.has(e):
			continue
		_hit[e] = true
		var push := dir.rotated(0.35 * signf(dir.cross(e.global_position - a)))
		swing = _heft()
		bite = _bite()
		var row := 1.0 + SKEWER * mini(_hit.size() - 1, SKEWERED) if Game.run.anchor == &"trident" else 1.0
		var landed := player.strike(e, THROW_DAMAGE * spring * bite * row, &"throw", push, 245.0, a, heave)
		if state != FLYING:  # something caught it
			return
		if not landed and not e.dead:
			# shields stop it dead; it drops at their feet, ready to be hauled through their back
			global_position = world.room.nearest_fit(e.global_position - dir * (e.radius + 7.0), 4.0)
			state = STUCK
			world.shake(1.0)
			return


func _rest() -> void:
	sprite.position = Vector2(0, -4)
	if cargo:
		if cargo.gone:
			cargo = null
		else:
			global_position = cargo.global_position
	elif world.room.pit_at(global_position):
		sprite.position.y = 4.0
	var whirl: int = Game.run.stacks(&"whirl")
	if whirl:
		var r := 55.0 + 20.0 * whirl
		for e in world.enemies_near(global_position, r):
			if not e.boss:
				e.drift += e.global_position.direction_to(global_position) * (30.0 + 18.0 * whirl) / e.weight
		if _tick % 20 == 0:
			world.fx.ring(global_position, r * 0.6, Color(Art.FOAM, 0.35), 0.5, 1.0)
	if _tick % 40 == 0:
		world.fx.bubbles(global_position, 1)


func _return(dt: float) -> void:
	var grease := _grease() * (0.7 if Game.run.weakness == &"rusted" else 1.0)
	_pace = minf(_pace + HAUL_PULL * dt * grease, HAUL_SPEED * grease * lerpf(1.0, _spec.speed, 0.6))
	var before := global_position
	var home := player.global_position if folds.is_empty() else folds[-1].exit
	dir = before.direction_to(home)
	global_position = before.move_toward(home, _pace * dt)
	world.smash_props(global_position, size())
	world.terrain.anchor_hit(self, before, global_position)
	for e in world.touching(before, global_position, size() + 1.0):
		if _hit.has(e):
			continue
		_hit[e] = true
		# knock them aside rather than onto the diver
		var side := signf(dir.cross(e.global_position - before))
		var push := dir.rotated(side if side != 0.0 else 1.0)
		if player.strike(e, HAUL_DAMAGE * bite * (1.0 + TAUT * stretch * Game.run.stacks(&"taut")), &"haul", push, 175.0, before) and not e.dead and not e.boss:
			_dragged.append(e)
	if Game.run.stacks(&"undertow"):
		for e in _dragged:
			if is_instance_valid(e) and not e.dead:
				e.stun = maxf(e.stun, 0.25)
				e.knock = Vector2.ZERO
				if e.global_position.distance_to(home) > 34.0:
					e.drift += dir * _pace * 0.8 / maxf(1.0, e.weight)
	sprite.position = Vector2(0, -5)
	_turn(dir.angle() + PI)
	if _tick % 2 == 0:
		world.fx.ghost(sprite, Color(Art.FOAM, 0.6), 0.12)
	if not folds.is_empty():
		if global_position.distance_to(home) < 3.0:
			global_position = folds.pop_back().enter
	elif global_position.distance_to(player.global_position) < 10.0:
		grab()
		player.on_catch(full)


func _tick_echoes(dt: float) -> void:
	for e: Echo in _echoes.duplicate():  # one of them may get them all called off
		var before := e.pos
		var go := SPEED * dt
		e.pos += e.dir * go
		e.left -= go
		for t in world.touching(before, e.pos, 7.0):
			if not e.hit.has(t):
				e.hit[t] = true
				player.strike(t, THROW_DAMAGE * 0.45, &"throw", e.dir, 120.0, before)
		var fold := world.rift.cross(before, e.pos) if world.rift and e.left > 0.0 else null
		if fold:
			e.pos = fold.exit
			e.dir = fold.heading if fold.heading != Vector2.ZERO else e.dir
		elif e.left <= 0.0 or world.room.wall_at(e.pos):
			world.fx.burst(e.pos, Art.FOAM, 5, 60.0)
			_echoes.erase(e)


# ---------------------------------------------------------------------- chain
func _hand() -> Vector2:
	return player.global_position + Vector2(0, -4) + player.aim * 4.0


func _swing_chain(dt: float) -> void:
	var a := _hand()
	var b := global_position
	var slack := clampf(1.0 - a.distance_to(b) / 150.0, 0.0, 1.0) if state != RETURNING else 0.0
	var target := (a + b) / 2.0 + Vector2(0, 26.0 * slack)
	_bend_vel += (target - _bend) * 190.0 * dt
	_bend_vel *= maxf(0.0, 1.0 - 9.0 * dt)
	_bend += _bend_vel * dt


func _chain_point(t: float) -> Vector2:
	var a := _hand()
	var b := global_position + Vector2(0, -4)
	return a.lerp(_bend, t).lerp(_bend.lerp(b, t), t)


func _cut_with_chain(dt: float) -> void:
	var barbs: int = Game.run.stacks(&"barbs")
	if not barbs:
		return
	_barb -= dt
	if _barb > 0.0:
		return
	_barb = 0.32
	var last := _chain_point(0.0)
	var cut := {}
	if not folds.is_empty():
		for l in legs():
			for e in world.touching(l[0], l[1], 3.0):
				player.strike(e, 3.5 * barbs, &"chain", Vector2.ZERO, 0.0, player.global_position)
		return
	for i in range(1, 7):
		var p := _chain_point(i / 6.0)
		for e in world.touching(last, p, 3.0):
			cut[e] = true
		last = p
	for e: Enemy in cut:
		player.strike(e, 3.5 * barbs, &"chain", Vector2.ZERO, 0.0, player.global_position)


## Running with a tight chain takes the legs out from under whoever it crosses.
func _trip() -> void:
	if not taut() or player.velocity.length() < 45.0:
		return
	var run := Game.run
	for e in world.touching(_hand(), global_position, 1.0):
		if e.flying or e.boss or e.weight > 50.0 or e.stun > 0.3 or e.get_meta("trip", -9.0) > world.room_time - 3.0:
			continue
		e.set_meta("trip", world.room_time)
		e.tripped = (0.6 if not e.elite else 0.4) + 0.5 * run.stacks(&"tripwire")
		e.stun = maxf(e.stun, e.tripped)
		e.attacking = false
		e.knock = player.velocity.normalized() * 70.0 / e.weight
		Sfx.play(&"trip")
		world.fx.burst(e.global_position + Vector2(0, 3), Art.CREAM, 6, 70.0)
		world.fx.text(e.global_position + Vector2(0, -16), "Trip", Art.SILVER)
		world.charge(0.01)
		if run.stacks(&"tripwire"):
			player.strike(e, 8.0 * run.stacks(&"tripwire"), &"chain", Vector2.ZERO, 0.0, player.global_position)


## Drawn by World on the floor layer, under everyone's feet.
func draw_chain(on: CanvasItem) -> void:
	if state == HELD:
		return
	var tex := Art.tex("chain")
	if not folds.is_empty():
		for l in legs():
			var away := l[0].direction_to(l[1])
			for i in int(l[0].distance_to(l[1]) / LINK):
				on.draw_set_transform((l[0] + away * (i + 0.5) * LINK).round(), away.angle())
				on.draw_texture_rect_region(tex, Rect2(-3, -3, 6, 6), Art.cell(tex, i % 2, 2))
		on.draw_set_transform(Vector2.ZERO)
		return
	var length := 0.0
	var last := _chain_point(0.0)
	for i in range(1, 25):
		var p := _chain_point(i / 24.0)
		length += p.distance_to(last)
		last = p
	var n := maxi(1, int(length / LINK))
	var tight := taut() or (holding() and world.terrain.push_at(player.global_position) != Vector2.ZERO)
	var tone := Color(1.35, 1.3, 1.15) if tight else Color.WHITE
	for i in n:
		var t := (i + 0.5) / n
		var ahead := _chain_point(minf(1.0, t + 0.02)) - _chain_point(maxf(0.0, t - 0.02))
		on.draw_set_transform(_chain_point(t).round(), ahead.angle())
		on.draw_texture_rect_region(tex, Rect2(-3, -3, 6, 6), Art.cell(tex, i % 2, 2), tone)
	on.draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	if state == STUCK and sprite.position.y < 0.0:
		draw_set_transform(Vector2(0, 2), 0.0, Vector2(1.0, 0.45))
		draw_circle(Vector2.ZERO, 7.0, Color(Art.INK, 0.35))
		draw_set_transform(Vector2.ZERO)
	var t := Art.tex("anchor_rot")
	for e in _echoes:
		var f := _angle_frame(e.dir.angle())
		var at := (e.pos - global_position).round() + Vector2(-12, -16)
		draw_texture_rect_region(t, Rect2(at, Vector2(24, 24)),
			Rect2(f % ANGLES * 24, f / ANGLES * 24, 24, 24), Color(0.55, 1.0, 0.85, 0.55))
