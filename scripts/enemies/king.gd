class_name King
extends Boss
## One of the Twin Kings. The elder fights with a spear, the younger with a bowl of lightning. Their health is one, and
## kings.gd keeps it; each has a poise of his own, and without it he lies on the floor until his brother picks him up.

const FLOAT := Vector2(2, -26)
## Where the rim of the crown sits in each frame of the sheet, from HEADS in make_kings.py.
const HEADS := [Vector2(35, 16), Vector2(35, 16), Vector2(35, 16), Vector2(35, 16), Vector2(32, 17), Vector2(39, 18), Vector2(35, 14),
	Vector2(36, 24), Vector2(40, 27), Vector2(18, 44), Vector2(35, 18), Vector2(36, 30)]
const POISE := 18.0  ## solid blows until he goes down
const DOWN_TIME := 5.0  ## how long he lies there when nobody comes
const DOWN_TIMES := 1.2  ## damage meanwhile
const UPRIGHT := 0.35  ## and what gets through to him on his feet: he gives with the blow
const LIFT_TIME := 1.1
const FIRM := 2.5  ## seconds after getting up that nothing shakes him
const THRUST := 94.0  ## how far the spear comes
const EDGE := 8.0  ## half the width of what it hits
const LEAP := 35.0
const RUN := 330.0
const SPEAR := 14.0  ## half the width of a charge
const HEAVE_UP := 38.0  ## room to leave him when both get up

enum { WALK, WIND = 4, STRIKE, AIR, PLANT, LIFT, DOWN, BOUND, END }  ## frames of both sheets

var lord: Kings
var elder := true
var brother: King
var poise := POISE
var calm := 0.0  ## seconds since something shook him
var firm := 0.0
var snag := 0.0  ## seconds the chain still has him by the tail
var plan: Array[StringName] = []
var aim := Vector2.RIGHT
var from := Vector2.ZERO
var goal := Vector2.ZERO
var left := 0.0
var again := 0  ## thrusts, legs of a charge or forks still to come
var hop := 0.0
var spear: Sprite2D
var crown: Sprite2D
var shine := Node2D.new()
var _poke := 0.0  ## how far the spear is out
var _post := Vector2.ZERO  ## where he wants to stand
var _post_wait := 0.0


func ready_up() -> void:
	boss = true
	max_hp = 5500.0
	radius = 13.0
	weight = 900.0
	speed = 58.0
	touch = false
	no_drop = true
	hug_reach = 20.0
	hug_blast = 30.0
	hug_patience = 0.7
	gone = true
	state = &"throne"
	hop = 27.0
	set_sprite("king_elder", 12, FLOAT)
	crown = Art.sprite("king_crowns", 3, true)
	add_child(crown)
	shine.material = Art.unlit(true)
	shine.show_behind_parent = true
	shine.draw.connect(_draw_shine)
	add_child(shine)


func begin(who: Kings, is_elder: bool) -> void:
	lord = who
	elder = is_elder
	title = "the elder king" if elder else "the younger king"
	if elder:
		spear = Art.sprite("king_spear", 1, true)
		spear.offset.x = 12.0
		add_child(spear)
	else:
		sprite.texture = Art.tex("king_younger")
		crown.frame = 1
	face(Vector2.RIGHT if elder else Vector2.LEFT)
	_paint()


# ------------------------------------------------------------------ how he is
func lying() -> bool:
	return state == &"down"


## On his feet and not held by anything.
func able() -> bool:
	return not gone and state not in [&"throne", &"down", &"up", &"bound"]


func golden() -> bool:
	return lord.one == self and state not in [&"lift", &"down", &"up", &"bound"]


func can_be_bound() -> bool:
	return able() and state != &"leap" and firm <= 0.0


func tempo() -> float:
	return [1.0, 1.15, 1.3][lord.phase - 1] * (1.12 if lord.one == self else 1.0)


func rest(seconds: float) -> void:
	attacking = false
	_poke = 0.0
	enter(&"idle", seconds * [0.7, 0.5, 0.35][lord.phase - 1])


## Whatever he was in the middle of is off.
func break_off() -> void:
	world.fx.cancel(warning)
	warning = null
	attacking = false
	if state in [&"leap", &"charge"]:
		global_position = world.room.nearest_fit(global_position, radius)
	again = 0
	hop = 0.0
	_poke = 0.0
	velocity = Vector2.ZERO


