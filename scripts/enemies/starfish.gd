class_name MorningStar
extends Boss
## The Reef's middle boss: a starfish flat on the floor with an eye at the tip of every arm, and each of
## them is a lamp that burns. She sweeps the room, picks shots and rolls across it on edge. An anchor
## left between her and the diver sends a beam back into her middle eye.

const TIP := 42.0  ## from her middle to the eye of an arm
const FIFTH := TAU / 5.0
const ROLL := 320.0
const RIM := 15.0  ## half the width of what the cartwheel flattens
const LIFT := 34.0  ## how high her middle is when she stands on edge
const DAZE := 2.4
const DAZED_TIMES := 1.6
const BURN := 50.0  ## what her own light does to her, before the daze makes it more
const SPENT_TIMES := 1.6  ## while her arms are dark
const SHUT_TIMES := 0.6
const REGROW := 12.0  ## seconds until a killed arm is back
const HEAL := 0.04

enum { SHUT, HALF, OPEN, GLARE, DIZZY, DEAD }  ## frames of starfish_core.png

var plan: Array[StringName] = []
var spin := -PI / 2.0  ## where arm 0 points
var goal := INF  ## where it should point; INF when she just drifts round
var away := [0.0, 0.0, 0.0, 0.0, 0.0]  ## per arm: 0 on her, above 0 seconds until it is back, below 0 crawling about
var loose: Array[StarArm] = []
var beams: StarBeams
var sweep := 1.0  ## which way she turns
var rate := 0.0  ## and how fast at this moment
var blink := 0.0  ## until the middle eye shoots during a sweep
var turned := false  ## the last phase's change of direction is done
var shots := 0
var last_arm := -1
var aim := Vector2.RIGHT
var left := 0.0
var rolls := 0
var edge := 0.0  ## 0 flat on the floor, 1 standing on edge
var lit_up := 5  ## arms awake, for her entrance and her end
var body := Node2D.new()
var limbs: Array[Sprite2D] = []
var sheen: PointLight2D


## Turns a drawn arm to `angle`. Rows: 0 calm, 1 hot, 2 spent.
static func pose(arm: Sprite2D, angle: float, row: int) -> void:
	arm.frame = row * 40 + posmod(roundi(angle / TAU * 40.0), 40)


func ready_up() -> void:
	title = "the Morning Star"
	boss = true
	max_hp = 3100.0
	cuts = [0.6, 0.28]
	radius = 26.0
	weight = 900.0
	speed = 30.0
	touch = false
	pearls = 25
	death_time = 3.0
	hug_reach = 26.0
	hug_blast = 34.0
	timer = 2.0
	lit_up = 0
	collision_mask = 0
	set_sprite("starfish_core", 6, Vector2.ZERO)
	remove_child(sprite)
	for i in 5:
		var arm := Art.sprite("starfish_arm", 40, true)
		arm.vframes = 3
		limbs.append(arm)
		body.add_child(arm)
	body.add_child(sprite)
	world.fx.floor_layer.add_child(body)  # flat on the floor, so everyone walks in front of her
	sheen = world._add_light(self, Color("f8c450"), 0.5, 0.8)
	beams = StarBeams.install(world, self)
	_place_body()


func think(dt: float) -> void:
	timer -= dt
	velocity = Vector2.ZERO
	_grow(dt)
	_turn(dt)
	if state not in [&"wheel_wind", &"wheel"]:
		edge = move_toward(edge, 0.0, dt * 5.0)
	var d := to_player()
	match state:
		&"start":  # lies there like a stone until the eyes open, one arm after another
			var awake := clampi(int((2.0 - timer) / 0.24), 0, 5)
			if awake > lit_up:
				lit_up = awake
				world.fx.burst(tip(lit_up - 1), Art.GOLD, 8, 90.0)
				Sfx.play(&"candle", 0.0, 0.0, 0.7 + 0.12 * lit_up)
			sprite.frame = SHUT if timer > 0.6 else (HALF if timer > 0.3 else OPEN)
			if timer <= 0.0:
				world.shake(3.0)
				world.fx.ring(global_position, 90.0, Art.GOLD, 0.45, 4.0)
				Sfx.play(&"star_spin")
				_rest(0.5)
		&"drift":
			sprite.frame = OPEN if int(age * 2.0) % 7 else HALF
			_crawl(d, dt)
			if timer <= 0.0:
				_next()
		&"sweep_wind":
			sprite.frame = SHUT
			if timer <= 0.0:
				blink = 0.5
				enter(&"sweep", [4.6, 5.0, 6.2][phase - 1])
		&"sweep":
			_sweep(dt)
		&"spent":  # nothing left in the lamps, and the eye wide open
			sprite.frame = OPEN if timer > 0.35 else HALF
			if timer <= 0.0:
				_rest(0.25)
		&"salvo":
			sprite.frame = GLARE
			if timer <= 0.0:
				_salvo()
		&"wheel_wind":
			sprite.frame = SHUT
			edge = move_toward(edge, 1.0, dt * 3.0)
			spin += signf(aim.x if aim.x else 1.0) * dt * 14.0 * edge
			if timer <= 0.0:
				enter(&"wheel", 4.0)
				Sfx.play(&"heave", 0.0, -2.0, 0.6)
		&"wheel":
			_wheel(dt)
		&"flop":
			sprite.frame = DIZZY
			if timer <= 0.0:
				_rest(0.3)
		&"shed":
			sprite.frame = GLARE
			if timer <= 0.0:
				_let_go()
				_rest(0.5)
		&"dazed":
			sprite.frame = DIZZY
			spin += sin(age * 9.0) * dt * 1.2
			if timer <= 0.0:
				_rest(0.35)


