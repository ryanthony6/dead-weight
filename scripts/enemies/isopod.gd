class_name Undertaker
extends Boss
## The last boss of the Midnight: a giant isopod in plates that stop nearly everything. He curls up and
## rolls, and nothing hurts him then, but a tight chain across his way puts him on his back, belly up. So does one of his own graves.
## He chains the diver to a headstone; if he rolls into that himself, his plates crack.

const PLATES := 0.42  ## what gets through them
const BARE := 0.6  ## with plates flung out, and after the moult
const BELLY := 1.7
const TOUGH := [0.6, 0.6, 0.8]  ## what gets through to him on top of all that, per phase
const CRACKED := 5.0  ## seconds his plates stop nothing after he has met his own stone
const BALL := 20.0  ## his size when curled up
const TRIP := 17.0  ## how close to the chain his edge has to come
const REACH := 98.0  ## of a reap
const WEDGE := 1.15  ## half its angle
const HEAVE_UP := 48.0  ## room to leave him when he rights himself
const UNDER := 132.0  ## speed below the floor
const EAT := 0.05
const RIB := Vector2(30, 0)

enum { WALK, LEGS = 4, SWEEP, CURLED, BACK, DUG = 9, DEAD }  ## frames of isopod.png


class Arc:  ## a reap on its way
	var at: Vector2
	var way: Vector2
	var left: float
	var time: float


var plan: Array[StringName] = []
var path: RollPath
var plates: FlungPlates
var graves: Graves
var stone: Headstone
var cracked := 0.0
var pit: Graves.Grave  ## the one he is stuck in
var arcs: Array[Arc] = []
var bones: Array[WhaleBones] = []
var meal: WhaleBones
var grit := 0  ## how much more it takes to drive him off his meal
var rolls := 0
var digs := 0
var left_to_fly := 0.0
var hop := 0.0  ## height while he goes over
var way := Vector2.RIGHT
var goal := Vector2.ZERO
var turn := 0.0
var ripple := 0.0
var tips := 0
var ball: Sprite2D
var floor_marks := Node2D.new()
var lantern: PointLight2D
var glow: PointLight2D  ## on his belly while it shows
var _rumble := 0.0
var _split := false  ## the moult has given up its shell


func ready_up() -> void:
	title = "the Undertaker"
	boss = true
	max_hp = 4300.0
	cuts = [0.64, 0.3]
	hardens = false
	radius = 25.0
	weight = 900.0
	speed = 36.0
	touch = false
	pearls = 30
	death_time = 3.2
	hug_reach = 22.0
	hug_blast = 34.0
	timer = 1.9
	state = &"start"
	set_sprite("isopod", 11, Vector2(0, -14))
	sprite.frame = DUG
	ball = Art.sprite("isopod_ball", 9, true)
	ball.offset = Vector2(0, -14)
	ball.visible = false
	add_child(ball)
	floor_marks.material = Art.unlit()
	floor_marks.draw.connect(_draw_floor)
	world.fx.floor_layer.add_child(floor_marks)
	plates = FlungPlates.install(world, self)
	graves = Graves.install(world, self)
	stone = Headstone.install(world, self)
	var r := world.room.rect
	for side: float in [1.0, -1.0]:
		var b := WhaleBones.new()
		b.side = side
		b.position = Vector2(r.position.x + 2.0 if side > 0.0 else r.end.x - 2.0, r.get_center().y)
		world.fx.decal_layer.add_child(b)
		bones.append(b)
	lantern = world._add_light(self, Color("f0a850"), 0.8, 0.9)
	glow = world._add_light(self, Color("f9aaa2"), 0.6, 0.45)
	glow.enabled = false


