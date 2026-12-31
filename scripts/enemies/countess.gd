class_name Countess
extends Boss
## The Trench's other boss, a vampire squid in evening dress. She glides, throws her candles and hides among
## copies of herself. Inside her cloak nothing gets at her from the front: throw past her, then haul the
## anchor in through her back. When she holds out her hand she is after the chain. Every blow she lands
## feeds her, and from the second phase on there are moments when every blow she takes does too, while
## drops of blood float to her: break them all and she chokes.

const GLIDE := 360.0
const HEM := 14.0  ## half the width of what a glide cuts
const FLOAT := Vector2(0, -30)
const THIRST := 4.5  ## seconds she turns blows into health
const SIP := 0.01  ## of her health, for every drop that gets to her
const CHOKED := 1.8  ## seconds she lies open after losing all four
const TOPPLED := 1.3  ## and after losing her balance
const ASK := 0.6  ## seconds before the hand is out
const REACH := 20.0  ## how near the chain has to run for her to take it
const TAUT := 0.6  ## seconds she only holds the chain, before she reels it in
const REEL := 250.0
const MASQUE := [0.0, 6.5, 5.5]  ## seconds she dances among her copies, per phase
const CUE := 1.45  ## between two glides of that dance, whoever takes them
const HOME := 0.02  ## of her health, for every copy that gets back to her
const HOMES := 4  ## how many of them can do her good in one phase, or a fight could go on for ever
const TORN_TIMES := 2.3  ## damage while she lies there with her cloak torn

var plan: Array[StringName] = []
var aim := Vector2.RIGHT
var left := 0.0
var glides := 0
var guard := Vector2.DOWN  ## the way the shut cloak faces; its back is open
var orbit := 0.0
var spin := 1.0
var lights: Array[float] = []  ## angles of the candles still circling
var flare := 0.0  ## how far out they are
var copies: Array = []
var masque := 0.0  ## seconds of it left
var cue := 0.0  ## until the next of the three glides
var seat := 0  ## her place in the ring, 0..2
var ring := 0.0  ## and which way that is turned
var homes := 0  ## copies she has taken back in this phase
var turns := 0  ## glides left in the waltz
var middle := Vector2.ZERO  ## of the dance
var thirst := 0.0  ## seconds of it left
var blood: BloodDrops
var drunk := 0  ## air she has taken; it comes back when she dies
var glow := Node2D.new()
var arm := Node2D.new()  ## the one she holds out


func ready_up() -> void:
	title = "the Countess"
	boss = true
	max_hp = 3400.0
	cuts = [0.6, 0.25]
	radius = 17.0
	weight = 800.0
	speed = 66.0
	touch = false
	flying = true
	pearls = 25
	death_time = 3.0
	gasps = false  # she keeps it all
	hug_reach = 34.0
	hug_blast = 42.0
	hug_patience = 0.55
	timer = 1.7
	collision_mask = 0
	set_sprite("countess", 9, FLOAT)
	arm.material = Art.unlit()
	arm.draw.connect(_draw_arm)
	add_child(arm)
	glow.material = Art.unlit(true)
	glow.draw.connect(_draw_glow)
	add_child(glow)
	blood = BloodDrops.install(world, self)


func tempo() -> float:
	return [1.0, 1.12, 1.28][phase - 1]


