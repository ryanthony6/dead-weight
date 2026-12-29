class_name Stargazer
extends Boss
## First of the Midnight's three, a barreleye fish with its eyes inside a glass forehead. Eyes ahead, it
## hunts with a cone of sight and the dome turns blows aside. Eyes up, it calls down shafts of light and
## sees nothing else: that is when to hit it, and enough solid blows crack the dome. It also remembers
## where you walked, and calls the light down along the way. Walk that way under its own belly. The stars
## it pins to the floor shield it once they are joined up, until one of them is knocked out.

const LIFT := Vector2(0, -16)
const DOME := Vector2(22, -10)  ## of the glass, from the middle of the sheet, facing right
const SIGHT := 235.0  ## how far it sees
const HALF := 0.3  ## half the angle of the cone
const NOTICE := 0.35  ## seconds in the cone until it has the diver
const DART := 430.0
const HEM := 21.0
const UP_TIMES := 1.6
const DAZED_TIMES := 2.0
const GLASS_TIMES := 0.5
const SHIELD_TIMES := 0.5  ## while its figure of stars is whole
const TAP_TIMES := 0.35  ## for a blow with no weight behind it
const GLASS := [6, 7, 7]  ## solid blows it takes to break the dome, per phase
const BELLY := Vector2(60, 42)  ## a shaft that falls this near its middle lands on it
const PACE := 14.0  ## px of walking between two marks on the trail
const SOLID := 0.72  ## swing behind a blow that counts against the dome
const TONE := Color("a6f0b4")

enum { UP, HALFWAY, AHEAD, WIDE, DIZZY, SHUT }  ## frames of barreleye_eyes.png

var plan: Array[StringName] = []
var gaze := 0.0  ## where it looks, as an angle
var turn := 1.0  ## which way the look travels
var hold := 0.0  ## the look rests before it swings back
var seen := 0.0  ## how long the diver has been in the light
var locks := 0  ## shafts still to come where they stand
var next_shaft := 0.0
var cracks := 0
var taps := 0  ## weak blows since it last looked for who was doing it
var way := 1.0
var spot := Vector2.ZERO  ## where it is swimming to
var aim := Vector2.RIGHT
var left := 0.0
var darts := 0
var pattern := 0
var odd := false  ## the slanting rows take turns
var steps: Array[Vector2] = []  ## the trail it remembers
var rest_step := 0.0  ## standing still leaves marks too
var across := Vector2.ZERO  ## for the bot: the far side of it
var track := Node2D.new()
var shafts: LightShafts
var strings: JellyStrings
var figure: Constellation
var eyes: Sprite2D
var glass: Sprite2D
var glow := Node2D.new()
var sheen: PointLight2D


func ready_up() -> void:
	title = "the Stargazer"
	boss = true
	max_hp = 3800.0
	cuts = [0.62, 0.3]
	radius = 27.0
	weight = 2000.0
	speed = 74.0
	touch = false
	flying = true
	pearls = 25
	death_time = 3.2
	hug_reach = 32.0
	hug_blast = 40.0
	hug_patience = 0.6
	timer = 2.6
	collision_mask = 0
	set_sprite("barreleye", 7, LIFT)
	sprite.modulate.a = 0.0
	glow.material = Art.unlit(true)
	glow.draw.connect(_draw_glow)
	add_child(glow)
	eyes = Art.sprite("barreleye_eyes", 6, false, false)
	glass = Art.sprite("barreleye_dome", 4, false, false)
	for s: Sprite2D in [eyes, glass]:
		s.offset = LIFT
		add_child(s)
	eyes.frame = SHUT
	sheen = world._add_light(self, TONE, 0.0, 0.8)
	shafts = LightShafts.install(world, title)
	shafts.retraced.connect(_own_light)
	track.material = Art.unlit(true)
	track.draw.connect(_draw_track)
	world.fx.floor_layer.add_child(track)
	strings = JellyStrings.install(world, title)
	figure = Constellation.install(world, title)


func tempo() -> float:
	return [1.0, 1.1, 1.2][phase - 1]


func inside(at: Vector2) -> Vector2:
	var r := world.room.rect.grow(-40.0)
	return at.clamp(r.position, r.end)


