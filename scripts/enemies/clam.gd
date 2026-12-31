extends Boss
## Second boss, Mother-of-Pearl. Shut, she shrugs everything off. When she opens up to breathe
## in, put the anchor in her mouth from below and she can't close it. The pearl she rolls out turns
## when the anchor hits it, and nothing cracks a shell like it. Cut the noose she throws and she gasps.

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
var great: Array = []  ## the pearls rolling about
var noose: Noose
var shocks: ShockRings
var claps := 0
var roll_in := 7.0  ## seconds until she spits out the next one


func ready_up() -> void:
	title = "Mother-of-Pearl"
	boss = true
	max_hp = 3200.0
	radius = 27.0
	weight = 900.0
	touch = false
	flying = true
	pearls = 30
	collision_mask = 0
	hug_patience = 0.6
	set_sprite("clam", 4, Vector2(0, BASE))
	noose = Noose.install(world, self)
	shocks = ShockRings.install(world, self)


func mouth() -> Vector2:
	return global_position + LIP


func think(dt: float) -> void:
	timer -= dt
	roll_in -= dt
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
			squash(0.22 * (1.0 - timer / 0.36))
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
				if plan.is_empty():  # a new phase began meanwhile
					_next()
				else:
					enter(plan.pop_front(), 0.0)
		&"birth":
			sprite.frame = 1 if timer > 0.3 else 2
			sprite.offset.x = sin(age * 60.0) * 1.2
			if timer <= 0.0:
				sprite.offset.x = 0.0
				_spit_great()
		&"fans", &"rings", &"spiral", &"curtain":
			_volley()
		&"noose":  # and she goes on firing while it closes
			sprite.frame = 1
			if timer <= 0.0:
				enter(&"rest", 0.1)
		&"winded":
			sprite.frame = 2
			sprite.offset.x = sin(age * 40.0) * 1.0
			if timer <= 0.0:
				_shut()
		&"clap_wind":  # wide open between claps, for whoever is quick
			sprite.frame = 3 if timer < 0.55 and timer > 0.1 else 1
			if _caught():
				return
			if timer <= 0.0:
				_clap()
		&"open":
			sprite.frame = 1 if timer > 0.35 else 2
			if timer <= 0.0:
				enter(&"inhale", [3.4, 3.0, 2.6][phase - 1])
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
			1: plan.assign([&"hop", &"noose", pick([&"fans", &"rings"]), &"hop", &"open"])
			2: plan.assign([&"hop", &"clap", &"hop", pick([&"spiral", &"fans"]), &"noose", &"hop", pick([&"rings", &"spiral"]), &"open"])
			3: plan.assign([&"hop", &"noose", pick([&"curtain", &"spiral"]), &"clap", &"hop", &"hop", pick([&"fans", &"curtain"]), &"open"])
	attacking = true
	if roll_in <= 0.0 and _rolling() < (2 if phase == 3 else 1):
		enter(&"birth", 0.8)
		Sfx.play(&"clam_open", 0.0, 0.0, 0.8)
		return
	spin = [-1.0, 1.0].pick_random()
	match plan[0]:
		&"hop":
			plan.pop_front()
			_aim_hop()
		&"noose":
			plan.pop_front()
			enter(&"noose", 0.8)
			noose.tie([2.5, 2.3, 2.1][phase - 1])
			world._hint(&"boss_noose", "Cut the thread with the anchor before it closes")
		&"clap":
			plan.pop_front()
			claps = 1 + phase
			world._hint(&"boss_clap", "There is no gap. Roll through as it reaches you")
			_wind_clap(0.95)
		&"open":
			plan.pop_front()
			enter(&"open", [0.7, 0.6, 0.5][phase - 1])
			swallowed = 0
			Sfx.play(&"clam_open")
		_:
			shots = {&"fans": 2 + phase, &"rings": 2 + phase, &"spiral": 16 + phase * 4, &"curtain": 6}[plan[0]]
			aim = to_player().angle()
			gap = aim
			enter(&"ajar", [0.45, 0.38, 0.3][phase - 1])
			Sfx.play(&"clam_open", 0.0, -8.0, 1.4)


# ---------------------------------------------------------- the noose and the clap
## The loose end whips back and knocks the breath out of her: for a moment she can't keep shut.
func thread_cut(_at: Vector2) -> void:
	if dying >= 0.0 or state in [&"jammed", &"inhale", &"open", &"hop", &"clap_wind"]:
		return
	hurt(Hit.new(&"wall", 40.0 * (1.0 + 0.11 * Game.run.strength()), Vector2.ZERO, 0.0, mouth()))
	if dying >= 0.0:
		return
	attacking = false
	enter(&"winded", 1.7 * STUN)
	world.fx.text(global_position + Vector2(0, -58), "Winded", Art.GOLD, 10, 1.0)
	Sfx.play(&"clam_open")


