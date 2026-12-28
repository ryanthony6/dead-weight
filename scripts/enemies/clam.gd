extends Boss
## Second boss, Mother-of-Pearl. Shut, she shrugs everything off. When she opens up to breathe
## in, put the anchor in her mouth from below and she can't close it.

const LIP := Vector2(0, 2)  ## where the mouth is, in front of the body so the anchor draws on top
const BASE := -20.0

var plan: Array[StringName] = []
var aim := 0.0
var spin := 1.0
var shots := 0
var gap := 0.0
var from := Vector2.ZERO
var goal := Vector2.ZERO
var height := 0.0
var swallowed := 0
var suck := 0.0


func ready_up() -> void:
	title = "Mother-of-Pearl"
	boss = true
	max_hp = 1100.0
	radius = 27.0
	weight = 900.0
	touch = false
	flying = true
	pearls = 30
	collision_mask = 0
	set_sprite("clam", 4, Vector2(0, BASE))


func mouth() -> Vector2:
	return global_position + LIP


func think(dt: float) -> void:
	timer -= dt
	velocity = Vector2.ZERO
	match state:
		&"start":
			sprite.frame = 0
			if timer <= 0.0:
				Sfx.play(&"roar", 0.0, 0.0, 1.3)
				world.shake(3.0)
				_next()
		&"hop_wind":
			sprite.frame = 0
			squash(0.22 * (1.0 - timer / 0.4))
			if timer <= 0.0:
				from = global_position
				enter(&"hop", 0.62)
				gone = true
				world.fx.bubbles(global_position, 12)
				Sfx.play(&"zip", 0.0, -2.0, 0.6)
		&"hop":
			var k := 1.0 - maxf(timer, 0.0) / 0.62
			global_position = from.lerp(goal, k)
			height = sin(k * PI) * 54.0
			if timer <= 0.0:
				_land()
		&"ajar":  # the eye peers out before a volley
			sprite.frame = 1
			if timer <= 0.0:
				enter(plan.pop_front(), 0.0)
		&"fans", &"rings", &"spiral", &"curtain":
			_volley()
		&"open":
			sprite.frame = 1 if timer > 0.35 else 2
			if timer <= 0.0:
				enter(&"inhale", [3.8, 3.5, 3.2][phase - 1])
				Sfx.play(&"sing", 0.0, -2.0, 0.5)
		&"inhale":
			sprite.frame = 3
			_inhale(dt)
		&"jammed":
			sprite.frame = 3
			sprite.offset.x = sin(age * 50.0) * 1.5
			if timer <= 0.0:
				_shut()
		&"shut":
			sprite.frame = 0
			if timer <= 0.0:
				if swallowed > 0:
					_spit()
				_next()
		&"rest":
			sprite.frame = 0
			if timer <= 0.0:
				_next()


## Each cycle ends with a breath in, so there's always an opening coming.
func _next() -> void:
	if plan.is_empty():
		match phase:
			1: plan.assign([&"hop", pick([&"fans", &"rings"]), &"open"])
			2: plan.assign([&"hop", pick([&"spiral", &"fans"]), &"hop", pick([&"rings", &"spiral"]), &"open"])
			3: plan.assign([&"hop", &"hop", pick([&"curtain", &"spiral"]), &"hop", pick([&"fans", &"curtain"]), &"open"])
	attacking = true
	spin = [-1.0, 1.0].pick_random()
	match plan[0]:
		&"hop":
			plan.pop_front()
			_aim_hop()
		&"open":
			plan.pop_front()
			enter(&"open", 0.75)
			swallowed = 0
			Sfx.play(&"clam_open")
		_:
			shots = {&"fans": 2 + phase, &"rings": 2 + phase, &"spiral": 22 + phase * 5, &"curtain": 6}[plan[0]]
			aim = to_player().angle()
			gap = aim
			enter(&"ajar", 0.5)
			Sfx.play(&"clam_open", 0.0, -8.0, 1.4)


# ------------------------------------------------------------------------ hop
func _aim_hop() -> void:
	var p := world.player.global_position
	goal = p + Vector2.from_angle(randf() * TAU) * randf_range(20.0, 70.0) if phase == 1 else p
	var inside := world.room.rect.grow(-46.0)
	goal = world.room.nearest_fit(goal.clamp(inside.position, inside.end), 30.0)
	enter(&"hop_wind", 0.4)
	warning = world.fx.warn_circle(goal, 36.0, 1.02)


func _land() -> void:
	height = 0.0
	gone = false
	global_position = goal
	squash(0.3)
	world.shake(4.0)
	Sfx.play(&"boss_slam", 0.05, -2.0)
	world.smash_props(goal, 40.0)
	world.fx.ring(goal, 40.0, Art.CREAM, 0.25, 4.0)
	world.fx.burst(goal, Art.CREAM, 16, 150.0)
	world.hurt_player_circle(goal, 34.0, title)
	if phase > 1:
		world.bullets.ring(&"pearl", goal, 10, 78.0, randf() * TAU, {source = title, life = 4.0})
	enter(&"rest", [0.7, 0.45, 0.2][phase - 1])