func think(dt: float) -> void:
	timer -= dt
	velocity = Vector2.ZERO
	_lock_on(dt)
	var d := to_player()
	match state:
		&"start":
			_arrive()
		&"swim":  # between two moves, looking half at you
			eyes.frame = HALFWAY
			_swim(dt)
			_look_to(d)
			if timer <= 0.0:
				_next()
		&"up_wind":
			eyes.frame = HALFWAY if timer > 0.22 else UP
			if timer <= 0.0:
				enter(&"up", [4.0, 4.0, 4.4][phase - 1])
				next_shaft = 0.1
		&"up":
			eyes.frame = UP
			sprite.offset.y = LIFT.y + sin(age * 2.4) * 2.0
			_call_down(dt)
			if timer <= 0.0:
				_rest(0.3)
		&"pin":  # eyes up, counting them out
			eyes.frame = HALFWAY if timer > 1.5 else UP
			_hover()
			if timer <= 0.0:
				_rest(0.1)
		&"look_wind":
			eyes.frame = HALFWAY if timer > 0.35 else AHEAD
			if timer <= 0.0:
				enter(&"look", [3.6, 3.8, 4.2][phase - 1])
		&"look":
			_look(dt)
			if timer <= 0.0 and locks <= 0:
				seen = 0.0
				_rest(0.2)
		&"flash":
			eyes.frame = WIDE
			_look_to(d)
			if timer <= 0.0:
				steps.clear()
				rest_step = 0.0
				enter(&"retrace", [2.5, 2.8, 3.1][phase - 1])
		&"retrace":
			eyes.frame = WIDE
			_hover()
			_look_to(d)
			_remember(dt)
			if timer <= 0.0:
				_play_back()
		&"replay":
			eyes.frame = UP
			_hover()
			next_shaft -= dt
			if next_shaft <= 0.0:  # and spits while it does
				next_shaft = 9.0
				_spit(d)
			if timer <= 0.0:
				steps.clear()
				_rest(0.1)
		&"lost":
			eyes.frame = DIZZY
			sprite.offset = LIFT + Vector2(sin(age * 24.0) * 2.0, 3.0)
			if timer <= 0.0:
				_rest(0.1)
		&"spit_wind":
			eyes.frame = WIDE
			_look_to(d)
			if timer <= 0.0:
				_spit(d)
				_rest(0.35)
		&"call":
			eyes.frame = SHUT
			if timer <= 0.0:
				strings.drift(34.0 + 6.0 * phase)
				_rest(0.2)
		&"dart_wind":
			eyes.frame = HALFWAY
			global_position -= aim * 14.0 * dt
			if timer <= 0.0:
				enter(&"dart", 3.0)
				Sfx.play(&"zip", 0.05, -1.0, 0.6)
		&"dart":
			_dart(dt)
		&"fade":  # last phase: gone from here, and there somewhere else
			eyes.frame = SHUT
			if timer <= 0.0:
				_come_back()
		&"dazed":
			eyes.frame = DIZZY
			sprite.offset = LIFT + Vector2(sin(age * 29.0) * 2.0, 5.0)
			if randf() < dt * 22.0:
				world.fx.burst(dome() + Vector2(randf_range(-8, 8), 0), TONE, 1, 60.0, {size = 3.0, life = 0.8})
			if timer <= 0.0:
				cracks = 0
				Sfx.play(&"eye_turn", 0.0, 0.0, 0.7)
				_rest(0.2)


## Black water. Two green eyes open in it, look up, and then down at the diver.
func _arrive() -> void:
	if age < 0.05:
		world.set_gloom(0.8, 0.5)
		_look_to(to_player())
	eyes.frame = SHUT if timer > 1.9 else (UP if timer > 1.0 else (HALFWAY if timer > 0.7 else WIDE))
	if (timer <= 1.9 and timer > 1.9 - 0.02) or (timer <= 1.0 and timer > 1.0 - 0.02):
		Sfx.play(&"eye_turn")
	if timer < 0.7:
		world.set_gloom(0.35, 0.8)
	if timer <= 0.0:
		world.shake(3.0)
		world.fx.ring(dome(), 100.0, TONE, 0.5, 4.0)
		Sfx.play(&"sight", 0.0, -2.0)
		_rest(0.3)