func _wind_clap(seconds: float) -> void:
	enter(&"clap_wind", seconds)
	squash(-0.2)
	warning = world.fx.warn_circle(global_position, 40.0, seconds)
	Sfx.play(&"clam_open", 0.0, -4.0, 1.2)


func _clap() -> void:
	claps -= 1
	squash(0.3)
	world.shake(4.0)
	world.hurt_player_circle(global_position, 38.0, title)
	shocks.clap(global_position)
	world.bullets.ring(&"pearl", mouth(), 3 + phase, 92.0, randf() * TAU, {source = title, life = 4.0})  # the ring runs ahead of these
	if claps > 0:
		_wind_clap([1.5, 1.5, 1.4][phase - 1])  # never sooner than a roll comes back
	else:
		enter(&"rest", 1.1)


## An anchor in her open mouth.
func _caught() -> bool:
	var iron := world.player.anchor
	if timer < 0.55 and iron.state in [Anchor.FLYING, Anchor.STUCK] and iron.global_position.distance_to(mouth()) < 20.0:
		world.fx.cancel(warning)
		_jam(iron)
		return true
	return false


# ------------------------------------------------------------------------ hop
func _aim_hop() -> void:
	goal = lead([0.2, 0.45, 0.6][phase - 1])
	var inside := world.room.rect.grow(-46.0)
	goal = world.room.nearest_fit(goal.clamp(inside.position, inside.end), 30.0)
	enter(&"hop_wind", [0.36, 0.3, 0.24][phase - 1])
	warning = world.fx.warn_circle(goal, 36.0, 0.62 + timer)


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
	world.bullets.ring(&"pearl", goal, 4 + phase * 2, 78.0, randf() * TAU, {source = title, life = 4.0})
	enter(&"rest", [0.35, 0.2, 0.1][phase - 1])


# -------------------------------------------------------------------- pearls
## Nothing sweeps these away, so there is always room to stand or walk between two of them.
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
			timer = [0.72, 0.62, 0.52][phase - 1]
			var n: int = [5, 5, 7][phase - 1]
			var at := to_player().angle()
			for i in n:
				_pearl(at + (i - (n - 1) / 2.0) * 0.3, 108.0, o)
			squash(0.1)
		&"rings":
			timer = [0.6, 0.5, 0.45][phase - 1]
			aim += PI / 10.0
			for i in 10:
				_pearl(aim + i * TAU / 10.0, 74.0, o)
			squash(0.1)
		&"spiral":
			timer = 0.15
			aim += 0.29 * spin
			for i in phase:
				_pearl(aim + i * TAU / phase, 84.0, o)
		&"curtain":  # a dense ring with one opening that walks round
			timer = 0.55
			gap += 0.45 * spin
			for i in 16:
				if absf(angle_difference(gap, aim + i * TAU / 16.0)) > 0.5:
					_pearl(aim + i * TAU / 16.0, 80.0, o)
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


func _rolling() -> int:
	great = great.filter(func(e: Variant) -> bool: return is_instance_valid(e) and not e.dead)
	return great.size()


func _spit_great() -> void:
	roll_in = [8.0, 5.5, 4.0][phase - 1]
	world._hint(&"boss_pearl", "Hit the great pearl and send it back into her")
	enter(&"rest", 0.5)
	squash(-0.25)
	world.shake(3.0)
	var out := mouth().direction_to(world.player.global_position).rotated(randf_range(-0.5, 0.5))
	var at := world.room.nearest_fit(mouth() + out * 42.0, 13.0)
	var e: GreatPearl = world.spawn(&"great_pearl", at, {no_drop = true, instant = true, boss = true})
	e.begin(self, out, [104.0, 126.0, 142.0][phase - 1])
	great.append(e)
	world.fx.burst(mouth(), Art.CREAM, 14, 150.0)


## Hit by her own pearl. As good as an anchor in the mouth.
func cracked_by_pearl(at: Vector2) -> void:
	world.fx.burst(at, Art.CORAL, 18, 170.0, {size = 3.0})
	hurt(Hit.new(&"wall", 45.0 * (1.0 + 0.11 * Game.run.strength()), Vector2.ZERO, 0.0, at))
	if dying < 0.0:
		_jam(null)