func _rest(seconds: float) -> void:
	attacking = false
	goal = INF
	rate = 0.0
	enter(&"drift", seconds + [0.5, 0.35, 0.2][phase - 1])


func _next() -> void:
	attacking = true
	if plan.is_empty():
		match phase:
			1: plan.assign([&"salvo", &"sweep", &"wheel"])
			2: plan.assign([&"shed", &"salvo", &"sweep", &"wheel"])
			3: plan.assign([&"shed", &"sweep", &"salvo", &"wheel", &"salvo"])
	match plan.pop_front():
		&"sweep":
			_start_sweep()
		&"salvo":
			world._hint(&"boss_star", "Leave the anchor in the floor between you and her arm. It turns the light back")
			shots = [5, 5, 7][phase - 1]
			last_arm = -1
			enter(&"salvo", 0.25)
		&"wheel":
			rolls = mini(phase, 2)
			_stand_up([0.92, 0.85, 0.78][phase - 1])
		&"shed":
			if on_her().size() < 4:
				_next()
				return
			enter(&"shed", 0.6)
			Sfx.play(&"laser_charge", 0.0, -4.0, 0.6)


# ----------------------------------------------------------------------- body
func on_her() -> Array[int]:
	var out: Array[int] = []
	for i in 5:
		if away[i] == 0.0:
			out.append(i)
	return out


func arm_angle(i: int) -> float:
	return spin + i * FIFTH


func tip(i: int) -> Vector2:
	return global_position + Vector2.from_angle(arm_angle(i)) * TIP


func _turn(dt: float) -> void:
	if goal != INF:
		spin = rotate_toward(spin, goal, dt * 4.5)
	elif state == &"drift":
		spin += dt * 0.35 * sweep


func _grow(dt: float) -> void:
	for i in 5:
		if away[i] > 0.0:
			away[i] = maxf(0.0, away[i] - dt)
			if away[i] == 0.0:
				world.fx.burst(tip(i), Art.ORANGE, 10, 90.0)


## Drags herself back to where she has room to turn.
func _crawl(d: Vector2, dt: float) -> void:
	var middle := world.room.rect.get_center()
	var want := (middle + (d + global_position - middle) * 0.4).clamp(middle - Vector2(96, 34), middle + Vector2(96, 34))
	var far := global_position.distance_to(want)
	if far < 4.0:
		return
	var step := global_position.direction_to(want) * minf(speed + maxf(0.0, far - 40.0), 120.0) * dt
	for s: Vector2 in [step, Vector2(step.x, 0), Vector2(0, step.y)]:
		if run_length(global_position, s.normalized(), 1.0, 30.0) >= 1.0:
			global_position += s
			return
	global_position += step


# ---------------------------------------------------------------------- sweep
func _start_sweep() -> void:
	sweep = 1.0 if randf() < 0.5 else -1.0
	turned = false
	rate = 0.0
	shots = 0
	# the first beam starts well short of the diver; the arm nearest to that line takes it
	var want := to_player().angle() - sweep * 1.25
	var arms := on_her()
	arms.sort_custom(func(a: int, b: int) -> bool: return absf(angle_difference(arm_angle(a), want)) < absf(angle_difference(arm_angle(b), want)))
	goal = spin + angle_difference(arm_angle(arms[0]), want)
	enter(&"sweep_wind", 1.15)
	world.later(0.25, _light_sweep.bind(arms[0]))


