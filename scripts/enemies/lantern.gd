class_name Lantern
extends Boss
## The Midnight's boss, an anglerfish. In the dark there is only its light, and the diver is drawn to
## it. Strike the true lure, the one that swings, and the fish goes blind. False ones bite back,
## and from the second phase on it can wrap a whole false fish round each of them. Now and then its light
## grows wide and warm, and then the dark outside is what bites.

const BODY := Vector2(-47, 22)  ## from the lure's spot to where the fish stands, facing right
const LIFT := Vector2(0, -9)
const JAWS := 48.0
const MOUTH := 25.0  ## half the height of the open mouth on a trawl
const PLOUGH := 330.0
const PULL := 46.0
const CELL := Vector2(128, 96)
const RING := Vector2(112, 88)  ## how far from the diver the fish line up for a mirage
const BLIND_TIMES := 1.75
const WARM := [54.0, 50.0, 46.0]  ## how wide the warm light is, per phase

var way := 1.0  ## 1 faces right
var spot := Vector2.ZERO  ## under its own light
var light: Lure
var plan: Array[StringName] = []
var bites := 0
var shown := 0.0  ## seconds the body stays visible
var towing := false
var wary := 7.5  ## seconds its light keeps out of reach after being put out
var passes := 0
var turning := 0.0  ## of the mirage
var mirage_at := 0.0  ## when it began
var false_eyes: Array[Vector2] = []
var warm: WarmLight
var bend := 0.0  ## how the warm light turns as it goes
var guess: Lure  ## for the bot: the light it falls for
var from := Vector2.ZERO
var sheen: PointLight2D  ## so it can be seen when it shows itself
var eyes := Node2D.new()  ## eyes and teeth, bright in the dark


func ready_up() -> void:
	title = "the Lantern"
	boss = true
	max_hp = 4000.0
	cuts = [0.65, 0.3]
	radius = 27.0
	weight = 5000.0
	touch = false
	flying = true
	pearls = 25
	death_time = 3.4
	timer = 3.0
	collision_mask = 0
	hug_reach = 36.0
	hug_blast = 46.0
	hug_patience = 0.5
	set_sprite("lantern", 9, LIFT)
	sprite.modulate.a = 0.0
	eyes.material = Art.unlit()
	eyes.draw.connect(_draw_eyes)
	add_child(eyes)
	sheen = world._add_light(self, Color("e8d6b0"), 0.0, 0.8)
	sheen.position = LIFT
	spot = position + Vector2(0, -40)
	warm = WarmLight.install(world, title)


func tempo() -> float:
	return [1.12, 1.27, 1.42][phase - 1]


func inside(at: Vector2) -> Vector2:
	var r := world.room.rect.grow(-18.0)
	return at.clamp(r.position, r.end)


## True while it moves its own light, instead of letting it wander.
func steers() -> bool:
	return state != &"prowl"


## Once the light goes still for a bite it is too late to put it out.
func off_guard() -> bool:
	return wary <= 0.0 and state in [&"prowl", &"trawl_wind", &"trawl", &"mirage", &"warm_end"]