func _jam(iron: Anchor) -> void:
	if iron:
		iron.pin(mouth() + Vector2(0, -1))
	enter(&"jammed", [3.4, 3.0, 2.6][phase - 1] * STUN)
	attacking = false
	swallowed = 0
	world.bullets.clear()
	world.hitstop(0.1)
	world.shake(5.0)
	world.fx.text(global_position + Vector2(0, -58), "JAMMED" if iron else "CRACKED", Art.GOLD, 20, 1.2)
	world.fx.ring(mouth(), 46.0, Art.GOLD, 0.35, 4.0)
	world.fx.burst(mouth(), Art.GOLD, 20, 160.0)
	Sfx.play(&"thunk")
	Sfx.play(&"clam_open", 0.0, 0.0, 0.7)


func _shut() -> void:
	sprite.offset.x = 0.0
	enter(&"shut", 0.6)
	squash(0.2)
	world.shake(2.0)
	Sfx.play(&"clam_shut")


# --------------------------------------------------------------------- damage
func blocks(hit: Hit) -> bool:
	match state:
		&"jammed", &"winded":
			return false
		&"clap_wind":
			return hit.kind in [&"throw", &"haul", &"zip"] and hit.dir.y > 0.45
		&"inhale":  # the raised shell still covers her from behind
			return hit.kind in [&"throw", &"haul", &"zip"] and hit.dir.y > 0.45
	return hit.kind != &"slam"


func hurt(hit: Hit) -> bool:
	if state == &"hop":
		return false
	if state == &"jammed":
		hit.damage *= 2.2
	elif state not in [&"inhale", &"clap_wind", &"winded"] and hit.kind not in [&"whale", &"wall"]:
		hit.damage *= 0.35  # a slam rattles the shell, no more than that
	return super(hit)


func can_shrug() -> bool:
	return state not in [&"jammed", &"inhale", &"hop", &"hop_wind", &"clap_wind"]


func die(hit: Hit) -> void:
	if dying < 0.0:
		noose.undo()
		shocks.clear()
		_rolling()
		for e: GreatPearl in great:
			e.shatter()
	super(hit)


func on_phase(_n: int) -> void:
	plan.clear()
	noose.undo()
	shocks.clear()
	if state == &"clap_wind":
		world.fx.cancel(warning)
		enter(&"rest", 0.6)
	roll_in = 0.0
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


# ------------------------------------------------------------------- for the bot
func peril(at: Vector2) -> float:
	var d := 0.0
	for e: Variant in great:
		if is_instance_valid(e) and not e.dead and Feature.near_segment(at, e.global_position, e.global_position + e.heading * e.pace * 0.5) < 25.0:
			d += 1.4
	if noose.near(at) or shocks.due(at) < 0.1:
		d += 1.8
	return d


func advice(p: Player) -> Dictionary:
	var here := p.global_position
	if state in [&"jammed", &"winded"]:
		return {}
	if noose.on:  # straight at the thread, the nearest way out
		var way := noose.mid.direction_to(global_position)
		return {at = noose.mid + way * noose.r, stand = noose.mid, wait = noose.tell > 0.0, haul = noose.tell <= 0.0, pull = 2.0, must = true}
	if state == &"clap_wind" or shocks.due(here) < 1.2:
		var clear := global_position + Vector2(0, 96)
		if shocks.due(here) < 0.16 and p.state == Player.NORMAL and p.roll_wait() <= 0.0 and randf() < 0.5:
			p.want_dodge = 0.05
		return {at = mouth(), stand = world.room.nearest_fit(clear, 7.0), wait = state != &"clap_wind", must = true}
	if state in [&"open", &"inhale"]:  # from below, and not too close
		var below := mouth() + Vector2(clampf(here.x - mouth().x, -34.0, 34.0), 84.0)
		return {at = mouth(), stand = world.room.nearest_fit(below, 7.0), wait = state == &"open", pull = 1.4, must = true}
	for e: Variant in great:  # line it up with her
		if is_instance_valid(e) and not e.dead and not e.loaded:
			var way: Vector2 = global_position.direction_to(e.global_position)
			var spot: Vector2 = e.global_position + way * 62.0
			var straight: bool = here.direction_to(e.global_position).dot(-way) > 0.9
			return {at = e.global_position + e.heading * e.pace * 0.15, stand = spot, wait = not straight, pull = 0.8, must = true}
	return {wait = gone, stand = global_position + global_position.direction_to(here) * 96.0}