func think(dt: float) -> void:
	timer -= dt
	velocity = Vector2.ZERO
	_tick_arcs(dt)
	cracked = maxf(0.0, cracked - dt)
	var d := to_player()
	match state:
		&"start":  # a mound of silt that turns out to have legs
			sprite.frame = DUG
			if randf() < dt * 14.0:
				world.fx.burst(global_position + Vector2(randf_range(-26, 26), 4), Color("9a8a74"), 2, 50.0)
			if timer <= 0.0:
				_come_out(false)
				_rest(0.6)
		&"walk":
			face(d)
			_scuttle(d)
			if timer <= 0.0:
				_next()
		&"stalk":  # patient, and then not
			face(d)
			velocity = path_dir() * 165.0
			animate(WALK, 4, 16.0)
			if d.length() < 62.0 or timer <= 0.0:
				_reap()
		&"reap":
			if arcs.is_empty() and timer <= 0.0:
				_rest(0.35)
		&"curl":
			_curl()
		&"roll":
			_roll(dt)
		&"dizzy":
			animate(WALK, 4, 3.0)
			if timer <= 0.0:
				_rest(0.1)
		&"flip":
			_fly_over(dt)
		&"back":
			sprite.frame = BACK + int(age * 16.0) % 2
			if timer <= 0.45 and timer + dt > 0.45:
				warning = world.fx.warn_circle(global_position, HEAVE_UP, 1.0)
			if timer <= 0.0:
				_climb_out()
				enter(&"right", 0.55)
				Sfx.play(&"curl", 0.05, -3.0, 1.2)
		&"right":
			sprite.frame = CURLED
			hop = 12.0 * sin(clampf(1.0 - timer / 0.55, 0.0, 1.0) * PI)
			if timer <= 0.0:
				hop = 0.0
				world.shake(4.0)
				world.fx.burst(global_position, Art.CREAM, 16, 150.0)
				world.fx.ring(global_position, HEAVE_UP + 4.0, Art.CREAM, 0.25, 4.0)
				world.hurt_player_circle(global_position, HEAVE_UP - 2.0, title)
				world.bullets.ring(&"shot", global_position, 9 + 2 * phase, 100.0, to_player().angle() + 0.2, {source = title, life = 2.8, radius = 3.0})
				Sfx.play(&"boss_slam", 0.05, -3.0, 1.1)
				_rest(0.1)
		&"dig":
			sprite.frame = DUG
			if randf() < dt * 30.0:
				world.fx.burst(global_position + Vector2(randf_range(-28, 28), 4), Color("9a8a74"), 2, 70.0)
			if timer <= 0.0:
				_go_under()
		&"under":
			_swim(dt)
		&"rise":
			global_position = goal
			if timer <= 0.0:
				_come_out(true)
		&"up":  # stuck half way out for a moment
			sprite.frame = DUG if timer > 0.45 else LEGS
			if timer <= 0.0:
				if digs > 0:
					enter(&"dig", 0.35)
				else:
					_rest(0.2)
		&"spade":  # throws silt about, and holes open elsewhere
			sprite.frame = LEGS if int(age * 8.0) % 2 else SWEEP
			if randf() < dt * 30.0:
				world.fx.burst(global_position + Vector2(randf_range(-28, 28), 4), Color("9a8a74"), 2, 90.0)
			if timer <= 0.0:
				_rest(0.1)
		&"stone":
			sprite.frame = LEGS
			face(d)
			if timer <= 0.0:
				sprite.frame = SWEEP
				stone.throw()
				squash(-0.16)
				Sfx.play(&"heave", 0.0, 0.0, 0.7)
				_rest(0.55)
		&"shed":
			sprite.frame = LEGS
			sprite.position.x = sin(age * 60.0) * 1.5
			if timer <= 0.0:
				_fling()
		&"stagger":
			animate(WALK, 4, 2.0)
			if timer <= 0.0:
				_rest(0.1)
		&"hungry":
			_go_eat()
		&"eat":
			_eat(dt)
		&"moult":
			_moult()


## Shuffles after the diver, never quite in a hurry.
func _scuttle(d: Vector2) -> void:
	var gap := d.length()
	if gap > 84.0:
		velocity = path_dir() * speed * [1.0, 1.25, 1.7][phase - 1]
	elif gap < 58.0:
		velocity = -d.normalized() * speed * 0.6
	animate(WALK, 4, 6.0 if velocity else 3.0)


func _rest(seconds: float) -> void:
	attacking = false
	collision_mask = 1
	enter(&"walk", seconds + [0.6, 0.35, 0.2][phase - 1])


func _next() -> void:
	attacking = true
	if plan.is_empty():
		match phase:
			1: plan.assign([&"stone", &"roll", &"reap", &"graves", &"roll", &"burrow", &"reap"])
			2: plan.assign([&"stone", &"roll", &"shed", &"bugs", &"reap", &"graves", &"roll", &"burrow"])
			3: plan.assign([&"stone", &"roll", &"reap", &"eat", &"graves", &"roll", &"shed", &"burrow"])
	match plan.pop_front():
		&"roll":
			world._hint(&"boss_trip", "Leave the anchor in the floor and hold the chain tight across his path")
			rolls = 2 if phase == 3 else 1
			_wind_up(0.85)
			if phase == 3 and plates.list.is_empty():  # what little he has left flies off with him
				for i in 4:
					plates.fling(path.heading().angle() + (i - 1.5) * 0.9 + PI, 150.0)
		&"stone":
			if stone.state != Headstone.GONE:
				_next()
				return
			enter(&"stone", [0.8, 0.72, 0.65][phase - 1])
			stone.heave(lead(0.35), [60.0, 64.0, 68.0][phase - 1], timer)
			world._hint(&"boss_headstone", "Chained to a stone? Hit it three times, or let him roll into it")
			Sfx.play(&"grave", 0.0, 0.0, 1.3)
		&"reap":
			enter(&"stalk", 1.3)
		&"graves":
			var want: int = [2, 2, 3][phase - 1] - graves.open_ones().size()
			if want <= 0 or stone.chained:  # no digging round someone who can't get away
				_next()
				return
			graves.dig(want)
			world._hint(&"boss_grave", "Stand behind an open grave and let him roll into it")
			enter(&"spade", 0.9)
			Sfx.play(&"grave", 0.0)
		&"burrow":
			digs = phase
			enter(&"dig", 0.6)
			Sfx.play(&"dig")
		&"shed":
			enter(&"shed", 0.55)
			Sfx.play(&"shed", 0.0, -4.0, 0.8)
		&"bugs":
			_call_young()
			_rest(0.3)
		&"eat":
			if hp > max_hp * (cuts[1] - 0.02):
				_next()
				return
			world._hint(&"boss_meal", "Hit him hard before he reaches the bones")
			meal = bones[0] if bones[0].position.distance_to(global_position) < bones[1].position.distance_to(global_position) else bones[1]
			grit = 2
			enter(&"hungry", 5.0)
			world.fx.text(global_position + Vector2(0, -52), "Hungry", Art.CORAL, 10, 1.2)
			Sfx.play(&"clam_open", 0.0, -2.0, 0.6)