func think(dt: float) -> void:
	timer -= dt
	shown -= dt
	wary -= dt
	velocity = Vector2.ZERO
	if light:
		spot = light.global_position
	match state:
		&"start":
			_arrive(dt)
		&"prowl":
			_look_at_diver()
			sprite.frame = int(age * 5.0) % 4
			if timer <= 0.0:
				_next()
		&"dart":  # the light comes closer
			spot = inside(spot.move_toward(from, 270.0 * tempo() * dt))
			_look_at_diver()
			if timer <= 0.0:
				_clench()
		&"clench":
			sprite.frame = 4
			if timer < 0.18:
				shown = 0.3
			if timer <= 0.0:
				_bite()
		&"gape":  # jaws shut on nothing; a good time to hit it
			sprite.frame = 5 if timer > 0.45 / tempo() else 4
			shown = 0.2
			if timer <= 0.0:
				bites -= 1
				if bites > 0:
					_stalk()
				else:
					_rest(0.7 if not plan.is_empty() else 1.4)  # a lull after each round
		&"slip":  # out of sight, round to the side it starts from
			if timer <= 0.0:
				_aim_trawl()
		&"trawl_wind":
			sprite.frame = 4
			shown = 0.2 if phase < 3 else 0.0
			if timer <= 0.0:
				enter(&"trawl", 4.0)
				Sfx.play(&"trawl")
		&"trawl":
			_plough(dt)
		&"blind":
			sprite.frame = 7
			shown = 0.2
			sprite.offset = LIFT + Vector2(sin(age * 31.0) * 3.0, cos(age * 23.0) * 2.0)
			if randf() < dt * 14.0:
				world.fx.burst(global_position + Vector2(randf_range(-40, 40), 10), Art.SKY, 2, 70.0)
			if timer <= 0.0:
				sprite.offset = LIFT
				_relight()
		&"flare":
			sprite.frame = 4
			world.set_gloom(0.93 - 0.5 * clampf(1.0 - timer / 0.6, 0.0, 1.0), 0.1)
			if timer <= 0.0:
				_conjure()
		&"mirage":
			_mirage(dt)
		&"warm_wind":
			if timer <= 0.0:
				enter(&"warm", 4.2)
				warm.let_bite()
		&"warm":
			_glide(dt)
			_show_face()
			if timer <= 0.0:
				enter(&"warm_end", 1.4)
				gone = true
				wary = 0.0
				warm.calm()
				world.fx.text(spot + Vector2(0, -30), "It lingers", Art.GOLD, 10, 1.0)
		&"warm_end":  # close, bright and in reach
			warm.full = move_toward(warm.full, 26.0, 40.0 * dt)
			if timer <= 0.0:
				_douse_warm()
				bites = 1
				_clench(0.7)
		&"stalk":  # last phase: somewhere near, unseen
			if timer <= 0.0:
				_show_eyes()
		&"eyes":
			if timer <= 0.0:
				enter(&"pounce", 0.17)
				from = global_position
		&"pounce":
			sprite.frame = 5
			shown = 0.3
			global_position = from.lerp(_body_for(spot, true), clampf(1.0 - timer / 0.17, 0.0, 1.0))
			if timer <= 0.0:
				_bite()
	if light:
		light.global_position = spot
		light.still = state in [&"clench", &"gape", &"trawl_wind", &"warm_end"] or (state == &"mirage" and timer < 0.4)
	if state not in [&"pounce", &"stalk", &"eyes", &"blind", &"warm"] and not (phase == 3 and state == &"gape"):
		global_position = _body_for(spot, state == &"gape")
	_tempt()


func _body_for(at: Vector2, biting: bool) -> Vector2:
	return at + (Vector2(-21.0 * way, 8.0) if biting else Vector2(BODY.x * way, BODY.y))


func _look_at_diver() -> void:
	var dx := world.player.global_position.x - spot.x
	if absf(dx) > 22.0:
		way = signf(dx)


## Every light that burns draws the diver in, unless the anchor holds.
func _tempt() -> void:
	if Game.run.weakness != &"drawn":
		return
	var p := world.player
	var sum := Vector2.ZERO
	for e in world.enemies:
		if e is Lure and e.lit:
			var d := p.global_position.distance_to(e.global_position)
			if d > 6.0 and d < 240.0:
				sum += p.global_position.direction_to(e.global_position) * lerpf(PULL, 14.0, d / 240.0)
	p.drift += sum.limit_length(66.0)


# ------------------------------------------------------------------- entrance
## Black. One small light comes down through the water. Then the rest of it.
func _arrive(dt: float) -> void:
	if light == null:
		world.set_gloom(0.93, 0.8)
		light = _make_lure(true, -PI / 2.0)
		spot = inside(Vector2(world.player.global_position.x + 30.0, world.room.rect.position.y + 20.0))
	light.still = false
	if timer < 0.5:
		world._hint(&"boss_lure", "Put out the light that swings. The others lie")
	spot = inside(spot.move_toward(world.player.global_position + Vector2(20, -74), 62.0 * dt))
	_look_at_diver()
	if timer < 0.7 and shown <= 0.0:
		shown = 0.9
		sprite.frame = 5
		Sfx.play(&"roar", 0.0, 0.0, 0.7)
		Sfx.play(&"jaws")
		world.shake(6.0)
		world.fx.ring(global_position, 120.0, Art.GOLD, 0.6, 4.0)
	if timer <= 0.0:
		_rest(0.8)


func _make_lure(honest: bool, where: float) -> Lure:
	var at := inside(world.player.global_position + Vector2.from_angle(where) * Vector2(98.0, 80.0))
	var l: Lure = world.spawn(&"lure", at, {no_drop = true, instant = true, boss = true})
	l.begin(self, honest, where)
	return l