# ---------------------------------------------------------------- what comes next
func _rest(seconds: float) -> void:
	attacking = false
	sprite.rotation = 0.0
	sprite.offset = LIFT
	spot = _berth()
	enter(&"swim", seconds + 0.4 / tempo())


func _next() -> void:
	attacking = true
	if plan.is_empty():
		match phase:
			1: plan.assign([&"look", &"stars", &"up", &"dart", &"retrace", &"up", &"spit"])
			2: plan.assign([&"stars", &"look", &"up", &"dart", &"call", &"retrace", &"spit", &"up"])
			3: plan.assign([&"fade", &"stars", &"up", &"spit", &"fade", &"look", &"dart", &"call", &"retrace", &"up"])
	match plan.pop_front():
		&"up":
			pattern = (pattern + 1) % 2
			world._hint(&"boss_gaze", "Watch its eyes. While they look up it can't see you: hit it then")
			enter(&"up_wind", 0.5)
			Sfx.play(&"eye_turn")
		&"stars":
			strings.clear()  # one thing across the floor at a time
			figure.pin(3 + phase, [6.0, 7.0, 8.0][phase - 1])
			enter(&"pin", 1.7)
			world._hint(&"boss_constellation", "Joined up, its stars shield it. Knock one out with the anchor")
			Sfx.play(&"eye_turn")
		&"look":
			turn = 1.0 if randf() < 0.5 else -1.0
			gaze = to_player().angle() - turn * (1.15 if phase < 3 else PI / 2.0)
			hold = 0.0
			seen = 0.0
			enter(&"look_wind", 0.75)
			world._hint(&"boss_sight", "Don't stand in its light. Cross it fast, get behind it, or put a rock between")
			Sfx.play(&"eye_turn", 0.0, 0.0, 0.85)
		&"retrace":
			if figure.on():  # a trail needs the whole floor
				_next()
				return
			enter(&"flash", 0.5)
			across = global_position - global_position.direction_to(world.player.global_position) * 96.0
			world._hint(&"boss_retrace", "It remembers where you walk, and the light falls there. Never double back. Lead it under its own belly")
			Sfx.play(&"flash")
			world.fx.disc(dome(), 70.0, Color(TONE, 0.35), 0.3)
			world.fx.ring(dome(), 90.0, Color.WHITE, 0.35, 3.0)
		&"spit":
			enter(&"spit_wind", 0.5)
			Sfx.play(&"eye_turn", 0.0, -3.0, 1.3)
		&"call":
			if strings.list.size() >= 2 or figure.on():
				_next()
				return
			enter(&"call", 0.6)
			Sfx.play(&"sing", 0.0, -5.0, 0.6)
			world._hint(&"boss_string", "The anchor cuts a way through the jelly")
		&"dart":
			darts = [2, 3, 3][phase - 1]
			_aim_dart(0.76)
		&"fade":
			enter(&"fade", 0.7)
			gone = true
			Sfx.play(&"eye_turn", 0.0, -2.0, 0.6)


# ------------------------------------------------------------------- swimming
## A place to the diver's side, with room to look around.
func _berth() -> Vector2:
	var p := world.player.global_position
	var side := signf(global_position.x - p.x) if global_position.x != p.x else 1.0
	var at := inside(p + Vector2(side * 118.0, randf_range(-50.0, 50.0)))
	if absf(at.x - p.x) < 70.0:
		at = inside(p + Vector2(-side * 118.0, randf_range(-50.0, 50.0)))
	return at


func _swim(dt: float) -> void:
	var far := global_position.distance_to(spot)
	if far > 3.0:
		global_position = global_position.move_toward(spot, minf(speed * tempo() + far * 0.6, 190.0) * dt)
	sprite.frame = int(age * 6.0) % 4
	sprite.offset.y = LIFT.y + sin(age * 3.0) * 2.0


func _look_to(d: Vector2) -> void:
	gaze = d.angle()
	if absf(d.x) > 12.0:
		way = signf(d.x)


func dome() -> Vector2:
	return global_position + sprite.offset + Vector2(DOME.x * way, DOME.y)