func think(dt: float) -> void:
	timer -= dt
	_thirst(dt)
	_masquerade(dt)
	velocity = Vector2.ZERO
	var d := to_player()
	match state:
		&"start":  # comes down with her arms up, lighting one candle after another
			sprite.frame = 4
			var k := clampf(1.0 - timer / 1.7, 0.0, 1.0)
			sprite.offset.y = FLOAT.y - 60.0 * (1.0 - k) * (1.0 - k)
			sprite.modulate.a = minf(1.0, k * 2.0)
			_circle(int(k * 8.0), 34.0)
			if k == 0.0 or (age < dt * 1.5):
				world.set_gloom(0.35, 1.5)
				Sfx.play(&"countess_laugh")
			if timer <= 0.0:
				lights.clear()
				world.shake(2.0)
				_rest(0.4)
		&"hover":
			_float_about(d, dt)
			if timer <= 0.0:
				_next()
		&"glide_wind":
			sprite.frame = 4 if timer > 0.2 else 5
			velocity = -aim * 20.0
			if timer <= 0.0:
				enter(&"glide", 3.0)
				Sfx.play(&"zip", 0.05, -2.0, 0.7)
		&"glide":
			_glide(dt)
		&"blood_wind":
			sprite.frame = 4
			sprite.offset.y = FLOAT.y - 8.0 * sin(clampf(1.0 - timer / 0.9, 0.0, 1.0) * PI)
			if randf() < dt * 40.0:  # it comes to her from all sides
				var out := Vector2.from_angle(randf() * TAU)
				world.fx.burst(global_position + Vector2(0, -20) + out * 54.0, Art.RED, 1, 150.0, {dir = -out, spread = 0.1, life = 0.35, size = 3.0})
			if timer <= 0.0:
				_drink_up()
		&"candles_wind":
			sprite.frame = 4
			_circle(8, 46.0 * (1.0 - timer / 0.55))
			if timer <= 0.0:
				enter(&"candles", 0.45)
		&"candles":
			_float_about(d, dt * 0.6)
			sprite.frame = 4
			if timer <= 0.0:
				timer = 0.26 / tempo()
				_throw_candle()
				if lights.is_empty():
					_rest(0.5)
		&"ink":
			sprite.frame = 4
			if timer <= 0.0:
				_split()
		&"fan":  # out of the cloud, one of three
			global_position = global_position.lerp(place(seat), 1.0 - exp(-9.0 * dt))
			sprite.frame = int(age * 6.0) % 4
			face(d)
			if timer <= 0.0:
				gone = false
				enter(&"among", 0.0)
		&"among":
			sway(self, seat, dt)
			if masque <= 0.0:
				_rest(0.5)
		&"cloak_wind":
			sprite.frame = 4
			face(d)
			guard = d.normalized()
			sprite.offset.y = FLOAT.y - 4.0 * sin(clampf(1.0 - timer / 0.7, 0.0, 1.0) * PI)
			if timer <= 0.0:
				enter(&"cloak", [3.4, 3.2, 3.0][phase - 1])
				Sfx.play(&"cloak_shut")
				squash(0.25)
		&"cloak":
			_cloaked(d, dt)
		&"hand_wind":
			sprite.frame = 0
			face(d)
			if timer <= 0.0:
				enter(&"hand", 1.2)
		&"hand":
			sprite.frame = 0
			face(d)
			if _chain_in_reach():
				world.fx.bolt(hand(), world.player.anchor.global_position, Art.GOLD)
				_tear("OFF BALANCE", TOPPLED)
			elif timer <= 0.0:
				_rest(0.2)
		&"reel":
			_reel()
		&"torn":
			sprite.frame = 8
			sprite.offset = FLOAT + Vector2(sin(age * 40.0), 6)
			if timer <= 0.0:
				sprite.offset = FLOAT
				_rest(0.25)
		&"waltz":
			_waltz(dt)


func _rest(seconds: float) -> void:
	attacking = false
	sprite.rotation = 0.0
	enter(&"hover", seconds * 0.35 / tempo())


func _next() -> void:
	attacking = true
	if plan.is_empty():
		_deal()
	_last = plan.pop_front()
	match _last:
		&"glide":
			glides = phase
			_aim_glide(0.72)
		&"blood":
			enter(&"blood_wind", 0.9)
			world._hint(&"boss_blood", "While she glows red, hitting her heals her. Throw at the blood instead")
			Sfx.play(&"vampire", 0.0)
		&"candles":
			enter(&"candles_wind", 0.55)
			Sfx.play(&"candle")
		&"cloak":
			enter(&"cloak_wind", 0.7)
			world._hint(&"boss_cloak", "Throw past her, then haul in through her open back")
			Sfx.play(&"cloak_open", 0.0, -2.0)
		&"invite":
			enter(&"hand_wind", ASK)
			world._hint(&"boss_invite", "Never throw at her open hand. If the chain is already out when she takes it, she falls")
			Sfx.play(&"candle", 0.0, 0.0, 0.8)
			Sfx.play(&"cloak_open", 0.0, -8.0, 1.8)
		&"ink":
			enter(&"ink", 0.5)
			Sfx.play(&"burst", 0.0, 0.0, 0.6)
			world.fx.warn_circle(global_position, 40.0, 0.5)
		&"waltz":
			Sfx.play(&"countess_laugh")
			turns = 5
			middle = world.player.global_position
			orbit = (global_position - middle).angle()
			_copy().dance(self)
			enter(&"waltz", 0.9)