# ----------------------------------------------------------------------- the roll
func _wind_up(seconds: float) -> void:
	_drop_path()
	var from := _clear_spot(global_position)
	var to := lead(0.3)
	path = RollPath.lay(world, from, from.direction_to(to), phase + 1, BALL, 130.0)
	path.wide = BALL * 1.9
	path.seen = 3 if phase == 1 else 2
	enter(&"curl", seconds)
	set_meta("wind", seconds)
	way = path.heading()
	collision_mask = 0
	Sfx.play(&"curl")


## The nearest place where the ball has room to turn.
func _clear_spot(at: Vector2) -> Vector2:
	if not RollPath._blocked(world, at, BALL):
		return at
	for ring in range(1, 16):
		for i in 16:
			var p := at + Vector2.from_angle(i * TAU / 16.0) * ring * 5.0
			if not RollPath._blocked(world, p, BALL):
				return p
	return world.room.rect.get_center()


func _curl() -> void:
	var k := 1.0 - timer / float(get_meta("wind", 0.85))
	sprite.frame = CURLED
	global_position = global_position.lerp(path.here, 0.12)
	path.fill = clampf(k, 0.0, 1.0)
	face(way)
	if timer <= 0.0:
		global_position = path.here
		enter(&"roll", 9.0)
		_rumble = 0.0
		world.shake(2.0)
		Sfx.play(&"heave", 0.0, -2.0, 0.5)


func _pace() -> float:
	return [300.0, 335.0, 370.0][phase - 1]


func _roll(dt: float) -> void:
	var before := global_position
	way = path.heading()
	var pace := _pace()
	if path.leg == path.points.size() - 2:  # runs out of breath on the last stretch
		pace *= clampf(path.here.distance_to(path.points[-1]) / 70.0, 0.35, 1.0)
	var met := path.advance(pace * dt)
	global_position = path.here
	turn += pace * dt / 22.0 * signf(way.x if way.x else 1.0)
	_rumble -= dt
	if _rumble <= 0.0:
		_rumble = 0.8
		Sfx.play(&"ball_roll", 0.0, -3.0)
	if randf() < dt * 40.0:
		world.fx.burst(global_position + Vector2(0, 6), Color(Art.CREAM, 0.6), 2, 60.0)
	var hole := graves.swallows(before, global_position)
	if hole:
		_fall_in(hole)
		return
	if stone.met(before, global_position, BALL):
		_crack_plates()
	if RollPath.tripped(world, global_position, way, TRIP):
		tip(way)
		return
	world.hurt_player_segment(before, global_position, BALL - 3.0, title)
	world.smash_props(global_position, BALL)
	if met:
		_bounce(before)
	if path.done():
		_drop_path()
		rolls -= 1
		if rolls > 0:
			_wind_up(0.72)
			return
		attacking = false
		enter(&"dizzy", 1.2)
		world.fx.text(global_position + Vector2(0, -50), "Dizzy", Art.SILVER, 10, 0.9)


func _bounce(before: Vector2) -> void:
	var at := global_position + (global_position - before).normalized() * BALL
	world.shake(3.5)
	world.fx.burst(at, Art.CREAM, 14, 150.0, {dir = path.heading(), spread = 2.2})
	world.fx.ring(at, 20.0, Art.CREAM, 0.2, 3.0)
	if world.room.rect.grow(-4.0).has_point(at):  # a pillar: it cracks, and holds
		world.fx.burst(at, Art.SILVER, 10, 90.0, {size = 3.0})
		world.fx.decal(at, Color(Art.INK, 0.5))
	Sfx.play(&"boss_slam", 0.08, -4.0, 1.1)
	var n := 3 + phase  # splinters out of the wall
	var out := path.heading() if not path.done() else -way
	for i in n:
		world.bullets.fire(&"shot", at + out * 6.0, out.rotated((i - (n - 1) / 2.0) * 0.42) * randf_range(92.0, 112.0), {source = title, life = 2.6, radius = 3.0})


func _drop_path() -> void:
	if is_instance_valid(path):
		path.finish()
	path = null