# --------------------------------------------------------------------- eyes up
func _call_down(dt: float) -> void:
	sprite.frame = int(age * 3.0) % 4
	next_shaft -= dt
	if next_shaft > 0.0 or timer < 0.7:
		return
	if phase == 3 and not figure.on():
		if pattern == 0:
			_stripes()
			next_shaft = 1.05
		else:
			_noose()
			next_shaft = 1.5
		return
	# a scatter round the way they were going when it last saw them
	next_shaft = [0.5, 0.42, 0.42][phase - 1]
	var p := world.player.global_position
	shafts.drop(p + Vector2.from_angle(randf() * TAU) * randf_range(0.0, 16.0), 26.0, 0.8)
	shafts.drop(lead(0.6) + Vector2.from_angle(randf() * TAU) * randf_range(0.0, 16.0), 26.0, 0.8)
	var turned := randf() * TAU
	for i in 2:  # never on both sides of them at once
		shafts.drop(p + Vector2.from_angle(turned + i * 1.4) * randf_range(48.0, 76.0), 26.0, 0.8)


## Slanting rows across the room, and then the rows between them. The lanes left are wider than a diver.
func _stripes() -> void:
	odd = not odd
	var r := world.room.rect
	var p := world.player.global_position
	var y := r.position.y + 20.0
	while y < r.end.y - 6.0:
		var row := y - p.y
		for k in range(-4, 5):
			var x := p.x + (k + (0.5 if odd else 0.0)) * 96.0 + row * 0.5
			if absf(x - p.x) < 250.0:
				shafts.drop(Vector2(x, y), 23.0, 1.0)
		y += 40.0


## A ring with one way out, and then the middle of it.
func _noose() -> void:
	var p := world.player.global_position
	# the way out never faces a wall
	var tilt := p.angle_to_point(world.room.rect.get_center()) + randf_range(-0.6, 0.6) - TAU / 18.0
	for i in 9:
		if i > 1:
			shafts.drop(p + Vector2.from_angle(tilt + i * TAU / 9.0) * 66.0, 24.0, 1.0)
	shafts.drop(p, 40.0, 0.95, 0.4)


# ------------------------------------------------------------------ eyes ahead
func _look(dt: float) -> void:
	sprite.frame = int(age * 4.0) % 4
	var d := to_player()
	if phase == 3:  # both ways at once, and round it goes
		gaze += turn * 0.72 * dt
	elif hold > 0.0:
		hold -= dt
	else:
		gaze += turn * [1.0, 1.15][phase - 1] * dt
		if turn * angle_difference(d.angle(), gaze) > 0.95:
			turn = -turn
			hold = 0.25
	gaze = wrapf(gaze, -PI, PI)
	if absf(cos(gaze)) > 0.12 and phase < 3:
		way = signf(cos(gaze))
	if in_sight(world.player.global_position) and world.player.state != Player.DEAD and locks <= 0:
		if seen <= 0.0:
			seen = 0.0
			Sfx.play(&"sight", 0.0, -3.0)
		seen += dt
		if seen >= NOTICE:
			_notice()
	elif seen > 0.0:
		seen = maxf(0.0, seen - dt * 1.5)
	eyes.frame = WIDE if seen > 0.0 or locks > 0 else AHEAD


func in_sight(at: Vector2) -> bool:
	var d := at - global_position
	if d.length() > SIGHT or d.length() < 8.0:
		return false
	var off := absf(angle_difference(gaze, d.angle()))
	if phase == 3:
		off = minf(off, PI - off)
	return off < HALF and world.room.sees(global_position, at)


## It has them: three shafts, one after another, wherever they go.
func _notice() -> void:
	seen = 0.0
	locks = 3
	next_shaft = 0.0
	world.fx.text(world.player.global_position + Vector2(0, -30), "Seen", TONE, 10, 0.8)
	world.fx.ring(world.player.global_position, 26.0, TONE, 0.35, 3.0)


func _lock_on(dt: float) -> void:
	if locks <= 0 or state != &"look":
		return
	next_shaft -= dt
	if next_shaft <= 0.0:
		next_shaft = 0.5 / tempo()
		locks -= 1
		shafts.drop(lead([0.0, 0.15, 0.3][3 - locks - 1]), 27.0, 0.76)
		if locks == 0:
			seen = 0.0


# -------------------------------------------------------------------- retrace
func _hover() -> void:
	sprite.frame = int(age * 4.0) % 4
	sprite.offset.y = LIFT.y + sin(age * 2.4) * 2.0