## Shuffles a fresh round of moves. She never opens with a trap, does the same thing twice running, or
## shuts the cloak right after holding out her hand.
func _deal() -> void:
	match phase:
		1: plan.assign([&"glide", &"glide", &"candles", &"cloak", &"invite"])
		2: plan.assign([&"glide", &"glide", &"candles", &"cloak", &"invite", &"blood", &"ink"])
		3: plan.assign([&"blood", &"waltz", &"cloak", &"candles", &"ink", &"invite"])
	plan.shuffle()
	while not _well_dealt():
		plan.shuffle()


func _well_dealt() -> bool:
	if _last == &"" and plan[0] not in [&"glide", &"candles"]:
		return false
	var before := _last
	for move in plan:
		if move == before or (before == &"invite" and move == &"cloak"):
			return false
		before = move
	return true


# ------------------------------------------------------------- the open hand
## Where the hand is, on the side of the diver.
func hand() -> Vector2:
	var d := to_player()
	return global_position + d.normalized() * clampf(d.length() - 12.0, 16.0, 40.0)


## The anchor rests in the floor and the chain runs past her: she takes it, and it holds.
func _chain_in_reach() -> bool:
	var p := world.player
	var iron := p.anchor
	return iron.holding() and iron.folds.is_empty() and iron.global_position.distance_to(p.global_position) > 50.0 \
			and Feature.near_segment(global_position, p.global_position, iron.global_position) < REACH


## She has the anchor, and reels in whoever is at the other end.
func _catch() -> void:
	enter(&"reel", 2.4)
	world.player.anchor.pin(hand())
	world.hitstop(0.08)
	world.shake(3.0)
	Sfx.play(&"hook")
	Sfx.play(&"countess_laugh", 0.0, -4.0, 1.2)
	world.fx.ring(hand(), 26.0, Art.RED, 0.3, 3.0)
	world.fx.text(world.player.global_position + Vector2(0, -26), "Roll!" if world.player.roll_wait() < TAUT else "Haul!", Art.GOLD, 10, 1.2)


func _reel() -> void:
	var p := world.player
	var iron := p.anchor
	var d := -to_player()
	sprite.frame = 0
	face(-d)
	if p.state == Player.ROLL:  # out of it, and she is left holding nothing
		world.fx.text(p.global_position + Vector2(0, -26), "Slipped away", Art.MINT)
		_let_go()
		_rest(0.9)
	elif iron.state != Anchor.STUCK:  # wrenched loose; she comes after it
		Game.run.streak = 0
		_spare(iron)
		glides = 1
		_aim_glide(0.72)
	elif timer <= 0.0:
		_let_go()
		_rest(0.3)
	elif timer < 2.4 - TAUT and d.length() < 32.0:
		Sfx.play(&"bite")
		world.fx.burst(p.global_position, Art.RED, 14, 140.0)
		world.hurt_player_circle(p.global_position, 4.0, title)
		_let_go()
		_rest(0.7)
	else:
		iron.pin(hand())
		p.snared = true
		p.shove += d.normalized() * (REEL if timer < 2.4 - TAUT else 24.0)


func _let_go() -> void:
	var iron := world.player.anchor
	if state == &"reel" and iron.state == Anchor.STUCK:
		iron.haul()
		_spare(iron)


## The anchor leaving her hand is not a blow.
func _spare(iron: Anchor) -> void:
	iron._hit[self] = true


# --------------------------------------------------------------- the red thirst
func _drink_up() -> void:
	thirst = THIRST
	_redden(true)
	world.shake(2.5)
	world.fx.ring(global_position + Vector2(0, -20), 70.0, Art.RED, 0.45, 4.0)
	world.fx.text(global_position + Vector2(0, -66), "Thirsty", Art.CORAL, 10, 1.2)
	blood.pour(THIRST)
	world._hint(&"boss_toast", "Break the four drops before they get to her, and she chokes")
	_rest(0.2)


func _thirst(dt: float) -> void:
	if thirst <= 0.0:
		return
	thirst -= dt
	if randf() < dt * 12.0:
		world.fx.burst(global_position + Vector2(randf_range(-20, 20), -4), Art.RED, 1, 24.0, {rise = 40.0, life = 0.7, size = 2.0})
	if thirst <= 0.0:
		_sober()
		Sfx.play(&"candle", 0.0, -4.0, 0.6)


func _sober() -> void:
	thirst = 0.0
	_redden(false)
	blood.spill()


func _redden(on: bool) -> void:
	sprite.material.set_shader_parameter("rim", Art.RED if on else Color(0, 0, 0, 0))