# ------------------------------------------------------------------- thinking
func think(dt: float) -> void:
	timer -= dt
	calm += dt
	firm = maxf(0.0, firm - dt)
	if calm > 5.0:
		poise = minf(POISE, poise + 0.5 * dt)
	velocity = Vector2.ZERO
	var d := to_player()
	match state:
		&"throne":
			sprite.frame = int(age * 4.0) % 4
		&"stand":  # one long leap from the throne
			var k := 1.0 - maxf(0.0, timer) / lord.STAND
			hop = 27.0 * (1.0 - k) + 26.0 * sin(k * PI)
			global_position.y += 46.0 * dt / lord.STAND
			sprite.frame = AIR
			if timer <= 0.0:
				gone = false
				world.shake(1.5)
				world.fx.burst(global_position, Art.CREAM, 8, 90.0)
				rest(0.5 if elder else 1.1)
		&"idle":
			_pace_about(d, dt)
			if timer <= 0.0:
				_next()
		&"stalk":
			animate(WALK, 4, 12.0)
			face(d)
			velocity = path_dir() * 150.0
			if d.length() < 84.0 or timer <= 0.0:
				_aim_thrust(0.6)
		&"thrust_wind":
			sprite.frame = WIND
			_poke = -12.0 * clampf(1.0 - timer / 0.4, 0.0, 1.0)
			if timer <= 0.0:
				_thrust()
		&"thrust":
			sprite.frame = STRIKE
			_poke = move_toward(_poke, 18.0, dt * 60.0)
			velocity = aim * 150.0 * maxf(0.0, timer - 0.1) / 0.1
			if timer <= 0.0:
				again -= 1
				if again > 0:
					_aim_thrust(0.46)
				else:
					rest(0.7)
		&"leap_wind":
			sprite.frame = WIND
			if timer <= 0.0:
				from = global_position
				enter(&"leap", 0.55)
				Sfx.play(&"heave", 0.0, -3.0, 0.8)
		&"leap":
			_leap()
		&"planted":  # leaning on the spear he has just driven into the floor
			sprite.frame = PLANT
			if timer <= 0.0:
				rest(0.5)
		&"charge_wind":
			sprite.frame = WIND
			velocity = -aim * 14.0
			if timer <= 0.0:
				enter(&"charge", 2.0)
				Sfx.play(&"spear_thrust", 0.05, 0.0, 0.7)
		&"charge":
			_charge(dt)
		&"stumble":
			sprite.frame = LIFT
			if timer <= 0.0:
				rest(0.4)
		&"fork_wind":
			sprite.frame = WIND if timer > 0.1 else STRIKE
			if timer <= 0.0:
				_forked()
		&"fork":
			sprite.frame = STRIKE
			if timer <= 0.0:
				again -= 1
				if again > 0:
					_aim_fork()
				else:
					rest(0.8)
		&"ring_wind":
			sprite.frame = WIND
			if timer <= 0.0:
				_ring()
				enter(&"ring", 0.7)
		&"ring":
			sprite.frame = PLANT
			if timer <= 0.0:
				rest(1.2)
		&"pour":  # his brother's spear is in the floor
			sprite.frame = STRIKE if timer < lord.POUR - 0.45 else WIND
			face(brother.global_position - global_position)
			if timer <= 0.0:
				rest(0.7)
		&"down":
			sprite.frame = DOWN
			if timer <= 0.5 and timer + dt > 0.5 and brother.lying():
				warning = world.fx.warn_circle(global_position, HEAVE_UP, 0.9)
			if timer <= 0.0:
				get_up(brother.lying() or warning != null)
		&"up":
			sprite.frame = LIFT
			if timer <= 0.0:
				if warning != null:
					warning = null
					world.shake(3.0)
					world.fx.ring(global_position, HEAVE_UP + 3.0, Art.CREAM, 0.25, 4.0)
					world.fx.burst(global_position, Art.CREAM, 14, 150.0)
					Sfx.play(&"boss_slam", 0.05, -4.0, 1.2)
					world.hurt_player_circle(global_position, HEAVE_UP - 3.0, title)
				rest(0.5)
		&"fetch":
			_fetch()
		&"lift":
			_lift()
		&"driven":
			sprite.frame = STRIKE if int(age * 10.0) % 2 else WIND
			if timer <= 0.0:  # and he won't be driven off without a word
				attacking = true
				again = 1
				if elder:
					_aim_thrust(0.5)
				else:
					_aim_fork()
		&"bound":
			sprite.frame = BOUND
			global_position = global_position.lerp(goal, 1.0 - exp(-14.0 * dt))
			sprite.offset.x = _side(FLOAT.x) + sin(age * 34.0) * 1.2
			if timer <= 0.0:
				sprite.offset.x = _side(FLOAT.x)
				firm = maxf(firm, 0.8)
				rest(0.5)