func _remember(dt: float) -> void:
	var p := world.player.global_position
	rest_step += dt
	if steps.is_empty() or steps[-1].distance_to(p) >= PACE or rest_step > 0.5:
		if not steps.is_empty():  # a roll or a zip leaves the whole line
			var last := steps[-1]
			for i in range(1, int(last.distance_to(p) / PACE)):
				steps.append(last.move_toward(p, i * PACE))
		steps.append(p)
		rest_step = 0.0


## The light comes down where the diver went, in the same order.
func _play_back() -> void:
	var beat: float = [0.06, 0.052, 0.045][phase - 1]
	for i in steps.size():
		shafts.drop(steps[i], 16.0, 0.76, i * beat, true)
	next_shaft = 0.45
	enter(&"replay", 0.9 + steps.size() * beat)
	Sfx.play(&"eye_turn", 0.0, 0.0, 1.4)


## One of them came down on its own back.
func _own_light(at: Vector2) -> void:
	var off := (at - global_position - LIFT) / BELLY
	if dying >= 0.0 or state != &"replay" or off.length() > 1.0:
		return
	attacking = false
	enter(&"lost", 1.5 * STUN)
	world.hitstop(0.08)
	world.shake(3.0)
	Sfx.play(&"hit_heavy", 0.0, 0.0, 0.8)
	world.fx.burst(global_position + sprite.offset, TONE, 26, 180.0, {size = 3.0})
	world.fx.text(global_position + Vector2(0, -62), "LOST", Art.GOLD, 20, 1.0)


func _draw_track() -> void:
	if state not in [&"retrace", &"replay"] or steps.is_empty():
		return
	var beat := 0.5 + 0.5 * sin(age * 9.0)
	for i in steps.size():
		if i > 0:
			track.draw_line(steps[i - 1], steps[i], Color(TONE, 0.5), 2.0)
		track.draw_circle(steps[i], 5.0, Color(TONE, 0.18 + 0.12 * beat))
		track.draw_circle(steps[i], 2.0, Color(TONE, 0.9))


# ----------------------------------------------------------------------- spit
func _spit(d: Vector2) -> void:
	var from := dome() + Vector2(way * 16.0, 14.0)
	var n := [5, 7, 7][phase - 1] as int
	for i in n:
		var dir := d.normalized().rotated((i - (n - 1) / 2.0) * 0.24)
		world.bullets.fire(&"star", from, dir * 126.0, {source = title, life = 4.6})
	squash(0.14)
	Sfx.play(&"spit_back", 0.05, -2.0)


# ----------------------------------------------------------------------- dart
func _aim_dart(seconds: float) -> void:
	var to := lead(0.3)
	aim = global_position.direction_to(to)
	left = global_position.distance_to(inside(global_position + aim * (global_position.distance_to(to) + 105.0)))
	way = signf(aim.x) if aim.x else 1.0
	sprite.frame = 4
	seconds /= tempo()
	enter(&"dart_wind", seconds)
	warning = world.fx.warn_line(global_position, global_position + aim * left, HEM * 2.0, seconds)
	Sfx.play(&"clam_open", 0.0, -4.0, 0.8)


func _dart(dt: float) -> void:
	sprite.frame = 4
	eyes.frame = HALFWAY
	sprite.rotation = clampf(asin(aim.y), -0.6, 0.6) * way
	var before := global_position
	var go := minf(DART * tempo() * dt, left)
	left -= go
	global_position += aim * go
	world.hurt_player_segment(before, global_position, HEM, title)
	world.smash_props(global_position, HEM)
	if int(age * 24.0) != int((age - dt) * 24.0):
		world.fx.ghost(sprite, Color(TONE, 0.35), 0.25)
	if left > 0.5:
		return
	sprite.rotation = 0.0
	darts -= 1
	if darts > 0:
		_aim_dart(0.68)
	else:
		_rest(0.7)


# ----------------------------------------------------------------- lights out
func _come_back() -> void:
	var p := world.player.global_position
	var start := randf() * TAU
	for i in 10:
		var at := p + Vector2.from_angle(start + i * TAU / 10.0) * Vector2(122.0, 96.0)
		if world.room.rect.grow(-40.0).has_point(at):
			global_position = at
			break
	gone = false
	_look_to(to_player())
	world.fx.ring(dome(), 30.0, TONE, 0.3, 2.0)
	_rest(0.0)