## His own stone. He rolls on, but what holds him together doesn't.
func _crack_plates() -> void:
	cracked = CRACKED
	world.hitstop(0.12)
	world.shake(6.0)
	world.fx.burst(global_position, Art.CREAM, 26, 210.0, {size = 4.0})
	world.fx.text(global_position + Vector2(0, -58), "PLATES CRACKED", Art.GOLD, 20, 1.3)
	Sfx.play(&"moult", 0.0, 0.0, 1.4)


## Over he goes.
func tip(over: Vector2) -> void:
	_drop_path()
	arcs.clear()
	rolls = 0
	tips += 1
	attacking = false
	way = over.normalized()
	left_to_fly = minf(42.0, _room_ahead(way, 42.0))
	enter(&"flip", 0.5)
	hop = 0.0
	world.hitstop(0.14)
	world.shake(6.0)
	world.charge(0.06)
	Sfx.play(&"trip", 0.0, 2.0, 0.7)
	world.fx.disc(global_position, 26.0, Color.WHITE, 0.14)
	world.fx.ring(global_position, 60.0, Art.GOLD, 0.35, 4.0)
	world.fx.burst(global_position, Art.GOLD, 18, 180.0, {size = 3.0})
	world.fx.text(global_position + Vector2(0, -58), "TIPPED", Art.GOLD, 20, 1.2)


## Straight into a hole of his own digging. He is a good fit.
func _fall_in(hole: Graves.Grave) -> void:
	_drop_path()
	rolls = 0
	tips += 1
	attacking = false
	pit = hole
	hop = 0.0
	global_position = hole.at + Vector2(0, 1)
	enter(&"back", [4.2, 4.0, 3.7][phase - 1] * STUN)
	world.hitstop(0.16)
	world.shake(7.0)
	world.charge(0.08)
	Sfx.play(&"flip", 0.0)
	Sfx.play(&"boss_slam", 0.0, 0.0, 0.7)
	world.fx.disc(global_position, 28.0, Color.WHITE, 0.14)
	world.fx.ring(global_position, 70.0, Art.GOLD, 0.4, 5.0)
	world.fx.burst(global_position, Color("9a8a74"), 34, 190.0, {size = 3.0})
	world.fx.burst(global_position, Art.GOLD, 16, 170.0, {size = 3.0})
	world.fx.text(global_position + Vector2(0, -58), "BURIED", Art.GOLD, 20, 1.3)


## The hole goes with him.
func _climb_out() -> void:
	if pit:
		graves.fill(pit)
	pit = null


func _room_ahead(dir: Vector2, most: float) -> float:
	var d := 0.0
	while d < most and not RollPath._blocked(world, global_position + dir * (d + 4.0), 15.0):
		d += 4.0
	return d


func _fly_over(dt: float) -> void:
	if timer <= 0.26 and timer + dt > 0.26:  # its thump falls on the landing
		Sfx.play(&"flip", 0.0)
	var k := clampf(1.0 - timer / 0.5, 0.0, 1.0)
	hop = 30.0 * sin(k * PI)
	var go := minf(left_to_fly, 84.0 * dt)
	left_to_fly -= go
	global_position += way * go
	turn += dt * 13.0 * signf(way.x if way.x else 1.0)
	if timer > 0.0:
		return
	hop = 0.0
	enter(&"back", [3.2, 3.0, 2.7][phase - 1] * STUN)
	if phase > 1:  # the young hurry to him
		_call_young()
	world.shake(5.0)
	world.fx.burst(global_position, Art.CREAM, 22, 170.0)
	world.fx.ring(global_position, 46.0, Art.CREAM, 0.3, 4.0)
	Sfx.play(&"boss_slam", 0.0, 0.0, 0.8)


# ------------------------------------------------------------------------- reaping
func _reap() -> void:
	var n: int = 2 if phase < 3 else 3
	sprite.frame = LEGS
	enter(&"reap", 0.75 + 0.42 * (n - 1) + 0.3)
	Sfx.play(&"whistle", 0.0, -9.0, 0.6)
	_mark_arc(0.75)
	for i in n - 1:  # the next one is on the floor before this one has landed
		world.later(0.1 + 0.42 * i, _follow_up.bind(0.65 + 0.42))


func _follow_up(time: float) -> void:
	if state == &"reap" and dying < 0.0:
		_mark_arc(time)


func _mark_arc(time: float) -> void:
	var a := Arc.new()
	a.way = global_position.direction_to(world.player.global_position if arcs.is_empty() else lead(0.5))
	a.at = global_position + a.way * (10.0 if arcs.is_empty() else 24.0)  # he steps into each one
	a.time = time
	a.left = time
	arcs.append(a)