# ---------------------------------------------------------------- what comes next
func _rest(seconds: float) -> void:
	attacking = false
	enter(&"prowl" if phase < 3 else &"stalk", seconds / tempo())
	if phase == 3:
		bites = 0


func _next() -> void:
	attacking = true
	if plan.is_empty():
		match phase:
			1: plan.assign([&"bite", &"warm", &"trawl", &"suitors"])
			2: plan.assign([&"mirage", &"bite", &"warm", &"trawl", &"suitors", &"lights", &"bite"])
			3: plan.assign([&"bite", &"warm", &"suitors", &"bite", &"trawl", &"bite"])
	match plan.pop_front():
		&"bite":
			bites = 3
			_stalk()
		&"trawl":
			passes = 1 if phase == 1 else 2
			_slip_away()
		&"suitors":
			_call_suitors()
			_rest(0.4)
		&"warm":
			_grow_warm()
		&"mirage":
			if light == null:
				_rest(0.2)
				return
			for l in _others():
				l.snuff()
			enter(&"flare", 0.6)
			Sfx.play(&"mirage", 0.0)
			world.fx.ring(spot, 60.0, Art.GOLD, 0.6, 3.0)
			world._hint(&"boss_mirage", "Only one fish is real. Its light swings, the others only bob")
		&"lights":
			_shuffle_lights()
			_rest(0.9)


func _call_suitors() -> void:
	Sfx.play(&"sing", 0.0, -3.0, 1.5)
	for i in 1 + phase:
		if helpers_alive() < 5:
			var e := world.spawn(&"suitor", inside(global_position + Vector2.from_angle(randf() * TAU) * 30.0), {no_drop = true, instant = true})
			helpers.append(e)


# ----------------------------------------------------------------- warm light
## The light comes to the diver, grows, and moves off across the room. The fish is gone from beside it.
func _grow_warm() -> void:
	for l in _others():
		l.snuff()
	helpers_alive()
	for e in helpers.duplicate():  # the little ones can't stand it
		e.die(Hit.new(&"slam", 0.0))
	helpers.clear()
	if light == null:  # lights out: it lights this one for the purpose
		light = _make_lure(true, 0.0)
	light.set_lit(true)
	gone = true
	shown = 0.0
	wary = 0.0
	var wide: float = WARM[phase - 1]
	var r := world.room.rect.grow(-wide * 0.8)
	spot = world.player.global_position.clamp(r.position, r.end)
	light.global_position = spot
	warm.open(spot, wide, [1.0, 0.85, 0.7][phase - 1])
	warm.heading = spot.direction_to(world.room.rect.get_center()).rotated(randf_range(-0.7, 0.7))
	bend = randf_range(0.3, 0.6) * (1.0 if randf() < 0.5 else -1.0)
	enter(&"warm_wind", 1.2)
	world.set_gloom(1.0, 0.6)
	Sfx.play(&"warm_light")
	world.fx.text(world.player.global_position + Vector2(0, -34), "Stay in the light", Art.GOLD, 10, 1.6)
	world._hint(&"boss_warm", "This once, stay in its light. The dark outside bites, and can be hit when it shows its teeth")


func _glide(dt: float) -> void:
	warm.heading = warm.heading.rotated(bend * dt)
	var r := world.room.rect.grow(-warm.full * 0.75)
	var next: Vector2 = spot + warm.heading * [64.0, 71.0, 77.0][phase - 1] * dt
	if next.x < r.position.x or next.x > r.end.x:
		warm.heading.x = -warm.heading.x
	if next.y < r.position.y or next.y > r.end.y:
		warm.heading.y = -warm.heading.y
	spot = next.clamp(r.position, r.end)
	warm.middle = spot


## It is behind whichever jaws are showing at the edge, and can be hit there.
func _show_face() -> void:
	var s := warm.face()
	gone = s == null
	if s:
		way = 1.0 if spot.x > s.at.x else -1.0
		global_position = s.at + Vector2(-21.0 * way, 8.0)


func _douse_warm() -> void:
	if not warm.on:
		return
	warm.shut()
	gone = false
	world.set_gloom(1.0 if phase == 3 else 0.93, 0.4)
	if phase == 3 and light:
		light.snuff()
		light = null