## Never climbs back into a phase that is over.
func _drink(amount: float, from: Vector2) -> void:
	var most: float = max_hp * (cuts[phase - 2] if phase > 1 else 1.0)
	var gain := minf(amount, most - hp)
	Sfx.play(&"drink", 0.08)
	_flash = 0.3
	squash(0.12)
	if gain > 0.0:
		hp += gain
		world.fx.text(global_position + Vector2(randf_range(-10, 10), -44), "+%d" % ceili(gain), Art.CORAL)
	world.fx.bolt(from, global_position + Vector2(0, -20), Art.RED)


## One of the drops has reached her.
func sip(from: Vector2) -> void:
	_drink(max_hp * SIP, from)


## All of them broken, and nothing to swallow.
func choke() -> void:
	_break_off()
	_sober()
	_tear("CHOKES", CHOKED)


# ------------------------------------------------------------------- floating
func _float_about(d: Vector2, dt: float) -> void:
	orbit += spin * dt * 0.7
	if randf() < dt * 0.4:
		spin = -spin
	var want := world.player.global_position + Vector2.from_angle(orbit) * 104.0 * Vector2(1.0, 0.8)
	velocity = (_inside(want) - global_position).limit_length(1.0) * speed * tempo()
	if absf(angle_difference(orbit, (-d).angle())) > 1.2:  # never swings through the diver
		orbit = (-d).angle()
	face(d)
	sprite.frame = int(age * 6.0) % 4
	sprite.offset.y = FLOAT.y + sin(age * 3.0) * 2.0


func _inside(at: Vector2) -> Vector2:
	var r := world.room.rect.grow(-26.0)
	return at.clamp(r.position, r.end)


# --------------------------------------------------------------------- glide
func _aim_glide(seconds: float) -> void:
	var to := lead([0.25, 0.32, 0.38][phase - 1])
	aim = global_position.direction_to(to)
	left = global_position.distance_to(_inside(global_position + aim * (global_position.distance_to(to) + 95.0)))
	face(aim)
	seconds /= tempo()
	enter(&"glide_wind", seconds)
	warning = world.fx.warn_line(global_position, global_position + aim * left, HEM * 2.0, seconds)
	Sfx.play(&"cloak_open", 0.08, -8.0, 1.5)


func _glide(dt: float) -> void:
	sprite.frame = 5
	sprite.rotation = aim.angle() if aim.x >= 0.0 else wrapf(aim.angle() - PI, -PI, PI)
	var before := global_position
	var go := minf(GLIDE * dt, left)
	global_position += aim * go
	left -= go
	world.hurt_player_segment(before, global_position, HEM, title)
	world.smash_props(global_position, 14.0)
	if int(age * 24.0) != int((age - dt) * 24.0):
		world.fx.ghost(sprite, Color(Art.RED, 0.5), 0.25)
	if left > 0.5:
		return
	sprite.rotation = 0.0
	glides -= 1
	if turns > 0:
		orbit = (global_position - middle).angle()
		enter(&"waltz", 0.55)
	elif masque > 0.0:
		enter(&"among", 0.0)
	elif glides > 0:
		_aim_glide(0.62)
	else:
		_rest(0.75)


# ------------------------------------------------------------------- candles
func _circle(count: int, out: float) -> void:
	flare = maxf(out, 0.0)
	lights.clear()
	for i in count:
		lights.append(i * TAU / 8.0)


func _light_at(i: int) -> Vector2:
	return Vector2.from_angle(lights[i] + age * 3.2) * flare * Vector2(1.0, 0.8) + Vector2(0, -22)


func _throw_candle() -> void:
	if lights.is_empty():
		return
	var from := global_position + _light_at(0)
	var dir := from.direction_to(lead(0.4 if lights.size() % 2 else 0.1))
	world.bullets.fire(&"candle", from, dir * (145.0 + 16.0 * phase), {source = title, life = 3.2})
	lights.pop_front()
	Sfx.play(&"candle", 0.12, -6.0, 1.3)


# ----------------------------------------------------------- ink and the copies
func _copy() -> Node:
	var c := world.spawn(&"countess_copy", global_position, {no_drop = true, instant = true, boss = true})
	copies.append(c)
	return c