## The elder comes close, the younger stays out of reach. They keep out of each other's way.
func _pace_about(d: Vector2, dt: float) -> void:
	animate(WALK, 4, 7.0)
	face(d)
	_post_wait -= dt
	if _post_wait <= 0.0:
		_post_wait = randf_range(0.5, 0.9)
		_post = _pick_post(76.0 if elder else 134.0)
	var way := _post - global_position
	var fast := speed * tempo() * (1.0 if elder else 1.25)
	if not elder and d.length() < 84.0:
		fast *= 1.45
	if way.length() > 6.0:
		velocity = way.normalized() * fast
	var apart := global_position - brother.global_position
	if apart.length() < 40.0 and brother.able():
		velocity += apart.normalized() * 50.0


## The nearest of a few places at that distance from the diver, with a clear view of them.
func _pick_post(far: float) -> Vector2:
	var p := world.player.global_position
	var r := world.room.rect.grow(-30.0)
	var best := global_position
	var least := INF
	for i in 12:
		var at := p + Vector2.from_angle(i * TAU / 12.0 + age) * far
		if not r.has_point(at) or not world.room.line_clear(at, p):
			continue
		var cost := at.distance_to(global_position) + maxf(0.0, 60.0 - at.distance_to(brother.global_position)) * 2.0
		if cost < least:
			least = cost
			best = at
	return best


func _next() -> void:
	if brother.lying():
		attacking = false
		enter(&"fetch", 6.0)
		return
	if not lord.may_begin(self):
		timer = 0.1
		return
	attacking = true
	if plan.is_empty():
		if elder:
			plan.assign([&"thrust", &"leap", &"charge", &"thrust"] if lord.phase < 3 else [&"thrust", &"charge", &"leap"])
		else:
			plan.assign([&"fork", &"ring", &"fork"])
		plan.shuffle()
		if plan[0] == _last and plan.size() > 1:
			plan.append(plan.pop_front())
	_last = plan.pop_front()
	match _last:
		&"thrust":
			again = 2 if lord.phase == 1 else 3
			enter(&"stalk", 1.1)
		&"leap":
			leap_to(lead(0.45), 0.42)
		&"charge":
			again = 2
			_aim_charge(0.72)
		&"fork":
			again = mini(lord.phase + 1, 3)
			_aim_fork()
		&"ring":
			lord.hold(0.9)  # room to get out of it
			enter(&"ring_wind", 0.45)
			Sfx.play(&"bowl_ring", 0.0)


# ----------------------------------------------------------------- the spear
func _aim_thrust(seconds: float) -> void:
	aim = global_position.direction_to(lead(0.22))
	face(aim)
	enter(&"thrust_wind", seconds / tempo())
	left = run_length(global_position, aim, THRUST, 4.0)
	warning = world.fx.warn_line(global_position, global_position + aim * left, EDGE * 2.0, timer)
	Sfx.play(&"spears_ready", 0.0, -8.0, 1.3)


func _thrust() -> void:
	enter(&"thrust", 0.2)
	_poke = 8.0
	var tip := global_position + aim * left
	Sfx.play(&"spear_thrust")
	world.fx.streak(global_position + aim * 20.0, tip, Color(Art.CREAM, 0.8), 0.16, 9.0)
	world.fx.burst(tip, Art.CREAM, 6, 110.0, {dir = aim, spread = 0.9})
	world.shake(1.4)
	world.hurt_player_segment(global_position, tip, EDGE - 1.0, title)


## Comes down point first in the marked ring.
func leap_to(at: Vector2, wind: float) -> void:
	var r := world.room.rect.grow(-20.0)
	goal = world.room.nearest_fit(at.clamp(r.position, r.end), 14.0)
	face(goal - global_position)
	attacking = true
	enter(&"leap_wind", wind / tempo())
	warning = world.fx.warn_circle(goal, LEAP, timer + 0.55)
	Sfx.play(&"spears_ready", 0.0, -5.0)