# --------------------------------------------------------------------- mirage
## Its light flares, and there are three of it round the diver. Two are only light.
func _conjure() -> void:
	world.set_gloom(0.93, 0.5)
	world.shake(3.0)
	turning = randf() * TAU
	mirage_at = age
	enter(&"mirage", 5.2 / tempo())
	wary = 0.0
	for i in 2:
		var l := _make_lure(false, 0.0)
		l.held = true
		var ghost: Mirage = world.spawn(&"mirage", global_position, {no_drop = true, instant = true, boss = true})
		ghost.begin(self, l)
		_line_up(l, i + 1)
		ghost.follow()
	guess = light if randf() < 0.6 else _others()[0]
	spot = _round(0)
	way = signf(world.player.global_position.x - spot.x)
	world.fx.disc(world.player.global_position, 70.0, Color(Art.GOLD, 0.5), 0.3)


func _round(i: int) -> Vector2:
	return inside(world.player.global_position + Vector2.from_angle(turning + i * TAU / 3.0) * RING)


func _line_up(l: Lure, i: int) -> void:
	l.global_position = _round(i)


func _mirage(dt: float) -> void:
	shown = 0.2
	sprite.frame = int(age * 5.0) % 4
	if timer > 0.4:  # they turn slowly, then go still all at once
		turning += 0.5 * tempo() * dt
		spot = spot.move_toward(_round(0), 90.0 * tempo() * dt)
		var i := 0
		for l in _others():
			i += 1
			l.global_position = l.global_position.move_toward(_round(i), 90.0 * tempo() * dt)
			l.still = false
	else:
		for l in _others():
			l.still = true
	_look_at_diver()
	if timer <= 0.0:
		_end_mirage()
		bites = 2
		_stalk()


func _end_mirage() -> void:
	for l in _others():
		l.snuff()
	wary = maxf(wary, 3.0)


## The anchor went through a fish that isn't there.
func fooled(at: Vector2) -> void:
	if dying >= 0.0 or state != &"mirage":
		return
	world.fx.text(at + Vector2(0, -34), "Nothing there", Art.CORAL, 10, 0.9)
	Sfx.play(&"lure_out", 0.0, -3.0, 1.3)
	_end_mirage()
	bites = 2
	spot = inside(world.player.global_position + world.player.global_position.direction_to(spot) * 60.0)
	_stalk()


# --------------------------------------------------------------------- lights
func _others() -> Array[Lure]:
	var out: Array[Lure] = []
	for e in world.enemies:
		if e is Lure and e != light and not e.dead:
			out.append(e)
	return out


## All of them go out and come back in other places, one true and two that lie.
func _shuffle_lights() -> void:
	for l in _others():
		l.snuff()
	if light == null:
		return
	var turn := randf() * TAU
	light.slot = turn
	spot = inside(world.player.global_position + Vector2.from_angle(turn) * Vector2(98.0, 80.0))
	light.global_position = spot
	Sfx.play(&"lure_on", 0.0)
	for i in 2:
		_make_lure(false, turn + (i + 1) * TAU / 3.0)


## The anchor has struck a light.
func lure_hit(l: Lure) -> void:
	if dying >= 0.0:
		return
	if towing:  # the hook tears loose, light and all
		_torn_jaw()
		return
	if state == &"mirage" and l != light:
		fooled(l.global_position)
		return
	if l == light:
		_go_blind([2.6, 2.3, 2.0][phase - 1])
		return
	world.fx.burst(l.global_position, Art.GOLD, 12, 120.0)
	world.fx.text(l.global_position + Vector2(0, -26), "False", Art.CORAL)
	Sfx.play(&"lure_out", 0.0, -3.0, 1.3)
	var at := l.global_position
	l.snuff()
	if light and state in [&"prowl", &"dart"]:  # and it bites from there
		spot = at
		light.global_position = at
		bites = 1
		_clench(0.5)


func _go_blind(seconds: float) -> void:
	_douse_warm()
	if light:
		light.snuff()
		light = null
	for l in _others():
		l.snuff()
	towing = false
	attacking = false
	world.fx.cancel(warning)
	enter(&"blind", seconds)
	Sfx.play(&"lure_out", 0.0)
	Sfx.play(&"roar", 0.0, -2.0, 1.4)
	world.hitstop(0.1)
	world.shake(5.0)
	world.fx.burst(spot + Vector2(0, -10), Art.GOLD, 30, 200.0, {size = 3.0})
	world.fx.text(spot + Vector2(0, -34), "BLIND", Art.GOLD, 20, 1.1)