# ---------------------------------------------------------------------- damage
## True when the blow meets the glass in front of its eyes.
func _on_the_glass(hit: Hit) -> bool:
	if state not in [&"look", &"look_wind", &"spit_wind"] or hit.kind in [&"whale", &"slam", &"blast", &"burn"]:
		return false
	var going := world.player.anchor.dir if hit.kind in [&"throw", &"haul"] else hit.dir
	var along := going.dot(Vector2.from_angle(gaze))
	return along < 0.3 if phase < 3 else absf(along) > 0.6


func hurt(hit: Hit) -> bool:
	if gone or dying >= 0.0:
		return false
	var solid := hit.heave or hit.kind in [&"slam", &"whale"] or (hit.kind in [&"throw", &"haul"] and world.player.anchor.swing >= SOLID)
	var tap := not solid and hit.kind in [&"throw", &"haul"]
	var cracked := false
	if tap:
		hit.damage *= TAP_TIMES
	match state:
		&"up", &"lost", &"pin":
			hit.damage *= UP_TIMES
			cracked = solid
		&"dazed":
			hit.damage *= DAZED_TIMES
		_:
			if _on_the_glass(hit):
				hit.damage *= GLASS_TIMES
				Sfx.play(&"block", 0.1, -5.0, 1.5)
	var was := phase
	if figure.shields():
		hit.damage *= SHIELD_TIMES
		world.fx.ring(global_position + sprite.offset, 40.0, TONE, 0.2, 2.0)
	if not super(hit):
		return false
	if phase != was:
		return true
	if cracked and dying < 0.0 and state in [&"up", &"lost"]:
		_crack()
	elif tap and dying < 0.0 and state in [&"swim", &"up_wind", &"up"]:
		_tapped()
	return true


## Nobody likes being tapped on the glass. The second time, it looks to see who that was.
func _tapped() -> void:
	taps += 1
	Sfx.play(&"block", 0.05, -3.0, 1.6)
	if taps < 2:
		return
	taps = 0
	attacking = true
	shafts.clear()
	world._hint(&"boss_tap", "Tapping on the glass makes it look. Let the anchor land before you haul")
	_look_to(to_player())
	turn = 1.0 if randf() < 0.5 else -1.0
	hold = 0.6
	enter(&"look", 2.4)
	Sfx.play(&"sight", 0.0, -4.0)
	_notice()


func _crack() -> void:
	cracks += 1
	world.fx.burst(dome(), Art.CREAM, 8, 130.0)
	Sfx.play(&"dome_crack", 0.05, -3.0, 0.8 + 0.1 * cracks)
	if cracks < GLASS[phase - 1]:
		return
	shafts.clear()
	attacking = false
	enter(&"dazed", 2.6 * STUN)
	sprite.frame = 5
	world.hitstop(0.12)
	world.shake(5.0)
	world.fx.burst(dome(), TONE, 40, 200.0, {size = 3.0, life = 0.9})
	world.fx.ring(dome(), 60.0, TONE, 0.4, 4.0)
	world.fx.text(global_position + Vector2(0, -62), "CRACKED", Art.GOLD, 20, 1.1)


# --------------------------------------------------------------------- moments
func _hush() -> void:
	figure.clear()
	shafts.clear()
	strings.clear()
	world.bullets.clear()
	world.fx.cancel(warning)
	locks = 0
	taps = 0
	steps.clear()
	seen = 0.0


func on_phase(n: int) -> void:
	plan.clear()
	_hush()
	gone = false
	world.shake(4.0)
	world.fx.ring(global_position, 120.0, TONE, 0.5, 4.0)
	Sfx.play(&"dome_crack", 0.0, 0.0, 0.6)
	if n == 3:
		world.set_gloom(0.94, 0.8)
		world.fx.text(world.player.global_position + Vector2(0, -34), "Lights out", Art.SILVER, 10, 1.4)
	if state != &"dazed":
		_rest(0.7)


func can_shrug() -> bool:
	return state not in [&"start", &"dazed", &"dart", &"fade", &"flash", &"retrace", &"replay", &"lost"]