func _light_sweep(first: int) -> void:
	if state != &"sweep_wind" or dying >= 0.0:
		return
	spin = goal
	var arms := on_her()
	var chosen: Array[int] = [first]
	while chosen.size() < mini(phase, arms.size()):
		var best := -1
		var room := 0.0
		for i in arms:
			var gap := TAU
			for c in chosen:
				gap = minf(gap, absf(angle_difference(arm_angle(i), arm_angle(c))))
			if gap > room and i not in chosen:
				room = gap
				best = i
		chosen.append(best)
	for i in chosen:
		var b := beams.fire(self, tip(i), Vector2.from_angle(arm_angle(i)), timer, 60.0)
		b.arm = i
		b.turn = sweep


func _sweep(dt: float) -> void:
	sprite.frame = GLARE
	goal = INF
	if shots > 0:  # the pause before she turns back
		if _mine().all(func(b: StarBeams.Beam) -> bool: return b.lit):
			shots = 0
	else:
		rate = move_toward(rate, [0.66, 0.78, 0.88][phase - 1], dt * 1.4)
		spin += rate * sweep * dt
		_glance(dt)
	for b in _mine():
		b.dir = Vector2.from_angle(arm_angle(b.arm))
		b.from = tip(b.arm)
	if phase == 3 and not turned and timer < 3.1:
		turned = true
		shots = 1
		sweep = -sweep
		rate = 0.0
		for b in _mine():
			beams.dim(b, 0.8, sweep)
	if timer <= 0.0:
		beams.douse(self)
		attacking = false
		rate = 0.0
		enter(&"spent", [2.8, 2.6, 2.4][phase - 1])
		Sfx.play(&"lure_out", 0.0, -4.0)


## Her middle eye takes a shot now and then while the arms go round.
func _glance(dt: float) -> void:
	blink -= dt
	if blink > 0.0 or timer < 1.0:
		return
	blink = [1.35, 1.05, 0.85][phase - 1]
	_gaze(lead(0.6) if randf() < 0.6 else world.player.global_position, 0.66)


func _gaze(at: Vector2, guide: float) -> void:
	var dir := global_position.direction_to(at)
	beams.fire(self, global_position + dir * 16.0, dir, guide, 0.26)


## The beams that turn with her.
func _mine() -> Array[StarBeams.Beam]:
	return beams.list.filter(func(b: StarBeams.Beam) -> bool: return b.who == self and b.arm >= 0)


# ---------------------------------------------------------------------- salvo
## One arm after another, now at where the diver is, now at where they are heading. Later two
## and three at a time.
func _salvo() -> void:
	if shots <= 0:
		if _mine().is_empty():
			_rest(0.4)
		return
	shots -= 1
	timer = [0.48, 0.62, 0.54][phase - 1]
	if phase == 1:
		_shoot(world.player.global_position if shots % 2 else lead(0.65))
	else:
		_shoot(world.player.global_position)
		_shoot(lead(0.7))
		if phase == 3:  # and one for whoever doubles back
			_shoot(2.0 * world.player.global_position - lead(0.7))


func _shoot(at: Vector2) -> void:
	var best := -1
	var least := INF
	for i in on_her():
		var off := absf(angle_difference(arm_angle(i), tip(i).direction_to(at).angle())) + (0.9 if i == last_arm else 0.0)
		if off < least:
			least = off
			best = i
	last_arm = best
	if least > 1.7:  # no arm on that side: the middle eye does it, rather than shine through herself
		_gaze(at, [0.72, 0.66, 0.62][phase - 1])
		return
	var b := beams.fire(self, tip(best), tip(best).direction_to(at), [0.72, 0.66, 0.62][phase - 1], 0.26)
	b.arm = best


# ------------------------------------------------------------------ cartwheel
func _stand_up(seconds: float) -> void:
	aim = global_position.direction_to(lead(0.25))
	left = 460.0
	var side := aim.orthogonal() * (RIM - 3.0)
	for off: Vector2 in [Vector2.ZERO, side, -side]:
		left = minf(left, run_length(global_position + off, aim, left, 26.0))
	goal = INF
	enter(&"wheel_wind", seconds)
	warning = world.fx.warn_line(global_position, global_position + aim * (left + 12.0), RIM * 2.0, seconds)
	Sfx.play(&"star_spin")