## Three of her come out of the cloud and dance round the diver, taking turns to glide and changing places.
## They look and sound the same. Only the shadow of a copy skips a beat now and then.
func _split() -> void:
	if thirst > 0.0:  # the red would give her away
		_sober()
	lights.clear()
	gone = true
	world.fx.disc(global_position + Vector2(0, -20), 46.0, Art.SKY, 0.35)
	world.fx.burst(global_position + Vector2(0, -20), Art.SKY, 34, 190.0, {size = 4.0, life = 0.8})
	world.fx.burst(global_position + Vector2(0, -20), Art.MINT, 14, 120.0, {size = 3.0, life = 0.9})
	world.shake(2.5)
	middle = world.player.global_position
	ring = randf() * TAU
	var seats := [0, 1, 2]
	seats.shuffle()
	seat = seats[0]
	masque = MASQUE[phase - 1]
	cue = 1.0
	enter(&"fan", 0.55)
	for i in 2:
		_copy().fan_out(self, seats[i + 1])
	world._hint(&"boss_copies", "Burst her copies before they go back to her, or she drinks them")


func place(i: int) -> Vector2:
	return _inside(middle + Vector2.from_angle(ring + i * TAU / 3.0) * Vector2(116.0, 96.0))


## How all three of them move while they wait for their turn.
func sway(who: Enemy, i: int, dt: float) -> void:
	who.global_position = who.global_position.move_toward(place(i), 210.0 * dt)
	who.sprite.frame = int(age * 6.0 + i * 1.7) % 4
	who.sprite.offset.y = FLOAT.y + sin(age * 3.0 + i * 2.1) * 2.0
	who.face(who.to_player())


## Picks who glides next, and has them change places behind the diver's back. When the time is up, whoever is left goes home to her.
func _masquerade(dt: float) -> void:
	if masque <= 0.0:
		return
	masque -= dt
	ring += 0.5 * dt
	middle = middle.lerp(world.player.global_position, 1.0 - exp(-1.6 * dt))
	copies = copies.filter(func(c: Variant) -> bool: return is_instance_valid(c) and not c.dead)
	if copies.is_empty():
		masque = 0.0
		return
	if masque <= 0.0:
		for c: Variant in copies:
			c.go_home()
		return
	cue -= dt
	if cue > 0.0 or masque < 0.9:
		return
	cue = CUE / tempo()
	var idle := copies.filter(func(c: Variant) -> bool: return c.waiting())
	if state == &"among":
		idle.append(self)
	if idle.is_empty():
		return
	var one: Variant = idle.pick_random()
	var other: Variant = idle.pick_random()
	if other != one:
		var was: int = one.seat
		one.seat = other.seat
		other.seat = was
	if one == self:
		glides = 1
		_aim_glide(0.68)
	else:
		one.take_turn(0.68)


## A copy is back, and with it what it was made of.
func take_back(from: Vector2) -> void:
	homes += 1
	if homes > HOMES:
		return
	_drink(max_hp * HOME, from)
	world.fx.text(global_position + Vector2(0, -66), "Whole again", Art.CORAL, 10, 1.1)


# --------------------------------------------------------------------- cloak
func _cloaked(d: Vector2, dt: float) -> void:
	var turn := [1.15, 1.35, 1.6][phase - 1] * dt as float
	guard = guard.rotated(clampf(guard.angle_to(d), -turn, turn)).normalized()
	velocity = d.normalized() * (28.0 + 8.0 * phase) if d.length() > 30.0 else Vector2.ZERO
	sprite.flip_h = false
	sprite.frame = 7 if guard.y < -0.35 else 6  # when it faces away we look into the open back
	sprite.offset = FLOAT + Vector2(sin(age * 24.0) * 0.8, 0)
	world.hurt_player_circle(global_position, radius + 5.0, title)
	if timer <= 0.0:
		squash(-0.25)
		Sfx.play(&"cloak_open")
		world.bullets.ring(&"spine", global_position + Vector2(0, -10), 10 + phase * 2, 98.0, randf() * TAU, {source = title, life = 3.0})
		_rest(0.5)


func blocks(hit: Hit) -> bool:
	if state != &"cloak" or hit.kind == &"whale":
		return false
	return not (hit.kind == &"haul" and hit.dir != Vector2.ZERO and _through_back())


## The anchor is coming in from behind her.
func _through_back() -> bool:
	var iron := world.player.anchor
	return iron.dir.dot(guard) > 0.3