func _leap() -> void:
	var k := clampf(1.0 - timer / 0.55, 0.0, 1.0)
	sprite.frame = AIR
	global_position = from.lerp(goal, k)
	hop = 46.0 * sin(k * PI)
	if timer > 0.0:
		return
	hop = 0.0
	world.shake(3.5)
	world.smash_props(goal, LEAP)
	world.fx.ring(goal, LEAP + 4.0, Art.CREAM, 0.25, 4.0)
	world.fx.burst(goal, Art.CREAM, 16, 160.0)
	world.fx.decal(goal, Color(Art.INK, 0.4))
	Sfx.play(&"spear_land")
	world.hurt_player_circle(goal, LEAP - 2.0, title)
	enter(&"planted", 0.85)
	lord.landed()


func _aim_charge(seconds: float) -> void:
	aim = global_position.direction_to(lead(0.3))
	face(aim)
	left = run_length(global_position, aim, clampf(to_player().length() + 74.0, 130.0, 270.0), 15.0)
	enter(&"charge_wind", seconds / tempo())
	warning = world.fx.warn_line(global_position, global_position + aim * left, SPEAR * 2.0, timer)
	Sfx.play(&"whistle", 0.0, -10.0, 0.7)


func _charge(dt: float) -> void:
	sprite.frame = STRIKE
	_poke = 14.0
	var before := global_position
	var go := minf(RUN * dt, left)
	left -= go
	global_position += aim * go
	if int(age * 20.0) != int((age - dt) * 20.0):
		world.fx.ghost(sprite, Color(Art.GOLD, 0.5), 0.2)
	if RollPath.tripped(world, global_position, aim, radius + 2.0) and not golden():
		_stumble()
		return
	world.hurt_player_segment(before, global_position + aim * 20.0, SPEAR - 2.0, title)
	world.smash_props(global_position, SPEAR)
	if left > 0.5:
		return
	global_position = world.room.nearest_fit(global_position, radius)
	_poke = 0.0
	again -= 1
	world.fx.burst(global_position, Art.CREAM, 8, 100.0, {dir = aim, spread = 1.2})
	if again > 0:
		_aim_charge(0.5)
	else:
		rest(1.0)


## Over the tight chain, like anyone else in a hurry.
func _stumble() -> void:
	break_off()
	enter(&"stumble", 2.2 * STUN)
	world.shake(3.0)
	world.hitstop(0.08)
	world.charge(0.03)
	Sfx.play(&"trip", 0.0, 0.0, 0.8)
	world.fx.burst(global_position, Art.GOLD, 12, 140.0)
	world.fx.text(global_position + Vector2(0, -66), "Tripped", Art.GOLD, 10, 1.0)
	shaken(2.0)


# ------------------------------------------------------------------ the bowl
func _bowl() -> Vector2:
	return global_position + Vector2(_side(14.0), -6)


func _aim_fork() -> void:
	face(to_player())
	aim = _bowl().direction_to(lead(0.25 if again % 2 else 0.55))
	enter(&"fork_wind", 0.68 / tempo())
	lord.sparks.fork(_bowl(), aim, timer, title)
	Sfx.play(&"bowl_fork", 0.06, -3.0)


func _forked() -> void:
	enter(&"fork", 0.34)
	squash(-0.1)


## Sparks all round the diver, drawing in. There is a way out, and it points at open floor.
func _ring() -> void:
	var mid := world.player.global_position
	var out := 0.0
	var best := -INF
	for i in 8:
		var a := i * TAU / 8.0 + randf() * 0.5
		var way := Vector2.from_angle(a)
		var free := run_length(mid, way, 120.0, 8.0) - maxf(0.0, 90.0 - (mid + way * 100.0).distance_to(brother.global_position)) * 0.7 + randf() * 25.0
		if free > best:
			best = free
			out = a
	var gap: float = [1.35, 1.2, 1.05][lord.phase - 1]
	var n := 26
	for i in n:
		var way := Vector2.from_angle(out + gap / 2.0 + i * (TAU - gap) / (n - 1))
		world.bullets.fire(&"spark", mid + way * 104.0, -way * 5.0, {accel = 44.0, life = 2.0, radius = 3.5, source = title})
	for side: float in [-1.0, 1.0]:  # the posts of the gate
		var way := Vector2.from_angle(out + side * gap / 2.0)
		world.fx.ring(mid + way * 104.0, 14.0, Art.MINT, 0.5)
	world.fx.streak(mid + Vector2.from_angle(out) * 70.0, mid + Vector2.from_angle(out) * 116.0, Color(Art.MINT, 0.8), 0.7, 5.0)


# ----------------------------------------------------------- down and up again
## Takes something off his poise. At nothing he goes down.
func shaken(by: float) -> void:
	if state in [&"down", &"up", &"throne", &"stand"] or firm > 0.0 or lord.dying >= 0.0 or calm < 0.3:  # ghosts and echoes count once
		return
	calm = 0.0
	poise -= by
	if poise <= 0.0:
		_go_under()