func _tick_arcs(dt: float) -> void:
	for a: Arc in arcs.duplicate():
		a.left -= dt
		if a.left > 0.0:
			continue
		arcs.erase(a)
		face(a.way)
		sprite.frame = SWEEP
		squash(-0.14)
		global_position = _clear_step(a.at)
		world.shake(3.0)
		Sfx.play(&"heave", 0.08, 0.0, 0.8)
		for i in 9:
			var dir := a.way.rotated(lerpf(-WEDGE, WEDGE, i / 8.0))
			world.fx.burst(a.at + dir * REACH * 0.85, Art.CREAM, 3, 110.0, {dir = dir.orthogonal(), spread = 0.8})
			world.fx.streak(a.at + dir * 26.0, a.at + dir * REACH, Color(Art.CREAM, 0.7), 0.16, 4.0)
		var d := world.player.global_position - a.at
		if d.length() < REACH and (absf(a.way.angle_to(d)) < WEDGE or d.length() < 20.0):
			world.player.take_hit(a.at, title)
	if state == &"reap" and not arcs.is_empty() and arcs[0].left < arcs[0].time - 0.2:
		sprite.frame = LEGS


func _clear_step(at: Vector2) -> Vector2:
	return at if not RollPath._blocked(world, at, 14.0) else global_position


# ---------------------------------------------------------------------- under the silt
func _go_under() -> void:
	gone = true
	collision_mask = 0
	digs -= 1
	ripple = 0.0
	enter(&"under", randf_range(0.9, 1.4))
	world.fx.burst(global_position, Color("9a8a74"), 24, 130.0)
	world.fx.decal(global_position, Color(Art.INK, 0.5))


func _swim(dt: float) -> void:
	var to := lead(0.2)
	global_position = global_position.move_toward(to, UNDER * [1.0, 1.1, 1.25][phase - 1] * dt)
	ripple -= dt
	if ripple <= 0.0:
		ripple = 0.12
		world.fx.ring(global_position, 24.0, Color(Art.CREAM, 0.6), 0.4, 1.0)
		world.fx.burst(global_position, Color("9a8a74"), 2, 40.0)
	if timer <= 0.0:
		var r := world.room.rect  # not half inside a wall
		goal = _clear_spot(lead(0.35).clamp(r.position + Vector2(38, 34), r.end - Vector2(38, 14)))
		enter(&"rise", 0.8)
		warning = world.fx.warn_circle(goal, 42.0, 0.8)
		Sfx.play(&"dig", 0.0, 0.0, 1.2)


func _come_out(bites: bool) -> void:
	gone = false
	squash(-0.3)
	world.shake(5.0)
	Sfx.play(&"boss_slam", 0.05, 0.0, 0.9)
	world.fx.ring(global_position, 46.0, Art.CREAM, 0.3, 4.0)
	world.fx.burst(global_position, Color("9a8a74"), 34, 190.0, {size = 3.0})
	if bites:
		world.hurt_player_circle(global_position, 41.0, title)
		world.bullets.ring(&"shot", global_position, 9 + 2 * phase, 98.0, to_player().angle() + 0.2, {source = title, life = 2.8, radius = 3.0})
		enter(&"up", 0.7 if digs > 0 else 1.0)


# ----------------------------------------------------------------- plates and young
func _fling() -> void:
	var n: int = [0, 5, 6][phase - 1]
	var first := to_player().angle()
	for i in n:
		plates.fling(first + (i - n / 2) * TAU / n * 0.8, 170.0)
	Sfx.play(&"shed")
	world.shake(2.5)
	_rest(0.7)


func _call_young() -> void:
	if helpers_alive() >= 3:
		return
	Sfx.play(&"whistle", 0.0, -4.0, 0.8)
	var r := world.room.rect
	for side: float in [-1.0, 1.0]:
		var x := r.position.x + 20.0 if side < 0.0 else r.end.x - 20.0
		var e: Pillbug = world.spawn(&"pillbug", world.room.nearest_fit(Vector2(x, r.get_center().y + randf_range(-70, 70)), 9.0), {no_drop = true})
		e.parent = self
		helpers.append(e)
	world._hint(&"boss_bug", "Hit the little ones to kick them at him")


## One of his own, at speed.
func bumped(at: Vector2) -> void:
	if dying >= 0.0:
		return
	var firm := state in [&"roll", &"curl", &"flip", &"back", &"moult", &"start"]
	hurt(Hit.new(&"blast", 30.0 * world.terrain.power(), at.direction_to(global_position), 0.0, at))
	world.fx.ring(global_position, 44.0, Art.GOLD, 0.3, 3.0)
	world.shake(3.0)
	Sfx.play(&"hit_heavy", 0.0, 0.0, 0.8)
	if firm or dying >= 0.0:
		return
	_stagger(1.1)


func _stagger(seconds: float) -> void:
	arcs.clear()
	attacking = false
	meal = null
	enter(&"stagger", seconds * STUN)
	world.fx.text(global_position + Vector2(0, -52), "Staggered", Art.GOLD, 10, 0.9)


# ------------------------------------------------------------------- the last phase
func _go_eat() -> void:
	var to := meal.position + Vector2(meal.side * RIB.x, 0)
	face(meal.position - global_position)
	velocity = global_position.direction_to(to) * 64.0
	if not world.room.line_clear(global_position, to):
		var steps := world.room.downhill(world.room.flood(world.room.nearest_fit(to, 8.0)), global_position)
		velocity = steps * 64.0 if steps else velocity
	animate(WALK, 4, 11.0)
	if global_position.distance_to(to) < 12.0:
		enter(&"eat", 1.5)
		Sfx.play(&"bite", 0.0, 0.0, 0.7)
	elif timer <= 0.0:
		_rest(0.2)