func hurt(hit: Hit) -> bool:
	if gone or dying >= 0.0:
		return false
	if state == &"cloak":
		if blocks(hit) and not hit.pierce:
			if hit.kind == &"throw":
				_spit_back()
			return super(hit) if hit.kind != &"throw" else false
		if hit.kind == &"haul":
			_tear()
	if state == &"hand" and hit.kind == &"throw":  # a ghost anchor is let through her fingers
		if world.player.anchor.state == Anchor.FLYING and world.player.anchor.global_position.distance_to(global_position) < radius + 24.0:
			_catch()
		return false
	if state == &"reel" and hit.kind == &"whale":
		_let_go()
		_rest(0.7)
	if thirst > 0.0 and state != &"torn":
		if hit.kind == &"whale":  # more than she can swallow
			_sober()
		elif hit.kind in [&"throw", &"haul", &"zip", &"slam", &"blast"]:
			_drink(hit.damage * 0.75, hit.from)
			return true
		else:  # what wears her down by itself neither helps nor harms
			return false
	if state == &"torn":
		hit.damage *= TORN_TIMES
	return super(hit)


## Whatever is thrown at the shut cloak comes straight back, with spines.
func _spit_back() -> void:
	world.player.anchor.haul()
	Sfx.play(&"spit_back")
	squash(0.2)
	world.shake(1.5)
	var at := global_position + Vector2(0, -10)
	for i in 3:
		var dir := at.direction_to(world.player.global_position).rotated((i - 1) * 0.24)
		world.bullets.fire(&"spine", at + dir * 14.0, dir * 150.0, {source = title, life = 2.4})
	world.fx.burst(at, Art.CORAL, 8, 120.0)


func _tear(word := "TORN", seconds: float = [2.5, 2.2, 1.9][phase - 1]) -> void:
	enter(&"torn", seconds * STUN)
	attacking = false
	world.hitstop(0.1)
	world.shake(4.0)
	Sfx.play(&"cloak_open", 0.0, 2.0, 0.8)
	world.fx.text(global_position + Vector2(0, -62), word, Art.GOLD, 20, 1.1)
	world.fx.burst(global_position + Vector2(0, -20), Art.RED, 26, 190.0, {size = 3.0})


# --------------------------------------------------------------------- waltz
func _waltz(dt: float) -> void:
	middle = middle.lerp(world.player.global_position, 1.0 - exp(-2.0 * dt))
	orbit += 1.5 * dt
	var want := _inside(middle + Vector2.from_angle(orbit) * Vector2(112.0, 92.0))
	global_position = global_position.move_toward(want, 230.0 * dt)
	face(to_player())
	sprite.frame = int(age * 7.0) % 4
	sprite.offset.y = FLOAT.y - absf(sin(age * 4.0)) * 4.0
	if timer <= 0.0:
		turns -= 1
		if turns <= 0 or _partner() == null:
			turns = 0
			if _partner():
				_partner().call(&"go_home")
			_rest(0.6)
		elif turns % 2:
			_partner().call(&"cut_in")
			enter(&"waltz", 0.95)
		else:
			glides = 1
			_aim_glide(0.72)


func _partner() -> Node:
	for c: Variant in copies:
		if is_instance_valid(c) and not c.dead and c.dancing:
			return c
	return null


func _send_off() -> void:
	for c: Variant in copies:
		if is_instance_valid(c) and not c.dead:
			c.vanish()
	copies.clear()


# ---------------------------------------------------------------------- moments
## Whatever she was in the middle of is off.
func _break_off() -> void:
	_let_go()
	lights.clear()
	turns = 0
	masque = 0.0
	gone = false
	_send_off()
	sprite.rotation = 0.0
	sprite.offset = FLOAT
	world.fx.cancel(warning)


func on_phase(_n: int) -> void:
	homes = 0
	plan.clear()
	_break_off()
	_sober()
	world.bullets.clear()
	world.shake(4.0)
	world.fx.ring(global_position, 110.0, Art.RED, 0.5, 4.0)
	Sfx.play(&"countess_laugh", 0.0, 0.0, 1.0 - 0.06 * phase)
	if state != &"torn":
		_rest(0.7)


func feed(from: Vector2) -> void:
	drunk = mini(drunk + 1, 3)
	if masque > 0.0:  # without showing which of the three it went to
		hp = minf(max_hp, hp + max_hp * 0.02)
		world.fx.text(from + Vector2(0, -34), "She drinks", Art.CORAL)
		return
	super(from)


func on_death() -> void:
	blood.remove()
	world.drop(&"air", global_position, drunk)