func _go_under() -> void:
	break_off()
	poise = 0.0
	snag = 0.0
	sprite.offset.x = _side(FLOAT.x)
	enter(&"down", DOWN_TIME)
	world.shake(4.0)
	world.hitstop(0.1)
	world.fx.ring(global_position, 40.0, Art.GOLD, 0.35, 4.0)
	world.fx.burst(global_position, Art.GOLD if elder else Art.FOAM, 22, 180.0, {size = 3.0})
	Sfx.play(&"king_down")
	lord.one_down(self)


## `loud` clears the floor round him first; that is for when both were lying there.
func get_up(loud := false) -> void:
	if not loud:
		world.fx.cancel(warning)
		warning = null
	poise = POISE
	firm = FIRM
	enter(&"up", 0.4)
	Sfx.play(&"king_up")


## To where his brother lies.
func _fetch() -> void:
	var way := brother.global_position - global_position
	animate(WALK, 4, 13.0)
	face(way)
	if not brother.lying() or timer <= 0.0:
		rest(0.2)
	elif way.length() < 26.0:
		enter(&"lift", LIFT_TIME)
	else:
		velocity = way.normalized() * [100.0, 115.0, 130.0][lord.phase - 1]
		if not world.room.line_clear(global_position, brother.global_position):
			velocity = world.room.downhill(world.room.flood(brother.global_position), global_position) * velocity.length()


func _lift() -> void:
	sprite.frame = LIFT
	face(brother.global_position - global_position)
	if not brother.lying():
		rest(0.2)
	elif timer <= 0.0:
		brother.get_up()
		world.fx.ring(brother.global_position, 30.0, Art.MINT, 0.3, 3.0)
		world.fx.text(brother.global_position + Vector2(0, -56), "Up again", Art.MINT, 10, 0.9)
		rest(0.4)


## The chain is round both of them.
func tie(at: Vector2, seconds: float) -> void:
	break_off()
	goal = at
	snag = 0.0
	enter(&"bound", seconds)
	poise = maxf(1.0, poise - 7.0)
	calm = 0.0


# -------------------------------------------------------------------- blows
func blocks(_hit: Hit) -> bool:
	return golden()


func hurt(hit: Hit) -> bool:
	if gone or lord.dying >= 0.0:
		return false
	if golden():  # not for the whale either
		if hit.kind not in [&"burn", &"chain", &"bolt"]:
			world.fx.burst(hit.from.lerp(global_position, 0.75) + Vector2(0, -20), Art.GOLD, 8, 130.0)
			Sfx.play(&"clank", 0.08, 2.0, 1.3)
		return false
	hp = lord.hp  # his brother may have been struck a moment ago
	phase = lord.phase
	if lying():
		hit.damage *= lord.BOTH_TIMES if brother.lying() else DOWN_TIMES
	elif state != &"bound" and hit.kind != &"whale":
		hit.damage *= UPRIGHT
	var heavy := hit.heave or hit.kind == &"slam"
	var solid: bool = heavy or (hit.kind in [&"throw", &"haul"] and world.player.anchor.swing >= 0.72)
	if not super(hit):
		return false
	if hit.kind == &"whale":
		shaken(5.0)
	elif solid or hit.kind == &"blast":
		if state == &"lift":
			_driven_off()
		shaken(1.5 if heavy else 1.0)
	return true


func _driven_off() -> void:
	enter(&"driven", 1.4 * STUN)
	world.fx.text(global_position + Vector2(0, -66), "Driven off", Art.GOLD, 10, 0.9)
	Sfx.play(&"smack")


## The health is one, and so are the phases.
func check_phase() -> void:
	if lord.dying < 0.0:
		lord.hp = hp
		lord.global_position = global_position  # what a broken phase leaves behind falls here
		lord.check_phase()


func die(hit: Hit) -> void:
	lord.global_position = global_position
	lord.die(hit)


func can_shrug() -> bool:
	return state in [&"idle", &"stalk", &"fetch", &"fork", &"fork_wind", &"pour", &"ring"]


func on_shrug() -> void:
	squash(-0.14)


# -------------------------------------------------------------------- moving
func _move(motion: Vector2) -> void:
	if state not in [&"throne", &"stand", &"leap", &"charge", &"bound"]:
		super(motion)