func _eat(dt: float) -> void:
	sprite.frame = LEGS if int(age * 7.0) % 2 else SWEEP
	if randf() < dt * 16.0:
		world.fx.burst(meal.position + Vector2(meal.side * 18.0, randf_range(-20, 20)), Art.CREAM, 3, 70.0)
	if timer > 0.0:
		return
	hp = minf(max_hp * cuts[1], hp + max_hp * EAT)
	meal.gnawed = minf(3.0, meal.gnawed + 1.0)
	meal.queue_redraw()
	meal = null
	world.fx.ring(global_position, 50.0, Art.MINT, 0.4, 3.0)
	world.fx.text(global_position + Vector2(0, -52), "Fed", Art.MINT, 10, 1.0)
	Sfx.play(&"drink")
	_rest(0.3)


func _moult() -> void:
	sprite.frame = CURLED if timer > 0.7 else LEGS
	sprite.position.x = sin(age * 70.0) * 2.0
	if randf() < 0.3:
		world.fx.burst(global_position + Vector2(randf_range(-26, 26), randf_range(-24, 6)), Art.CREAM, 1, 60.0)
	if timer < 0.7 and not _split:
		_split = true
		var from := global_position
		var out := -to_player().normalized()
		var shell: UndertakerShell = world.spawn(&"undertaker_shell", _clear_spot(from), {no_drop = true, instant = true})
		shell.graves = graves
		helpers.append(shell)
		global_position = _clear_spot(from + out * _room_ahead(out, 48.0))
		squash(-0.3)
		world.shake(5.0)
		world.fx.burst(from, Art.CREAM, 30, 190.0, {size = 4.0})
		world.fx.ring(from, 70.0, Art.CREAM, 0.4, 4.0)
	if timer <= 0.0:
		_rest(0.2)


# --------------------------------------------------------------------------- blows
func on_phase(n: int) -> void:
	plan.clear()
	_drop_path()
	arcs.clear()
	plates.clear()
	graves.fill_all()
	stone.clear()
	cracked = 0.0
	pit = null
	world.fx.cancel(warning)
	hop = 0.0
	gone = false
	meal = null
	world.shake(4.0)
	world.fx.ring(global_position, 110.0, Art.CREAM, 0.5, 4.0)
	if n == 3:
		collision_mask = 0
		attacking = true
		_split = false
		enter(&"moult", 1.6)
		Sfx.play(&"moult")
	elif state not in [&"back", &"flip"]:
		plan.assign([&"shed", &"roll", &"bugs"])
		_rest(0.3)
	else:
		if state == &"flip":
			enter(&"back", 2.4 * STUN)
		plan.assign([&"shed", &"roll", &"bugs"])


func open_wide() -> bool:
	return state == &"back"


## Curled up there is nothing to get at, not even for the whale.
func shut() -> bool:
	return state in [&"curl", &"roll"]


func hurt(hit: Hit) -> bool:
	if dying >= 0.0 or gone:
		return false
	if shut():
		if hit.kind not in [&"burn", &"chain", &"bolt"]:
			world.fx.burst(hit.from.lerp(global_position, 0.75) + Vector2(0, -8), Art.SILVER, 8, 130.0)
			Sfx.play(&"clank", 0.08, 4.0)
		return false
	var soft := phase == 3 or not plates.list.is_empty()
	if open_wide():
		hit.damage *= BELLY
	elif hit.kind != &"whale" and cracked <= 0.0:  # nothing stops the whale
		hit.damage *= BARE if soft else PLATES
	hit.damage *= TOUGH[phase - 1]
	var heavy := hit.heave or hit.kind in [&"slam", &"whale"]
	var solid: bool = heavy or (hit.kind in [&"throw", &"haul"] and world.player.anchor.swing >= 0.72)
	if not super(hit):
		return false
	if dying >= 0.0:
		return true
	if not open_wide() and not soft and cracked <= 0.0 and hit.kind not in [&"burn", &"chain", &"bolt"]:
		world.fx.burst(hit.from.lerp(global_position, 0.75) + Vector2(0, -8), Art.SILVER, 5, 110.0)
		Sfx.play(&"clank", 0.08, 4.0)
	if state == &"dizzy" and hit.kind == &"slam":
		tip(hit.dir if hit.dir != Vector2.ZERO else hit.from.direction_to(global_position))
	elif state in [&"hungry", &"eat"] and solid:
		grit -= 2 if heavy else 1
		if grit <= 0:
			_stagger(1.3)
	return true


func can_shrug() -> bool:
	return state in [&"walk", &"stalk", &"reap", &"hungry", &"eat", &"shed"]


## Unfolds the legs at whoever is too close.
func on_shrug() -> void:
	squash(-0.2)