func _wheel(dt: float) -> void:
	sprite.frame = SHUT
	edge = 1.0
	var before := global_position
	var go := minf(ROLL * dt, left)
	left -= go
	global_position += aim * go
	spin += signf(aim.x if aim.x else 1.0) * go / 24.0
	world.hurt_player_segment(before, global_position, RIM, title)
	world.smash_props(global_position, RIM)
	if randf() < dt * 40.0:
		world.fx.burst(global_position, Color(Art.CREAM, 0.6), 2, 60.0)
	if left > 0.5:
		return
	rolls -= 1
	world.shake(4.0)
	world.fx.burst(global_position + aim * 24.0, Art.CREAM, 14, 150.0, {dir = -aim, spread = 2.4})
	Sfx.play(&"boss_slam", 0.05, -3.0)
	if rolls > 0:
		_stand_up(0.7)
	else:
		attacking = false
		enter(&"flop", 0.85)


# ------------------------------------------------------------------ loose arms
func _let_go() -> void:
	var arms := on_her()
	arms.sort_custom(func(a: int, b: int) -> bool: return tip(a).distance_to(world.player.global_position) < tip(b).distance_to(world.player.global_position))
	for i in arms.slice(0, phase - 1):
		away[i] = -1.0
		var arm: StarArm = world.spawn(&"star_arm", world.room.nearest_fit(tip(i), 8.0), {no_drop = true, instant = true})
		arm.begin(self, i, arm_angle(i))
		loose.append(arm)
		world.fx.burst(global_position + Vector2.from_angle(arm_angle(i)) * 20.0, Art.CORAL, 16, 150.0)
	world.shake(2.5)
	Sfx.play(&"arm_off")
	world._hint(&"boss_star_arm", "Smash the loose arm before it crawls back to her")


func loose_arms() -> Array[StarArm]:
	loose = loose.filter(func(a: Variant) -> bool: return is_instance_valid(a) and not a.dead)
	return loose


func takes_back() -> bool:
	return dying < 0.0 and state not in [&"wheel", &"wheel_wind"]


## The arm made it home.
func regrow(i: int) -> void:
	away[i] = 0.0
	hp = minf(max_hp, hp + max_hp * HEAL)
	squash(0.12)
	world.fx.ring(global_position, 50.0, Art.MINT, 0.4, 3.0)
	world.fx.text(global_position + Vector2(0, -50), "Regrown", Art.MINT, 10, 1.0)
	Sfx.play(&"drink")


func lost(i: int) -> void:
	away[i] = REGROW


## Everything of hers that is still out in the room.
func _call_in() -> void:
	beams.douse()
	world.fx.cancel(warning)
	for a in loose_arms():
		a.leave()
	loose.clear()


# --------------------------------------------------------------------- moments
## Her own light, into her own eye.
func struck_back(at: Vector2) -> void:
	if dying >= 0.0 or state == &"dazed":
		return
	beams.douse(self)
	goal = INF
	rate = 0.0
	attacking = false
	enter(&"dazed", DAZE * STUN)
	hurt(Hit.new(&"blast", BURN, at.direction_to(global_position), 0.0, at))
	world.hitstop(0.1)
	world.shake(4.0)
	Sfx.play(&"hit_heavy", 0.0, 2.0, 0.7)
	world.fx.disc(global_position, 30.0, Color.WHITE, 0.2)
	world.fx.burst(global_position, Art.GOLD, 24, 190.0, {size = 3.0})
	world.fx.text(global_position + Vector2(0, -52), "DAZED", Art.GOLD, 20, 1.1)


func on_phase(_n: int) -> void:
	plan.clear()
	_call_in()
	away.fill(0.0)
	world.shake(4.0)
	world.fx.ring(global_position, 120.0, Art.GOLD, 0.5, 4.0)
	Sfx.play(&"star_spin", 0.0, 0.0, 0.8)
	if state != &"dazed":
		_rest(0.6)


func hurt(hit: Hit) -> bool:
	if state == &"dazed":
		hit.damage *= DAZED_TIMES
	elif state in [&"spent", &"flop"]:
		hit.damage *= SPENT_TIMES
	elif sprite.frame == SHUT:
		hit.damage *= SHUT_TIMES
	return super(hit)


func can_shrug() -> bool:
	return state not in [&"start", &"dazed", &"wheel", &"wheel_wind", &"flop", &"spent"]


func die(hit: Hit) -> void:
	if dying >= 0.0:
		return
	_call_in()
	super(hit)
	away.fill(0.0)
	Sfx.play(&"laser", 0.0, 0.0, 0.6)