func _relight() -> void:
	if phase == 3:
		_rest(0.4)
		_next()
		return
	wary = 5.5
	light = _make_lure(true, randf() * TAU)
	spot = inside(world.player.global_position + Vector2.from_angle(light.slot) * Vector2(172.0, 140.0))
	light.global_position = spot
	_rest(0.3)


# ---------------------------------------------------------------------- bites
func _stalk() -> void:
	if phase == 3:
		enter(&"stalk", 0.4 / tempo())
		return
	from = lead([0.35, 0.45, 0.5][phase - 1])
	enter(&"dart", 0.36 / tempo())


func _clench(seconds := 0.7) -> void:
	enter(&"clench", seconds / tempo())
	warning = world.fx.warn_circle(spot, JAWS, timer)
	Sfx.play(&"clam_open", 0.05, -6.0, 0.7)


## Lights out: its eyes and teeth catch the lamp for a moment, over there.
func _show_eyes() -> void:
	var p := world.player.global_position
	if bites <= 0:
		_next()
		if state != &"stalk":
			return
	var turn := randf() * TAU
	for i in 8:
		var at := p + Vector2.from_angle(turn + i * TAU / 8.0) * Vector2(112.0, 84.0)
		if world.room.rect.grow(-16.0).has_point(at):
			global_position = at
			break
	way = 1.0 if p.x > global_position.x else -1.0
	spot = lead(0.4)
	enter(&"eyes", 0.76 / tempo())
	_false_eyes(p, turn)
	warning = world.fx.warn_circle(spot, JAWS, timer + 0.17)
	Sfx.play(&"sing", 0.05, -8.0, 0.5)


## In the dark it has more eyes than it should. The false ones blink.
func _false_eyes(p: Vector2, turn: float) -> void:
	false_eyes.clear()
	for i in [3, 5]:
		var at := p + Vector2.from_angle(turn + i * TAU / 8.0) * Vector2(112.0, 84.0)
		if world.room.rect.grow(-16.0).has_point(at) and at.distance_to(global_position) > 70.0:
			false_eyes.append(at)


func _bite() -> void:
	enter(&"gape", (0.6 if bites > 1 else 0.95) / tempo())
	global_position = _body_for(spot, true)
	shown = 0.5
	Sfx.play(&"jaws", 0.04)
	world.shake(4.0)
	world.fx.ring(spot, JAWS + 6.0, Art.CREAM, 0.22, 4.0)
	world.fx.burst(spot, Art.CREAM, 14, 170.0)
	world.smash_props(spot, JAWS)
	world.hurt_player_circle(spot, JAWS - 1.0, title)


# ---------------------------------------------------------------------- trawl
func _slip_away() -> void:
	enter(&"slip", 0.35)
	gone = true
	shown = 0.0
	if light:
		light.set_lit(false)


func _aim_trawl() -> void:
	gone = false
	var r := world.room.rect
	way = 1.0 if world.player.global_position.x > r.get_center().x else -1.0  # from the far side
	spot = Vector2(r.position.x + 34.0 if way > 0.0 else r.end.x - 34.0,
		clampf(lead(0.2).y, r.position.y + 30.0, r.end.y - 26.0))
	if light:
		light.set_lit(true)
		light.global_position = spot
	global_position = _body_for(spot, false)
	enter(&"trawl_wind", 0.8 / tempo())
	warning = world.fx.warn_line(Vector2(r.position.x, spot.y), Vector2(r.end.x, spot.y), MOUTH * 2.0, timer)
	Sfx.play(&"clam_open", 0.0, 0.0, 0.6)
	world._hint(&"boss_trawl", "Leave the anchor in its way, and haul once it bites")


func mouth() -> Vector2:
	return spot + Vector2(-16.0 * way, 4.0)