func die(hit: Hit) -> void:
	if dying >= 0.0:
		return
	_drop_path()
	arcs.clear()
	plates.clear()
	graves.fill_all()
	stone.clear()
	cracked = 0.0
	pit = null
	hop = 0.0
	gone = false
	super(hit)
	_split = false


## Tries to curl up, spins like a dropped coin, falls open on his back. The legs fold one after
## another, the lamp gutters, and the floor takes him.
func go_down(dt: float) -> void:
	if dying < 1.15:
		state = &"flip"
		turn += dt * lerpf(22.0, 5.0, dying / 1.15) * (1.0 if way.x >= 0.0 else -1.0)
		hop = 12.0 * absf(sin(dying * 9.0)) * (1.0 - dying / 1.15)
		if randf() < dt * 14.0:  # his plates let go of him
			var at := global_position + Vector2(randf_range(-20, 20), -14)
			world.fx.burst(at, Art.CREAM, 6, 170.0, {size = 4.0})
			world.shake(2.0)
			Sfx.play(&"clank", 0.2, -2.0, 1.5 - dying * 0.6)
		return
	if not _split:
		_split = true
		hop = 0.0
		state = &"back"
		world.shake(6.0)
		world.fx.burst(global_position, Art.CREAM, 26, 190.0)
		world.fx.ring(global_position, 60.0, Art.CREAM, 0.4, 4.0)
		Sfx.play(&"boss_slam", 0.0, 0.0, 0.7)
	if dying < 2.3:
		sprite.frame = BACK + int(age * lerpf(12.0, 2.5, (dying - 1.15) / 1.15)) % 2
	elif sprite.frame != DEAD:
		sprite.frame = DEAD
		Sfx.play(&"bell", 0.0, 0.0, 0.5)
		world.fx.text(global_position + Vector2(0, -44), "Laid to rest", Art.CREAM, 10, 1.6)
	if dying > 1.6 and randf() < dt * 40.0:
		world.fx.burst(global_position + Vector2(randf_range(-34, 34), randf_range(-6, 10)), Color("9a8a74"), 2, 26.0, {life = 0.8})
	lantern.energy = 0.8 * maxf(0.0, 1.0 - (dying - 1.2) / 1.3) * (0.6 + 0.4 * absf(sin(age * 23.0)))


func on_death() -> void:
	plates.remove()
	graves.remove()
	stone.remove()
	floor_marks.queue_free()


# ------------------------------------------------------------------------- drawing
func _move(motion: Vector2) -> void:
	if state in [&"walk", &"stalk", &"hungry"]:
		super(motion)


func _paint() -> void:
	super()
	var round_now := state in [&"roll", &"flip"]
	var buried := gone and dying < 0.0
	ball.visible = round_now and not buried
	sprite.visible = not round_now and not buried
	sprite.position.y = -hop
	ball.position = Vector2(sprite.position.x, -hop)
	ball.frame = posmod(int(turn / TAU * 8.0), 8)
	var from: ShaderMaterial = sprite.material
	for k: String in ["flash", "tint"]:
		(ball.material as ShaderMaterial).set_shader_parameter(k, from.get_shader_parameter(k))
	for s: Sprite2D in [sprite, ball]:
		(s.material as ShaderMaterial).set_shader_parameter("rim", Art.SILVER if shut() and dying < 0.0 else Color(0, 0, 0, 0))
	var pale := Color(1.16, 1.13, 1.2) if phase == 3 and dying < 0.0 and (_split or state != &"moult") else Color.WHITE
	sprite.modulate = pale
	ball.modulate = pale
	lantern.enabled = not buried
	glow.enabled = state == &"back" and dying < 2.3
	if state == &"back" and dying < 0.0:
		sprite.position.x += sin(age * 22.0) * 1.2
	elif velocity != Vector2.ZERO:  # sways on all those legs
		sprite.position += Vector2(sin(age * 7.0) * 1.2, -absf(sin(age * 7.0)) * 1.4)
	floor_marks.queue_redraw()
	queue_redraw()


func _draw() -> void:
	if gone and dying < 0.0:
		return
	var k := 1.0 - hop / 70.0
	draw_set_transform(Vector2(0, 6), 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, (22.0 if ball.visible else 36.0) * k, Color(Art.INK, 0.5))
	draw_set_transform(Vector2.ZERO)
	if state in [&"dizzy", &"stagger"]:  # little lights going round his head
		for i in 4:
			var a := age * 5.0 + i * TAU / 4.0
			draw_rect(Rect2(Vector2((-31.0 if sprite.flip_h else 31.0) + cos(a) * 15.0, -38.0 + sin(a) * 4.0).round(), Vector2(3, 3)), Art.GOLD)
	if cracked > 0.0:  # pieces hanging off him, fewer as they set again
		for i in ceili(cracked * 1.6):
			var a := i * 2.4 + age * 1.5
			draw_rect(Rect2((Vector2(cos(a) * 34.0, -14.0 + sin(a) * 18.0 - hop)).round(), Vector2(5, 4)), Art.CREAM if i % 2 else Art.SILVER)
	if state == &"back" and dying < 0.0:  # how long he stays down
		var share := clampf(timer / ((4.2 if pit else 3.2) * STUN), 0.0, 1.0)
		draw_rect(Rect2(-18, 24, 36, 3), Color(Art.INK, 0.8))
		draw_rect(Rect2(-17, 25, roundf(34.0 * share), 1), Art.GOLD)