func die(hit: Hit) -> void:
	if dying >= 0.0:
		return
	_hush()
	super(hit)
	sprite.rotation = 0.0
	sprite.offset = LIFT
	world.set_gloom(0.85, 0.5)
	Sfx.play(&"dome_crack", 0.0, 2.0, 0.7)


## The glass goes, the light runs out of it, and the eyes turn up one last time to watch it rise.
func go_down(dt: float) -> void:
	sprite.frame = 5 if dying < 1.4 else 6
	eyes.frame = DIZZY if dying < 0.9 else (UP if dying < 2.5 else SHUT)
	if dying < 2.4:
		if randf() < dt * 60.0:
			world.fx.burst(dome() + Vector2(randf_range(-12, 12), randf_range(-6, 6)), TONE, 2, 40.0, {rise = 90.0, size = 3.0, life = 1.2})
		if randf() < dt * 8.0:
			world.fx.bubbles(dome(), 3)
		world.shake(1.0)
	if dying > 0.9:
		sprite.offset.y += 9.0 * dt
		sprite.rotation = move_toward(sprite.rotation, -0.3 * way, dt * 0.2)
	if dying - dt < 0.9 and dying >= 0.9:
		Sfx.play(&"eye_turn", 0.0, 2.0, 0.6)
	if dying > 2.5:
		sprite.modulate.a = 1.0 - smoothstep(2.6, 3.2, dying)
		world.set_gloom(0.0, 1.2)


func on_death() -> void:
	track.queue_free()
	figure.remove()
	shafts.remove()
	strings.remove()


func _move(_motion: Vector2) -> void:
	pass


# --------------------------------------------------------------------- drawing
func _paint() -> void:
	super()
	sprite.flip_h = way < 0.0
	if dying < 0.0:
		var want := 1.0
		if gone:
			want = 0.0
		elif state == &"start":
			want = clampf((1.2 - timer) * 1.5, 0.0, 1.0)
		elif phase == 3 and state != &"dazed":
			want = 0.3
		sprite.modulate.a = move_toward(sprite.modulate.a, want, 0.05)
	glass.frame = 3 if state == &"dazed" or dying >= 0.0 else ceili(2.0 * cracks / GLASS[phase - 1])
	for s: Sprite2D in [eyes, glass]:
		s.flip_h = sprite.flip_h
		s.offset = sprite.offset
		s.rotation = sprite.rotation
		s.scale = sprite.scale
		s.position = sprite.position
	var shine := 0.0 if gone and dying < 0.0 else 1.0
	if dying > 2.5:
		shine = 1.0 - smoothstep(2.6, 3.1, dying)
	eyes.modulate.a = move_toward(eyes.modulate.a, shine, 0.08)
	glass.modulate.a = eyes.modulate.a * 0.9
	sheen.position = sprite.offset + Vector2(DOME.x * way, DOME.y)
	sheen.energy = eyes.modulate.a * (1.0 if state == &"up" else 0.6)
	glow.queue_redraw()
	track.queue_redraw()
	queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2(0, 14), 0.0, Vector2(1.0, 0.35))
	draw_circle(Vector2.ZERO, 38.0, Color(Art.INK, 0.5 * sprite.modulate.a))