func _plough(dt: float) -> void:
	sprite.frame = 6
	shown = 0.2
	var p := world.player
	var iron := p.anchor
	var before := mouth()
	spot.x += way * PLOUGH * tempo() * (0.6 if towing else 1.0) * dt
	world.shake(2.0)
	world.smash_props(mouth(), MOUTH)
	world.fx.burst(mouth() + Vector2(0, randf_range(-MOUTH, MOUTH)), Art.FOAM, 2, 120.0, {dir = Vector2(-way, 0), spread = 1.0})
	if towing:
		if iron.state == Anchor.RETURNING or iron.state == Anchor.HELD:  # pulled: it tears out of the jaw
			_torn_jaw()
			return
		iron.pin(mouth())
		p.iframes = maxf(p.iframes, 0.12)
		var pull := mouth() - p.global_position
		if pull.length() > 56.0:
			p.shove += pull.normalized() * PLOUGH * tempo() * 0.7
	elif iron.state in [Anchor.STUCK, Anchor.FLYING] and Feature.near_segment(iron.global_position, before, mouth()) < 23.0:
		towing = true
		iron.pin(mouth())
		Sfx.play(&"hook")
		world.shake(4.0)
		world.fx.text(mouth() + Vector2(0, -30), "Hooked! Haul!", Art.GOLD, 10, 1.0)
	else:
		world.hurt_player_segment(before, mouth(), MOUTH - 3.0, title)
	var r := world.room.rect
	if (way > 0.0 and spot.x > r.end.x - 22.0) or (way < 0.0 and spot.x < r.position.x + 22.0):
		if towing:
			towing = false
			iron.global_position = world.room.nearest_fit(iron.global_position, 5.0)
		world.shake(4.0)
		Sfx.play(&"smack")
		passes -= 1
		if passes > 0:
			_slip_away()
		else:
			bites = 0
			enter(&"gape", 0.8 / tempo())


func _torn_jaw() -> void:
	towing = false
	hurt(Hit.new(&"wall", 60.0 * (1.0 + 0.11 * Game.run.level()), Vector2.ZERO, 0.0, mouth()))
	world.fx.burst(mouth(), Art.RED, 24, 190.0, {size = 3.0})
	if dying < 0.0:
		_go_blind(2.0)


# --------------------------------------------------------------------- damage
func hurt(hit: Hit) -> bool:
	if dying >= 0.0 or gone:
		return false
	if hit.kind != &"wall":
		match state:
			&"blind": hit.damage *= BLIND_TIMES
			&"gape", &"warm": hit.damage *= 1.2
			&"eyes":  # struck in the face just as it shows itself
				hit.damage *= 1.2
				var full := hit.kind not in [&"throw", &"haul"] or world.player.anchor.swing > 0.72
				if super(hit) and dying < 0.0 and full and wary <= 0.0:
					wary = 9.0
					_go_blind(1.7)
				return true
			_: hit.damage *= 0.35  # a glancing blow in the dark
	if state != &"warm":
		shown = maxf(shown, 0.5)
	return super(hit)


func on_phase(n: int) -> void:
	plan.clear()
	_douse_warm()
	towing = false
	gone = false
	world.fx.cancel(warning)
	world.shake(6.0)
	world.fx.ring(global_position, 130.0, Art.GOLD, 0.6, 5.0)
	Sfx.play(&"roar", 0.0, 0.0, 0.8 - 0.05 * n)
	if light:
		light.set_lit(true)
	if n == 3:  # lights out
		if light:
			light.snuff()
			light = null
		for l in _others():
			l.snuff()
		Sfx.play(&"lure_out", 0.0)
		world.set_gloom(1.0, 0.6)
		world.fx.text(world.player.global_position + Vector2(0, -34), "Lights out", Art.SILVER, 10, 1.4)
		if state != &"blind":
			_rest(1.1)
	elif state != &"blind":
		if light == null:
			light = _make_lure(true, randf() * TAU)
		_rest(0.8)


func can_shrug() -> bool:
	return state not in [&"start", &"trawl", &"slip", &"pounce", &"flare", &"mirage", &"warm_wind", &"warm", &"warm_end"] and not (state == &"blind" and timer > 0.9)


func die(hit: Hit) -> void:
	if dying >= 0.0:
		return
	towing = false
	_douse_warm()
	if light:
		light.snuff()
		light = null
	for l in _others():
		l.snuff()
	world.fx.cancel(warning)
	super(hit)
	world.set_gloom(0.35, 0.8)
	Sfx.play(&"roar", 0.0, 0.0, 0.55)


func on_death() -> void:
	warm.remove()


## It lights up once more, all of it, and goes down with the light still swinging.
func go_down(dt: float) -> void:
	shown = 1.0
	sprite.frame = 7 if dying < 2.0 else 4
	world.shake(2.5 if dying < 2.0 else 1.0)
	if randf() < dt * 16.0:
		world.fx.burst(global_position + Vector2(randf_range(-50, 50), randf_range(-34, 16)), [Art.GOLD, Art.CREAM, Art.ORANGE].pick_random(), 7, 140.0)
	if dying > 1.6:
		sprite.offset.y += 14.0 * dt
		sprite.rotation = move_toward(sprite.rotation, 0.35 * way, dt * 0.3)
		if randf() < 0.4:
			world.fx.bubbles(global_position + Vector2(randf_range(-40, 40), 0), 2)
	if dying > 2.9:
		world.set_gloom(0.0, 1.4)