func _draw_floor() -> void:
	for a in arcs:
		var k := 1.0 - a.left / a.time
		_wedge(a, REACH, Color(Art.RED, 0.15))
		_wedge(a, REACH * k, Color(Art.RED, 0.24))
		var rim := PackedVector2Array([a.at])
		for i in 17:
			rim.append(a.at + a.way.rotated(lerpf(-WEDGE, WEDGE, i / 16.0)) * REACH)
		rim.append(a.at)
		floor_marks.draw_polyline(rim, Color(Art.RED, 0.8), 1.0)


func _wedge(a: Arc, r: float, tone: Color) -> void:
	if r < 2.0:
		return
	var pts := PackedVector2Array([a.at])
	for i in 17:
		pts.append(a.at + a.way.rotated(lerpf(-WEDGE, WEDGE, i / 16.0)) * r)
	floor_marks.draw_colored_polygon(pts, tone)


# ------------------------------------------------------------------------ for the bot
func peril(at: Vector2) -> float:
	var d := plates.peril(at) + graves.peril(at)
	if is_instance_valid(path):
		d += path.peril(at, _pace(), 1.0 if state == &"roll" else 0.7)
	for a in arcs:
		var off := at - a.at
		if off.length() < REACH + 9.0 and (absf(a.way.angle_to(off)) < WEDGE + 0.14 or off.length() < 30.0):
			d += 1.7
	if gone and at.distance_to(global_position) < 40.0:
		d += 0.8
	for h: Variant in helpers:
		if is_instance_valid(h) and h is UndertakerShell and is_instance_valid(h.path):
			d += h.path.peril(at, UndertakerShell.PACE, 0.9)
	return d


func advice(p: Player) -> Dictionary:
	var here := p.global_position
	if state in [&"curl", &"roll"] and is_instance_valid(path):
		return _set_a_trap(p)
	if gone:
		return {stand = here, wait = true, pull = 0.3}
	if state in [&"walk", &"spade", &"up", &"stone"] and stone.standing():
		if stone.chained and stone.left < Headstone.STANDS - 4.0:  # he isn't coming; break it
			return {at = stone.at, stand = stone.at + stone.at.direction_to(here) * 70.0, must = true}
		var behind := stone.at + global_position.direction_to(stone.at) * 40.0  # keep it between the two of us
		if global_position.distance_to(stone.at) < 190.0 and world.room.fits(behind, 7.0) and here.distance_to(behind) < 150.0:
			return {stand = behind, pull = 1.7}
	if state in [&"walk", &"spade", &"up"]:  # and so is a grave
		for g in graves.open_ones():
			var far := global_position.distance_to(g.at)
			if far > 40.0 and far < 135.0:
				var stand := g.at + global_position.direction_to(g.at) * 46.0
				if world.room.fits(stand, 7.0) and here.distance_to(stand) < 130.0:
					return {stand = stand, pull = 1.7}
	if state == &"dizzy":  # a slam tips him too
		return {at = global_position, stand = global_position + global_position.direction_to(here) * 90.0, zip = true}
	return {}


## The cheapest place to stand with the chain across one of the stretches he has yet to roll.
func _set_a_trap(p: Player) -> Dictionary:
	var here := p.global_position
	var iron := p.anchor
	var until := maxf(0.0, timer) if state == &"curl" else 0.0
	var best := {}
	var least := INF
	for i in range(path.leg, path.points.size() - 1):
		var a := path.here if i == path.leg else path.points[i]
		var b := path.points[i + 1]
		var along := a.direction_to(b)
		var long := a.distance_to(b)
		if iron.state == Anchor.STUCK and iron.taut():
			var x: Variant = Geometry2D.segment_intersects_segment(a, b, here, iron.global_position)
			if x != null and absf(here.direction_to(iron.global_position).cross(along)) > 0.5:
				return {stand = here, plant = true, wait = true, pull = 0.6}
		for share: float in [0.3, 0.55, 0.8]:
			var at := a + along * long * share
			var when := until + long * share / _pace()
			for side: float in [-1.0, 1.0]:
				var out := along.orthogonal() * side
				var stand := at + out * 46.0
				var walk := maxf(0.0, here.distance_to(stand) - 12.0) / 95.0
				if when < walk + 0.55 or not world.room.fits(stand, 6.0) or not world.room.line_clear(stand, stand - out * 104.0):
					continue
				if walk < least:
					least = walk
					best = {at = stand - out * 104.0, stand = stand, pull = 1.8, must = true, wait = here.distance_to(stand) > 22.0}
		until += long / _pace()
	return best