func can_shrug() -> bool:
	return masque <= 0.0 and state not in [&"start", &"cloak", &"glide", &"fan", &"hand_wind", &"hand", &"reel", &"torn"]


func die(hit: Hit) -> void:
	if dying >= 0.0:
		return
	_break_off()
	_sober()
	super(hit)
	_circle(8, 40.0)
	world.set_gloom(0.6, 0.6)
	Sfx.play(&"countess_laugh", 0.0, 0.0, 0.7)


## Her candles go out one by one, then the dress comes down with nobody in it.
func go_down(dt: float) -> void:
	sprite.frame = 8
	if dying < 1.9:
		var lit := 8 - int(dying / 1.9 * 9.0)
		while lights.size() > maxi(lit, 0):
			world.fx.burst(global_position + _light_at(0), Art.SKY, 8, 90.0)
			lights.pop_front()
			Sfx.play(&"candle", 0.05, -2.0, 0.6)
		world.shake(1.0)
	else:
		lights.clear()
		_squash = clampf((dying - 1.9) * 1.1, 0.0, 0.75)
		sprite.modulate.a = 1.0 - smoothstep(2.5, 3.0, dying)
		if randf() < dt * 30.0:
			world.fx.burst(global_position + Vector2(randf_range(-26, 26), -4), Art.RED, 2, 50.0, {size = 3.0, life = 0.8})
		world.set_gloom(0.0, 1.0)


func _move(motion: Vector2) -> void:
	if not gone:
		global_position = _inside(global_position + motion)


func tick(dt: float) -> void:
	super(dt)
	if not dead:
		glow.queue_redraw()
		arm.queue_redraw()
		queue_redraw()


# --------------------------------------------------------------------- drawing
func _draw() -> void:
	draw_set_transform(Vector2(0, 8), 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, 20.0, Color(Art.INK, 0.5 if not gone else 0.0))


func _draw_glow() -> void:
	var soft := Art.tex("glow")
	var sheet := Art.tex("countess_light")
	if thirst > 0.0:  # a slow heartbeat of red; it thins out as it ends
		var pulse := 40.0 + 9.0 * absf(sin(age * 5.0))
		var tone := Color(Art.RED, 0.62 * minf(1.0, thirst))
		glow.draw_texture_rect(soft, Rect2(Vector2(-pulse, -22.0 - pulse), Vector2(pulse, pulse) * 2.0), false, tone)
		glow.draw_arc(Vector2(0, -20), 36.0, -PI / 2.0, -PI / 2.0 + TAU * thirst / THIRST, 40, Color(Art.CORAL, 0.8), 1.0)
	for i in lights.size():
		var at := _light_at(i)
		glow.draw_texture_rect(soft, Rect2(at - Vector2(13, 13), Vector2(26, 26)), false, Color(Art.SKY, 0.6))
		glow.draw_texture_rect_region(sheet, Rect2((at - Vector2(5, 5)).round(), Vector2(10, 10)), Art.cell(sheet, int(age * 8.0 + i) % 2, 2))
	if state == &"cloak":  # her open back glows, so it can be found from any side
		var back := (-guard).angle()
		var pulse := 0.5 + 0.25 * sin(age * 9.0)
		for w: float in [5.0, 2.0]:
			glow.draw_set_transform(Vector2(0, -14), 0.0, Vector2(1.0, 0.85))
			glow.draw_arc(Vector2.ZERO, 38.0, back - 0.75, back + 0.75, 16, Color(Art.CORAL, pulse * (0.4 if w > 3.0 else 1.0)), w)
		glow.draw_set_transform(Vector2.ZERO)


## A long arm toward the diver, and an open hand.
func _draw_arm() -> void:
	if state not in [&"hand_wind", &"hand", &"reel"]:
		return
	var k := 1.0 - maxf(timer, 0.0) / ASK if state == &"hand_wind" else 1.0
	var from := Vector2(0, -26)
	var at := from.lerp(hand() - global_position + Vector2(0, -12), ease(k, 0.4))
	var bent := (from + at) / 2.0 + Vector2(0, 7.0 * sin(age * 5.0))
	arm.draw_texture_rect(Art.tex("glow"), Rect2(at - Vector2(30, 30), Vector2(60, 60)), false, Color(Art.GOLD, 0.55 * k))
	for w: Array in [[8.0, Art.INK], [5.0, Art.RED], [2.0, Art.CORAL]]:
		arm.draw_polyline(PackedVector2Array([from, bent, at]), w[1], w[0])
	var beck := 0.5 + 0.5 * sin(age * 9.0)
	var way := (at - from).normalized()
	for i in 5:  # fingers, opening and closing
		var finger := way.rotated((i - 2) * lerpf(0.55, 0.3, beck)) * (14.0 if i % 4 else 10.0)
		arm.draw_line(at, at + finger, Art.INK, 5.0)
		arm.draw_line(at, at + finger, Art.CREAM, 3.0)
	arm.draw_circle(at, 7.0, Art.INK)
	arm.draw_circle(at, 5.5, Art.CREAM)
	if state != &"reel":
		arm.draw_arc(at, 20.0 + 4.0 * beck, 0.0, TAU, 32, Color(Art.GOLD, 0.9 * k), 2.0)