# --------------------------------------------------------------------- drawing
func _paint() -> void:
	super()
	sprite.flip_h = way < 0.0
	var want := 1.0 if shown > 0.0 else (0.05 if phase < 3 else 0.0)
	if gone and dying < 0.0:
		want = 0.0
	if dying > 2.0:
		want = 1.0 - smoothstep(2.4, 3.4, dying)
	sheen.energy = sprite.modulate.a * 0.9 if shown > 0.0 else 0.0
	sprite.modulate.a = move_toward(sprite.modulate.a, want, 0.12 if want > sprite.modulate.a else 0.045)


func _move(_motion: Vector2) -> void:
	pass


func tick(dt: float) -> void:
	super(dt)
	if not dead:
		eyes.queue_redraw()
		queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2(0, 14), 0.0, Vector2(1.0, 0.35))
	draw_circle(Vector2.ZERO, 42.0, Color(Art.INK, 0.5 * sprite.modulate.a))


## Only the eyes and the teeth, a moment before the last-phase bite.
func _draw_eyes() -> void:
	var glint := 0.0
	if state == &"eyes":
		glint = minf(1.0, (0.76 / tempo() - timer) * 6.0)
	elif phase == 3 and state == &"trawl_wind":
		glint = 1.0
	elif state == &"clench":
		glint = 0.75
	if glint <= 0.0 or gone:
		return
	var sheet := Art.tex("lantern")
	if state == &"eyes":
		for at in false_eyes:
			if int((age + at.x) * 7.0) % 3 == 0:
				continue
			var to := signf(world.player.global_position.x - at.x)
			eyes.draw_set_transform(at - global_position + sprite.offset, 0.0, Vector2(to, 1.0))
			eyes.draw_texture_rect_region(sheet, Rect2(-CELL / 2.0, CELL), Rect2(CELL.x * 8.0, 0, CELL.x, CELL.y), Color(1, 1, 1, glint))
	eyes.draw_set_transform(sprite.offset, 0.0, Vector2(way, 1.0))
	eyes.draw_texture_rect_region(sheet, Rect2(-CELL / 2.0, CELL), Rect2(CELL.x * 8.0, 0, CELL.x, CELL.y), Color(1, 1, 1, glint))
	eyes.draw_set_transform(Vector2.ZERO)


# ------------------------------------------------------------------- for the bot
func peril(at: Vector2) -> float:
	if state == &"trawl" and not towing and Feature.near_segment(at, mouth(), mouth() + Vector2(way * 170.0, 0)) < MOUTH + 8.0:
		return 1.8
	if state == &"warm" or (state == &"warm_wind" and timer < 0.5):
		return clampf((at.distance_to(spot) - warm.full + 14.0) / 14.0, 0.0, 1.5)
	return 0.0


func advice(p: Player) -> Dictionary:
	var here := p.global_position
	if towing:
		return {haul = true, stand = here, must = true}
	if state in [&"blind", &"gape", &"eyes"]:
		return {}
	if state in [&"warm_wind", &"warm"]:
		var close := state == &"warm" and timer < 0.6  # off to one side, with room to swing when it stops
		return {stand = spot + (spot.direction_to(here) * 38.0 if close else warm.heading * 10.0), pull = 2.5, at = global_position, wait = gone or timer < 0.5, must = true}
	if state == &"warm_end" and light:
		return {at = light.global_position, stand = spot + spot.direction_to(here) * 60.0, must = true}
	if state in [&"trawl", &"trawl_wind", &"clench"]:
		return {wait = state != &"clench", stand = Vector2(here.x, spot.y + (70.0 if here.y > spot.y else -70.0)), pull = 1.2}
	if state == &"mirage" and is_instance_valid(guess):
		return {at = guess.global_position, stand = here, wait = age - mirage_at < 0.9, must = true}
	if light and light.lit:
		return {at = light.global_position, stand = light.global_position + light.global_position.direction_to(here) * 90.0, must = true}
	return {wait = true, stand = world.room.rect.get_center(), pull = 0.6}