func _draw_glow() -> void:
	if gone or dying > 2.5:
		return
	var at := sprite.offset + Vector2(DOME.x * way, DOME.y)
	var soft := Art.tex("glow")
	var big := 46.0
	if state == &"up":  # the light goes up with its look
		var beat := 0.5 + 0.5 * sin(age * 7.0)
		big = 60.0 + 10.0 * beat
		glow.draw_polygon(PackedVector2Array([at + Vector2(-9, -4), at + Vector2(9, -4), at + Vector2(30, -190), at + Vector2(-30, -190)]),
			PackedColorArray([Color(TONE, 0.5), Color(TONE, 0.5), Color(TONE, 0.0), Color(TONE, 0.0)]))
	glow.draw_texture_rect(soft, Rect2(at - Vector2(big, big) / 2.0, Vector2(big, big)), false, Color(TONE, 0.5))
	if figure.shields():  # the same stars go round it
		for i in 6:
			var a := age * 1.4 + i * TAU / 6.0
			var star := sprite.offset + Vector2.from_angle(a) * Vector2(58, 40)
			glow.draw_line(star - Vector2(4, 0), star + Vector2(4, 0), Color(TONE, 0.9), 1.0)
			glow.draw_line(star - Vector2(0, 4), star + Vector2(0, 4), Color(TONE, 0.9), 1.0)
		glow.draw_set_transform(sprite.offset, 0.0, Vector2(1.0, 0.69))
		glow.draw_arc(Vector2.ZERO, 58.0, 0.0, TAU, 48, Color(TONE, 0.45), 1.5)
		glow.draw_set_transform(Vector2.ZERO)
	if state == &"look" or (state == &"look_wind" and timer < 0.5):
		_draw_cone(gaze)
		if phase == 3:
			_draw_cone(gaze + PI)
	if locks > 0 or seen > 0.0:  # brackets closing on the diver
		var p := to_player() + Vector2(0, -6)
		var k := 1.0 if locks > 0 else seen / NOTICE
		var r := lerpf(26.0, 13.0, k)
		for i in 4:
			var a := i * PI / 2.0 + PI / 4.0 + (age * 3.0 if locks > 0 else 0.0)
			glow.draw_arc(p, r, a - 0.35, a + 0.35, 6, Color(TONE if locks <= 0 else Art.CORAL, 0.5 + 0.5 * k), 2.0)


## The cone of sight, cut off by whatever stands in it.
func _draw_cone(angle: float) -> void:
	var from := sprite.offset + Vector2(34.0 * way, -11.0)  # the front of the glass
	var strong := 1.0 if state == &"look" else 0.35
	var edge := PackedVector2Array()
	for i in 13:
		var dir := Vector2.from_angle(angle + lerpf(-HALF, HALF, i / 12.0))
		var far := 10.0
		while far < SIGHT and not world.room.wall_at(global_position + dir * far):
			far += 6.0
		edge.append(dir * minf(far, SIGHT))
	var hot := TONE.lerp(Color.WHITE, minf(1.0, seen / NOTICE) * 0.6)
	for i in 12:
		var near := Color(hot, 0.34 * strong)
		glow.draw_polygon(PackedVector2Array([from, edge[i], edge[i + 1]]),
			PackedColorArray([near, Color(hot, 0.34 * strong * (1.0 - 0.75 * edge[i].length() / SIGHT)), Color(hot, 0.34 * strong * (1.0 - 0.75 * edge[i + 1].length() / SIGHT))]))
	for e: Vector2 in [edge[0], edge[12]]:
		glow.draw_line(from, e, Color(hot, 0.55 * strong), 1.0)


# ------------------------------------------------------------------- for the bot
func peril(at: Vector2) -> float:
	var d := figure.peril(at)
	if state == &"dart" and Feature.near_segment(at, global_position, global_position + aim * left) < HEM + 9.0:
		d += 1.8
	if strings.gap_to(at) < 17.0:
		d += 1.7
	if state in [&"look", &"look_wind"] and locks <= 0:
		var was := gaze
		for ahead: float in [0.0, 0.25]:
			gaze = was + turn * ahead
			if in_sight(at):
				d += 0.6
		gaze = was
	return d


func advice(p: Player) -> Dictionary:
	var here := p.global_position
	var out := global_position.direction_to(here)
	for s in strings.list:  # cut a way through before it arrives
		if absf(s.x - here.x) < 60.0 and (here.x - s.x) * s.way > 0.0 and strings.gap_to(here) < 60.0:
			return {at = Vector2(s.x, here.y), stand = here, must = true}
	var star := figure.nearest(here) if not figure.broken and state not in [&"dazed", &"lost"] else Vector2.INF
	if star != Vector2.INF:  # before anything else
		return {at = star, stand = star + star.direction_to(here) * 88.0, pull = 1.4, must = true}
	if state in [&"flash", &"retrace"]:  # a walk past its flank, to the other side
		return {stand = across, pull = 1.8}
	if state in [&"look", &"look_wind"]:
		var look := Vector2.from_angle(gaze)
		if phase == 3:
			var side := look.orthogonal() * (1.0 if look.orthogonal().dot(out) > 0.0 else -1.0)
			return {stand = global_position + side * 84.0}
		return {stand = global_position - look * 84.0, wait = out.dot(look) > 0.0 and here.distance_to(global_position) < SIGHT}
	return {}