# ------------------------------------------------------------------- for the bot
func peril(at: Vector2) -> float:
	if state == &"glide" and Feature.near_segment(at, global_position, global_position + aim * left) < HEM + 8.0:
		return 1.8
	if state == &"cloak" and at.distance_to(global_position) < radius + 24.0:
		return 1.6
	var d := 0.0
	for c: Variant in copies:
		if is_instance_valid(c) and not c.dead:
			d += c.peril(at)
	return d


func advice(p: Player) -> Dictionary:
	var here := p.global_position
	var iron := p.anchor
	var out := global_position.direction_to(here)
	if state == &"hand_wind":  # get the chain out past her, or keep it in hand
		return {stand = global_position + out * 92.0, wait = timer > ASK - 0.2 or timer < 0.12, plant = true, must = true}
	if state == &"hand":
		return {stand = global_position + out * 92.0, wait = true, plant = true, must = true}
	if state == &"reel":
		return {stand = here + out * 60.0, wait = true, plant = true, must = true, roll = timer < 2.15}
	if thirst > 0.25 and state != &"torn" and not blood.list.is_empty():
		return _hunt_drops(here, iron)
	if (thirst > 0.25 and state != &"torn") or state == &"blood_wind":  # hold back
		return {wait = true, plant = true, stand = global_position + global_position.direction_to(here) * 110.0}
	if masque > 0.0 and not gone:  # it can't tell them apart either: a fresh guess every so often
		var all := copies.filter(func(c: Variant) -> bool: return is_instance_valid(c) and not c.dead and not c.gone)
		all.append(self)
		var one: Enemy = all[int(age / 1.6) * 7 % all.size()]
		return {at = one.global_position, stand = one.global_position + one.global_position.direction_to(here) * 88.0, must = true}
	for c: Variant in copies:
		if is_instance_valid(c) and not c.dead and c.state == c.BACK:
			return {at = c.global_position, stand = c.global_position + c.global_position.direction_to(here) * 88.0, must = true}
	if state != &"cloak":
		return {wait = gone}
	if iron.state == Anchor.STUCK and iron.global_position.distance_to(here) > 40.0:
		var lined := Feature.near_segment(global_position, iron.global_position, here) < radius + 4.0
		var good := iron.global_position.direction_to(here).dot(guard) > 0.35
		var spot := global_position + iron.global_position.direction_to(global_position) * 58.0
		return {stand = spot, pull = 2.0, wait = true, plant = not (lined and good), haul = lined and good, must = true}
	# past her shoulder, so that it lands behind
	var side := here.direction_to(global_position).orthogonal() * (1.0 if int(age) % 2 else -1.0)
	return {at = global_position + side * 34.0 + here.direction_to(global_position) * 30.0, stand = global_position + global_position.direction_to(here) * 66.0, must = true}


## Throws at the nearest drop from the side, so that neither the throw nor the haul goes through her.
func _hunt_drops(here: Vector2, iron: Anchor) -> Dictionary:
	if iron.state != Anchor.HELD:
		return {plant = Feature.near_segment(global_position, here, iron.global_position) < radius + 12.0,
				stand = here + global_position.direction_to(here) * 30.0, must = true}
	var near: BloodDrops.Bead = blood.list[0]
	for d in blood.list:
		if d.at.distance_to(here) < near.at.distance_to(here):
			near = d
	var side := global_position.direction_to(near.at).orthogonal()
	if side.dot(here - near.at) < 0.0:
		side = -side
	var way := here.direction_to(near.at)
	return {at = near.at, stand = near.at + side * 70.0, pull = 1.6, must = true,
			wait = here.distance_to(near.at) > 118.0 or Feature.near_segment(global_position, here, here + way * 150.0) < radius + 14.0}