# -------------------------------------------------------------------- pearls
func _volley() -> void:
	sprite.frame = 1
	if timer > 0.0:
		return
	if shots <= 0:
		enter(&"rest", 0.25)
		return
	shots -= 1
	var o := {source = title, life = 5.0}
	match state:
		&"fans":
			timer = 0.62
			var n := 3 + phase * 2
			var at := to_player().angle()
			for i in n:
				_pearl(at + (i - (n - 1) / 2.0) * 0.24, 108.0, o)
			squash(0.1)
		&"rings":
			timer = 0.6
			aim += PI / 14.0
			for i in 14:
				_pearl(aim + i * TAU / 14.0, 74.0, o)
			squash(0.1)
		&"spiral":
			timer = 0.11
			aim += 0.21 * spin
			for i in phase:
				_pearl(aim + i * TAU / phase, 84.0, o)
		&"curtain":  # a dense ring with one opening that walks round
			timer = 0.55
			gap += 0.45 * spin
			for i in 24:
				if absf(angle_difference(gap, aim + i * TAU / 24.0)) > 0.42:
					_pearl(aim + i * TAU / 24.0, 80.0, o)
			squash(0.1)
	Sfx.play(&"ward_pop", 0.08, -9.0, 1.3)


func _pearl(angle: float, pace: float, o: Dictionary) -> void:
	var dir := Vector2.from_angle(angle)
	world.bullets.fire(&"pearl", mouth() + dir * 14.0, dir * pace, o)


func _spit() -> void:
	var n := mini(swallowed, 6 + phase * 3)
	swallowed = 0
	var at := to_player().angle()
	for i in n:
		_pearl(at + randf_range(-0.6, 0.6), randf_range(90.0, 135.0), {source = title, life = 4.0})
	Sfx.play(&"burst", 0.1, -4.0)


# ---------------------------------------------------------------- breathing in
func _inhale(dt: float) -> void:
	var p := world.player
	var m := mouth()
	var d := m - p.global_position
	p.drift += d.normalized() * lerpf(74.0, 30.0, clampf(d.length() / 260.0, 0.0, 1.0))
	for s in world.bullets.list:
		var to := m - s.pos
		s.turn = 0.0
		s.vel = s.vel.lerp(to.normalized() * 150.0, 3.0 * dt)
		if to.length() < 14.0:
			s.life = 0.0
			swallowed += 1
	suck -= dt
	if suck <= 0.0:
		suck = 0.03
		var a := randf() * TAU
		world.fx.burst(m + Vector2.from_angle(a) * randf_range(50.0, 120.0), Art.MINT, 1, 170.0,
			{dir = Vector2.from_angle(a + PI), spread = 0.1, drag = 0.0, life = 0.45})
	var iron := p.anchor
	if iron.state in [Anchor.FLYING, Anchor.STUCK] and iron.global_position.distance_to(m) < 26.0:
		_jam(iron)
	elif d.length() < 22.0:
		world.hurt_player_circle(m, 24.0, title)
		_shut()
	elif timer <= 0.0:
		_shut()


func _jam(iron: Anchor) -> void:
	iron.pin(mouth() + Vector2(0, -1))
	enter(&"jammed", [4.0, 3.6, 3.2][phase - 1])
	attacking = false
	swallowed = 0
	world.bullets.clear()
	world.hitstop(0.1)
	world.shake(5.0)
	world.fx.text(global_position + Vector2(0, -58), "JAMMED", Art.GOLD, 20, 1.2)
	world.fx.ring(mouth(), 46.0, Art.GOLD, 0.35, 4.0)
	world.fx.burst(mouth(), Art.GOLD, 20, 160.0)
	Sfx.play(&"thunk")
	Sfx.play(&"clam_open", 0.0, 0.0, 0.7)


func _shut() -> void:
	sprite.offset.x = 0.0
	enter(&"shut", 0.8)
	squash(0.2)
	world.shake(2.0)
	Sfx.play(&"clam_shut")


# --------------------------------------------------------------------- damage
func blocks(hit: Hit) -> bool:
	match state:
		&"jammed":
			return false
		&"inhale":  # the raised shell still covers her from behind
			return hit.kind in [&"throw", &"haul", &"zip"] and hit.dir.y > 0.45
	return hit.kind != &"slam"


func hurt(hit: Hit) -> bool:
	if state == &"hop":
		return false
	if state == &"jammed":
		hit.damage *= 2.0
	elif state != &"inhale" and hit.kind != &"whale":
		hit.damage *= 0.35  # a slam rattles the shell, no more than that
	return super(hit)


func on_phase(_n: int) -> void:
	plan.clear()
	world.shake(4.0)
	world.fx.ring(global_position, 100.0, Art.CORAL, 0.5, 4.0)
	Sfx.play(&"roar", 0.0, 0.0, 1.4 - 0.12 * phase)


func sink(_dt: float) -> void:
	height = 0.0
	sprite.frame = 3 if int(age * 10.0) % 2 else 2


func tick(dt: float) -> void:
	super(dt)
	if not dead:
		sprite.offset.y = BASE - height
		queue_redraw()


func _move(motion: Vector2) -> void:
	global_position += motion


func _draw() -> void:
	var k := 1.0 - height / 130.0
	draw_set_transform(Vector2(0, 10), 0.0, Vector2(1.0, 0.36))
	draw_circle(Vector2.ZERO, 38.0 * k, Color(Art.INK, 0.45))