func tick(dt: float) -> void:
	if lord.dying >= 0.0:  # kings.gd has them now
		age += dt
		_flash = maxf(0.0, _flash - dt * 7.0)
		_paint()
		return
	hp = lord.hp
	super(dt)


# ------------------------------------------------------------------- drawing
func _side(x: float) -> float:
	return -x if sprite.flip_h else x


func _paint() -> void:
	super()
	var bob := [1.0, 0.0, -1.0, 0.0][sprite.frame] as float if sprite.frame < WIND else 0.0
	if state != &"bound":
		sprite.offset.x = _side(FLOAT.x)
	sprite.position.y = -hop
	var from_body: ShaderMaterial = sprite.material
	var tint: Color = from_body.get_shader_parameter("tint")
	from_body.set_shader_parameter("tint", Color(tint, minf(tint.a, 0.22)))  # chilled or burning, gold has to stay gold
	for s: Sprite2D in [crown, spear]:
		if s:
			for k: String in ["flash", "tint"]:
				(s.material as ShaderMaterial).set_shader_parameter(k, from_body.get_shader_parameter(k))
	from_body.set_shader_parameter("rim", Art.GOLD if golden() else Art.SILVER if snag > 0.0 else Color(0, 0, 0, 0))
	var rim: Vector2 = HEADS[sprite.frame]
	crown.visible = lord.wears(self)
	crown.frame = 2 if lord.one == self else 0 if elder else 1
	crown.flip_h = sprite.flip_h
	crown.position = Vector2(_side(rim.x - 34.0) + sprite.position.x, rim.y - 62.0 - 7.0 + bob - hop)
	if spear:
		_hold_spear()
	shine.queue_redraw()
	queue_redraw()


func _hold_spear() -> void:
	spear.visible = lord.dying < 0.9
	spear.show_behind_parent = false
	match state:
		&"thrust_wind", &"thrust", &"charge_wind", &"charge":
			spear.rotation = aim.angle()
			spear.position = Vector2(_side(4.0), -15.0) + aim * _poke  # held low, close to the mark on the floor
		&"leap", &"leap_wind", &"planted":
			var up := state != &"planted"
			spear.rotation = PI / 2.0
			spear.position = Vector2(_side(0.0 if up else 17.0), (-62.0 if up else -45.0) - hop)
		&"down", &"bound", &"up":
			spear.rotation = 0.12 * _side(1.0)
			spear.position = Vector2(-14.0, 9.0)
			spear.show_behind_parent = true
		_:
			spear.rotation = -PI / 2.0 + _side(0.1)
			spear.position = Vector2(_side(17.0) + sprite.position.x, -30.0 - hop)


func _draw() -> void:
	var k := 1.0 - hop / 80.0
	if state != &"throne":
		draw_set_transform(Vector2(0, 2), 0.0, Vector2(1.0, 0.4))
		draw_circle(Vector2.ZERO, 18.0 * k, Color(Art.INK, 0.45))
		draw_set_transform(Vector2.ZERO)
	if gone or lord.dying >= 0.0:
		return
	if snag > 0.0 and state != &"bound":  # a loop of chain, and how long it holds
		draw_arc(Vector2(0, 0), 17.0, -PI / 2.0, -PI / 2.0 + TAU * snag / lord.SNAG, 28, Art.INK, 4.0)
		draw_arc(Vector2(0, 0), 17.0, -PI / 2.0, -PI / 2.0 + TAU * snag / lord.SNAG, 28, Art.CREAM, 2.0)
	if state == &"down":
		_bar(timer / (lord.OPEN if brother.lying() else DOWN_TIME), Art.GOLD)
	elif state == &"lift":
		_bar(1.0 - timer / LIFT_TIME, Art.MINT)


func _bar(share: float, tone: Color) -> void:
	draw_rect(Rect2(-14, 10, 28, 3), Color(Art.INK, 0.8))
	draw_rect(Rect2(-13, 11, roundf(26.0 * clampf(share, 0.0, 1.0)), 1), tone)


func _draw_shine() -> void:
	if golden() and lord.dying < 0.0:
		var r := 44.0 + 4.0 * sin(age * 5.0)
		shine.draw_texture_rect(Art.tex("glow"), Rect2(Vector2(-r, -28.0 - r - hop), Vector2(r, r) * 2.0), false, Color(Art.GOLD, 0.75))


# ------------------------------------------------------------------ for the bot
func peril(at: Vector2) -> float:
	if state == &"charge" and Feature.near_segment(at, global_position, global_position + aim * left) < SPEAR + 9.0:
		return 1.8
	return 0.0