## The lamps flare one last time and burn out, arm by arm. The eye goes last.
func go_down(dt: float) -> void:
	edge = move_toward(edge, 0.0, dt * 4.0)
	spin += dt * 7.0 * (1.0 - smoothstep(0.0, 2.2, dying))
	var lamps := 5 - clampi(int(dying / 0.42), 0, 5)
	while lit_up > lamps:
		lit_up -= 1
		world.fx.burst(tip(lit_up), Art.GOLD, 18, 170.0)
		world.fx.disc(tip(lit_up), 14.0, Art.CREAM)
		world.shake(3.0)
		Sfx.play(&"burst", 0.0, -2.0, 1.2 - 0.12 * (5 - lit_up))
	sprite.frame = DIZZY if dying < 2.3 else DEAD
	if dying < 2.3:
		world.shake(1.0)
	sheen.energy = 0.5 + 0.9 * lamps / 5.0 * absf(sin(age * 20.0)) if dying < 2.3 else 0.0


func on_death() -> void:
	body.queue_free()
	beams.queue_free()
	beams._light.queue_free()
	world.terrain.parts.erase(beams)


func _move(_motion: Vector2) -> void:
	pass


# --------------------------------------------------------------------- drawing
func _paint() -> void:
	super()
	var m: ShaderMaterial = sprite.material
	for i in 5:
		var arm := limbs[i]
		arm.visible = away[i] == 0.0
		(arm.material as ShaderMaterial).set_shader_parameter("flash", _flash * 0.5)
		(arm.material as ShaderMaterial).set_shader_parameter("tint", m.get_shader_parameter("tint"))
		arm.scale = sprite.scale
		pose(arm, arm_angle(i), _row(i))
	_place_body()
	queue_redraw()


func _row(i: int) -> int:
	if i >= lit_up or state in [&"spent", &"dazed", &"flop"]:
		return 2
	if state == &"shed" or dying >= 0.0:
		return 1
	return 1 if beams.list.any(func(b: StarBeams.Beam) -> bool: return b.who == self and b.arm == i) else 0


## On edge she stands among the others; flat, she lies under their feet.
func _place_body() -> void:
	var under: Node = self if edge > 0.0 and dying < 0.0 else world.fx.floor_layer
	if body.get_parent() != under:
		body.get_parent().remove_child(body)
		under.add_child(body)
	body.position = Vector2(0, -LIFT * edge) if under == self else global_position + Vector2(0, -LIFT * edge)


func _draw() -> void:
	if edge > 0.0:
		draw_set_transform(Vector2(0, 6), 0.0, Vector2(1.0, 0.35))
		draw_circle(Vector2.ZERO, 26.0, Color(Art.INK, 0.5 * edge))


# ------------------------------------------------------------------- for the bot
func peril(at: Vector2) -> float:
	var d := beams.peril(at)
	if state == &"wheel" and Feature.near_segment(at, global_position, global_position + aim * left) < RIM + 9.0:
		d += 1.8
	return d


func advice(p: Player) -> Dictionary:
	var here := p.global_position
	var out := global_position.direction_to(here)
	if state in [&"dazed", &"spent", &"flop"]:
		return {}
	var iron := p.anchor
	if state in [&"salvo", &"sweep_wind", &"sweep"] and iron.state == Anchor.STUCK:
		var way := iron.global_position - global_position
		if way.length() > TIP + 6.0 and way.length() < 150.0 and absf(way.angle_to(out)) < 0.8:  # stand behind it
			return {stand = iron.global_position + way.normalized() * 24.0, pull = 2.2, wait = true, plant = true}
	if state == &"salvo" and iron.state == Anchor.HELD and shots > 1 and here.distance_to(global_position) > 125.0:  # far enough to land it in front of her
		return {at = global_position + out * (TIP + 10.0), stand = global_position + out * 178.0, wait = here.distance_to(global_position) < 168.0, must = true}
	if state in [&"sweep_wind", &"sweep"]:  # the middle of the gap
		var ahead := TAU
		var behind := TAU
		for b in _mine():
			var off := wrapf(b.dir.angle_to(out) * b.turn, 0.0, TAU)
			ahead = minf(ahead, off)
			behind = minf(behind, TAU - off)
		if ahead < TAU:
			return {stand = global_position + out.rotated((behind - ahead) * 0.5 * sweep) * 92.0}
	for a in loose_arms():
		if a.global_position.distance_to(here) < 200.0:
			return {at = a.global_position, stand = a.global_position + a.global_position.direction_to(here) * 84.0}
	return {}
