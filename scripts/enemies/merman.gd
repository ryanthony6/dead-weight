class_name RandomMan
extends Boss
## Some guy with a fish tail, in the middle of the proudest city there is. Round and friendly, he lands on
## people, lets the anchor bounce off his belly and has his lunch. Then the lunch ends up on the floor, and he
## stands there in gold. What is left to beat him with is his breath: every attack costs some, and when it is
## gone he pops back into his old shape and gasps.

const AIRTIME := 1.15  ## of the big jump
const HOP_TIME := 0.6  ## and of the small ones
const AIM_TIME := 0.36  ## how long the big jump still follows the diver
const SPLASH := 42.0
const HOP_SPLASH := 30.0
const PRONE := [1.7, 1.5, 1.15]  ## seconds on his belly, per phase
const OPEN_TIMES := 2.2  ## damage while he gets up, eats, or lies there
const POP_TIMES := 2.0  ## and while he is out of breath
const BITE := 0.012  ## of his health, for every mouthful
const BITES := 4
const SOLID := 0.65  ## swing behind a blow that counts as one
const DENT := 0.34  ## seconds the anchor sits in his belly before it is sent back
const TURN := [1.5, 1.7, 1.7]  ## how fast he keeps his front to the diver, in radians
const CHANGE := 4.5
const DASH := 600.0
const FIST := 15.0  ## half the width of what a dash hits
const DASH_TELL := [0.7, 0.52, 0.42]  ## before the first, second and third punch
const FLEX_TELL := 1.3
const FLEX_REACH := 172.0
const THROWN := 560.0  ## how fast the blast throws the diver
const FELLED := 3.6  ## seconds on the floor, before Boss.STUN takes its share
const POPPED := 2.0
const COST := {&"dash": 0.14, &"flex": 0.3, &"cast": 0.26, &"flop": 0.3}  ## breath, out of 1. What hits the diver costs half
const SHORT_WIND := 1.3  ## times that, on the last stretch
const TRICKS: Array[StringName] = [&"leaden", &"brittle", &"waterlogged", &"dread", &"dazzled", &"rusted", &"frayed"]  ## weaknesses that work without the boss they come from

## Sheet, columns, rows, and where its middle sits when he looks right.
const ROUND := ["merman_round", 20, 1, Vector2(2, -26)]
const STRONG := ["merman_strong", 14, 3, Vector2(6, -42)]
const SHINING := ["merman_change", 11, 1, Vector2(6, -42)]

enum { R_IDLE, R_WAVE = 4, R_CROUCH = 6, R_AIR, R_FLAT, R_UP, R_BELLY, R_LUNCH, R_BITE, R_SAD, R_PANT, R_LOOK = 16, R_GONE, R_OKAY, R_SHRUG }  ## merman_round.png
enum { S_IDLE, S_CROSS = 4, S_WIND, S_PUNCH, S_CHARGE, S_FLEX, S_AIM, S_THREW, S_PULL, S_DOWN, S_LEAP }  ## merman_strong.png, one row per state of breath

var plan: Array[StringName] = []
var combo: Array[StringName] = []  ## what follows without a pause
var look: Array = ROUND
var guard := Vector2.DOWN  ## the way his belly points
var from := Vector2.ZERO
var goal := Vector2.ZERO
var aim := Vector2.RIGHT
var left := 0.0
var span := 1.0  ## how long this jump takes
var height := 0.0  ## above the floor
var hops := 0  ## small jumps still to come before the big one
var punches := 0
var thrown := 0  ## of the row, for how quick the next one is
var to_flop := false  ## this row of punches ends on his belly
var breath := 1.0
var landed := false  ## the attack has hit the diver
var bites := 0
var iron_back := false  ## the diver's anchor is on its way back from his belly
var iron_was := Vector2.ZERO
var gold := 0.0  ## how much light there is, for the change and the flex
var wave: BellyWave
var hook: GoldAnchor
var lunch: Sprite2D
var crumbs: Sprite2D
var glow := Node2D.new()
var held := Node2D.new()  ## what is in his hands when he throws
var ground := Node2D.new()
var _step := 0  ## of the change
var _huff := 0.0


func ready_up() -> void:
	title = "???"
	boss = true
	max_hp = 5000.0
	cuts = [0.6, 0.25]
	weight = 900.0
	speed = 40.0
	touch = false
	pearls = 25
	death_time = 4.4
	blows_up = false
	hug_reach = 22.0
	hug_blast = 32.0
	timer = 1.7
	set_sprite(ROUND[0], ROUND[1], ROUND[3])
	_wear(ROUND)
	lunch = Art.sprite("merman_sandwich", 5)
	lunch.visible = false
	add_child(lunch)
	crumbs = Art.sprite("merman_sandwich", 5)
	crumbs.frame = 4
	crumbs.visible = false
	world.fx.floor_layer.add_child(crumbs)
	ground.draw.connect(_draw_ground)
	world.fx.floor_layer.add_child(ground)
	held.draw.connect(_draw_held)
	add_child(held)
	glow.material = Art.unlit(true)
	glow.z_index = 6
	glow.draw.connect(_draw_glow)
	add_child(glow)
	wave = BellyWave.install(world, title)
	hook = GoldAnchor.install(world, title)
	hook.crossed.connect(_yanked)


func think(dt: float) -> void:
	timer -= dt
	velocity = Vector2.ZERO
	var d := to_player()
	match state:
		&"start":  # hello
			if age < dt * 1.5:
				_lay()
			sprite.frame = R_WAVE + int(age * 6.0) % 2
			if timer <= 0.0:
				world._hint(&"boss_belly", "His belly sends the anchor back at you. Throw past him, then haul it through his back")
				_rest(0.5)
		&"stroll":
			sprite.frame = R_IDLE + int(age * 5.0) % 4
			_turn_to(d, dt)
			velocity = path_dir() * speed if d.length() > 58.0 else Vector2.ZERO
			if timer <= 0.0:
				_next()
		&"dent":
			_hold_iron()
		&"crouch":
			sprite.frame = R_CROUCH if look == ROUND else S_CHARGE
			if timer <= 0.0:
				_jump()
		&"air":
			_fly(dt)
		&"prone":
			sprite.frame = R_FLAT if timer > 0.45 else R_UP
			if timer <= 0.0:
				if phase == 3:
					_pull_up()
				else:
					_rest(0.35)
		&"lunch":
			sprite.frame = R_LUNCH
			if timer <= 0.0:
				bites = BITES
				enter(&"eat", 0.4)
		&"eat":
			_eat()
		&"sad":
			sprite.frame = R_SAD
			if timer <= 0.0:
				_rest(0.2)
		&"change":
			_change(dt)
		&"poise":
			_sway(dt, d)
			if timer <= 0.0:
				_next()
		&"dash_wind":
			_pose(S_WIND)
			velocity = -aim * 14.0
			if timer <= 0.0:
				enter(&"dash", 2.0)
				Sfx.play(&"punch", 0.05, 0.0, 1.0 + 0.08 * thrown)
		&"dash":
			_dash(dt)
		&"flex_wind":
			_pose(S_CHARGE)
			gold = 1.0 - timer / FLEX_TELL
			if timer <= 0.0:
				_flex()
		&"flexed":
			_pose(S_FLEX)
			gold = move_toward(gold, 0.0, dt * 3.0)
			if timer <= 0.0:
				_after(0.3)
		&"aim":
			_pose(S_AIM)
			if timer <= 0.0:
				_pose(S_THREW)
				hook.throw(hand(), goal, 0.8 if not combo.is_empty() else [0.0, 1.9, 1.5][phase - 1])
				enter(&"cast", 9.0)
		&"cast":
			_pose(S_THREW if hook.state == GoldAnchor.OUT else S_PULL)
			hook.grip = hand()
			if hook.state == GoldAnchor.HOME:
				_spend(&"cast", hook.landed > 0)
				_after(0.35)
		&"down":
			_pose(S_DOWN)
			if timer <= 0.0:
				_rest(0.3)
		&"popped":
			sprite.frame = R_PANT + int(age * 4.0) % 2
			_huff -= dt
			if _huff <= 0.0:
				_huff = 0.62
				Sfx.play(&"pant", 0.04)
			if timer <= 0.0:
				_pull_up()
		&"pull_up":  # quicker than the first time
			_wear(SHINING)
			sprite.frame = 5 + clampi(int((0.5 - timer) / 0.1), 0, 4)
			if timer <= 0.0:
				_wear(STRONG)
				breath = 1.0
				Sfx.play(&"flex", 0.0, -5.0)
				_rest(0.25)
	_mind_iron()
	if look == STRONG:
		_sweat(dt)


# ---------------------------------------------------------------- what comes next
func _rest(seconds: float) -> void:
	attacking = false
	enter(&"stroll" if phase == 1 else &"poise", seconds)


## Straight on with whatever belongs to it, or a moment's rest.
func _after(seconds: float) -> void:
	if combo.is_empty() or breath <= 0.0:
		_rest(seconds)
	else:
		_next()


func _next() -> void:
	if phase > 1 and breath <= 0.0:
		_pop()
		return
	attacking = true
	if combo.is_empty():
		if plan.is_empty():
			_deal()
		_last = plan.pop_front()
		if _last == &"cast_flex":
			combo.assign([&"cast", &"flex", &"cast"])
		else:
			combo.assign([_last])
	landed = false
	match combo.pop_front():
		&"flop":
			hops = 0
			enter(&"crouch", 0.5)
		&"hops":
			hops = 2
			enter(&"crouch", 0.45)
		&"lunch":
			world._hint(&"boss_lunch", "He gets better while he eats. Knock the sandwich out of his hand")
			enter(&"lunch", 0.65)
		&"dash":
			_line_up(3, false)
		&"dash_flop":
			_line_up(2, true)
		&"flex":
			world._hint(&"boss_flex", "Leave the anchor in the floor and hold on, or the light throws you across the room")
			enter(&"flex_wind", FLEX_TELL)
			Sfx.play(&"laser_charge", 0.0, -2.0, 0.6)
		&"cast":
			world._hint(&"boss_cast", "When his anchor is stuck, throw yours over his chain and haul")
			_aim_hook()


## A fresh round of moves, never the same one twice running. He doesn't open with lunch.
func _deal() -> void:
	match phase:
		1: plan.assign([&"flop", &"hops", &"lunch"])
		2: plan.assign([&"dash", &"flex", &"cast", &"dash", &"cast"])
		3: plan.assign([&"dash_flop", &"cast_flex", &"dash", &"flex", &"dash_flop"])
	plan.shuffle()
	while not _well_dealt():
		plan.shuffle()


func _well_dealt() -> bool:
	if _last == &"" and plan[0] == &"lunch":
		return false
	var before := _last
	for m in plan:
		if m == before:
			return false
		before = m
	return true


func _spend(what: StringName, hit: bool) -> void:
	breath = maxf(0.0, breath - COST[what] * (0.5 if hit else 1.0) * (SHORT_WIND if phase == 3 else 1.0))


## Another of the usual weaknesses, never the one it was.
func _lay() -> void:
	var run := Game.run
	run.weakness = TRICKS.filter(func(w: StringName) -> bool: return w != run.weakness).pick_random()
	Game.discover(run.weakness)


# ------------------------------------------------------------------- his clothes
func _wear(what: Array) -> void:
	if sprite.texture == Art.tex(what[0]):
		return
	look = what
	sprite.frame = 0
	sprite.texture = Art.tex(what[0])
	sprite.hframes = what[1]
	sprite.vframes = what[2]
	radius = 21.0 if what == ROUND else 17.0


## A frame of the strong sheet, from the row that fits his breath.
func _pose(column: int) -> void:
	sprite.frame = tired() * STRONG[1] + column


func tired() -> int:
	return 0 if breath > 0.62 else 1 if breath > 0.3 else 2


func hand() -> Vector2:
	return global_position + Vector2(38.0 * (-1.0 if sprite.flip_h else 1.0), 4.0)


func _inside(at: Vector2) -> Vector2:
	var r := world.room.rect.grow(-24.0)
	return world.room.nearest_fit(at.clamp(r.position, r.end), 16.0)


# ------------------------------------------------------------------- the belly
func _turn_to(d: Vector2, dt: float) -> void:
	var most: float = TURN[phase - 1] * dt
	guard = guard.rotated(clampf(guard.angle_to(d), -most, most)).normalized()
	face(guard)


func _bouncy() -> bool:
	return phase == 1 and state in [&"start", &"stroll", &"dent"]


## Only what comes at his front.
func blocks(hit: Hit) -> bool:
	if not _bouncy() or hit.kind not in [&"throw", &"haul", &"zip", &"slam"]:
		return false
	var iron := world.player.anchor
	var way := iron.dir if hit.kind in [&"throw", &"haul"] else hit.from.direction_to(global_position)
	return way.dot(guard) < 0.2


## It sinks in, and the line it will come back on lights up.
func _dent() -> void:
	var iron := world.player.anchor
	aim = -iron.dir
	timer = maxf(timer, 0.4)
	left = timer  # what he was about to do has to wait
	enter(&"dent", DENT)
	goal = global_position + aim * (radius + 2.0)
	iron.pin(goal)
	iron.heave = false
	sprite.frame = R_BELLY
	face(aim)
	squash(0.3)
	world.shake(1.5)
	Sfx.play(&"belly_bounce", 0.05)
	warning = world.fx.warn_line(goal, goal + aim * run_length(goal, aim, 150.0, 4.0), 16.0, DENT)


func _hold_iron() -> void:
	var iron := world.player.anchor
	sprite.frame = R_BELLY
	world.player.snared = true  # nobody zips to it now
	if timer > 0.0:
		iron.pin(goal)
		return
	enter(&"stroll", left)
	squash(-0.25)
	iron.state = Anchor.FLYING
	iron.launch(aim, 0.0)
	iron._hit[self] = true
	iron_back = true
	iron_was = iron.global_position
	Sfx.play(&"boing", 0.0, 0.0, 0.8)
	world.fx.burst(goal, Art.CREAM, 8, 120.0, {dir = aim, spread = 1.0})


## It hits the diver on the way back, also when they pull at it.
func _mind_iron() -> void:
	if not iron_back:
		return
	var iron := world.player.anchor
	world.hurt_player_segment(iron_was, iron.global_position, 5.0, title)
	iron_was = iron.global_position
	if iron.state in [Anchor.HELD, Anchor.STUCK]:
		iron_back = false


# ------------------------------------------------------------------- the flop
func _jump() -> void:
	from = global_position
	goal = _landing(lead(0.2))
	gone = true
	span = HOP_TIME if hops > 0 else AIRTIME
	if hops > 0:
		warning = world.fx.warn_circle(goal, HOP_SPLASH, span)
	enter(&"air", span)
	face(goal - from)
	Sfx.play(&"roll", 0.0, 0.0, 0.6)
	world.fx.burst(from, Art.CREAM, 10, 100.0)


func _fly(dt: float) -> void:
	var k := clampf(1.0 - timer / span, 0.0, 1.0)
	var aiming := hops == 0 and not wave.marked
	if aiming:
		goal = goal.move_toward(_landing(lead(0.15)), 260.0 * dt)
		if span - timer >= AIM_TIME:
			warning = world.fx.warn_circle(goal, SPLASH, timer)
			wave.mark(goal, world.player.global_position)
	global_position = global_position.lerp(goal, 1.0 - exp(-7.0 * dt)) if k < 0.9 else goal
	height = 4.0 * k * (1.0 - k) * (92.0 if hops == 0 else 46.0)
	if look == STRONG and k < 0.35:
		_pose(S_LEAP)
	else:
		_wear(ROUND)  # he comes down as he used to
		sprite.frame = R_AIR
	if timer <= 0.0:
		_land()


## Never so close to a wall that there is no way out from under him.
func _landing(at: Vector2) -> Vector2:
	var r := world.room.rect.grow(-(SPLASH + 8.0))
	return world.room.nearest_fit(at.clamp(r.position, r.end), 16.0)


func _land() -> void:
	gone = false
	height = 0.0
	global_position = goal
	squash(0.35)
	Sfx.play(&"flop", 0.05, 0.0, 1.25 if hops > 0 else 1.0)
	world.smash_props(goal, HOP_SPLASH)
	if hops > 0:
		hops -= 1
		world.hurt_player_circle(goal, HOP_SPLASH - 3.0, title)
		world.shake(2.5)
		world.fx.ring(goal, HOP_SPLASH + 6.0, Art.CREAM, 0.25, 3.0)
		sprite.frame = R_CROUCH
		enter(&"crouch", 0.24)
		return
	world.hurt_player_circle(goal, SPLASH - 3.0, title)
	world.shake(6.0)
	world.fx.ring(goal, SPLASH + 14.0, Art.CREAM, 0.35, 5.0)
	world.fx.burst(goal, Art.CREAM, 24, 190.0)
	world.terrain.slam_at(goal, SPLASH)
	wave.burst()
	attacking = false
	enter(&"prone", PRONE[phase - 1])


# ------------------------------------------------------------------- lunch
func _eat() -> void:
	sprite.frame = R_BITE if timer < 0.3 else R_LUNCH
	if timer > 0.0:
		return
	bites -= 1
	timer = 0.75
	var top: float = max_hp * (1.0 if phase == 1 else cuts[phase - 2])
	var gain := minf(max_hp * BITE, top - hp)
	Sfx.play(&"munch", 0.08)
	world.fx.burst(global_position + Vector2(8.0 * facing.x, -40), Art.GOLD, 5, 60.0)
	if gain > 0.0:
		hp += gain
		world.fx.text(global_position + Vector2(0, -66), "+%d" % ceili(gain), Art.MINT)
	if bites <= 0:
		_rest(0.4)


func _lose_lunch() -> void:
	attacking = false
	enter(&"sad", 1.5)
	_drop_sandwich(world.player.global_position.direction_to(global_position))
	world.fx.text(global_position + Vector2(0, -58), "My lunch", Art.SKY, 10, 1.2)


func _drop_sandwich(way: Vector2) -> void:
	crumbs.visible = true
	crumbs.position = world.room.nearest_fit(global_position + way.rotated(0.7) * 34.0, 6.0)
	world.fx.burst(crumbs.position, Art.GOLD, 8, 80.0)
	Sfx.play(&"sandwich_drop")


# ------------------------------------------------------------------- the change
## [seconds in, frame of merman_change.png]
const STEPS := [[0.0, 0], [0.7, 1], [1.2, 2], [2.5, 3], [2.75, 4], [3.0, 5], [3.25, 6], [3.5, 7], [3.75, 8], [REVEAL, 9], [4.3, 10]]
const REVEAL := 4.0  ## he stands there in gold, on the hit in the sound
const SOUND_HIT := 2.7  ## seconds into transform.wav


func _change(dt: float) -> void:
	var t := CHANGE - timer
	while _step < STEPS.size() and t >= STEPS[_step][0]:
		sprite.frame = STEPS[_step][1]
		match _step:
			2:
				world.fx.text(global_position + Vector2(0, -58), "Okay.", Art.CREAM, 20, 1.2)
				world.set_gloom(0.75, 1.2)
				Sfx.play(&"okay", 0.0)
			8:
				world.set_gloom(0.0, 0.25)
				world.shake(4.0)
			9:
				_reveal()
		_step += 1
	if t >= REVEAL - SOUND_HIT and t - dt < REVEAL - SOUND_HIT:
		Sfx.play(&"transform", 0.0)
	if t < 1.6:  # to where all of him can be seen
		global_position.y = move_toward(global_position.y, maxf(global_position.y, world.room.rect.position.y + 112.0), 90.0 * dt)
	gold = clampf((t - 2.4) / 1.4, 0.0, 1.0) if t < REVEAL else clampf(1.0 - (t - REVEAL) / 0.45, 0.0, 1.0)
	if t > 2.4 and t < REVEAL - 0.1:
		world.shake(1.0 + gold)
		var out := Vector2.from_angle(randf() * TAU)
		world.fx.burst(global_position + Vector2(0, -34) + out * 62.0, Art.GOLD, 1, 170.0, {dir = -out, spread = 0.1, life = 0.35, size = 3.0})
	sprite.modulate = Color(3.2, 3.0, 2.6) if _step in range(4, 10) else Color.WHITE  # shines in the dark
	if timer <= 0.0:
		gone = false
		gold = 0.0
		_wear(STRONG)
		_rest(0.3)


func _reveal() -> void:
	Sfx.music(&"merman_strong", 0.0)  # a fade would swallow its first beat
	_lay()
	world.shake(6.0)
	world.fx.ring(global_position + Vector2(0, -30), 130.0, Art.GOLD, 0.6, 6.0)
	world.fx.burst(global_position + Vector2(0, -34), Art.GOLD, 40, 230.0, {life = 0.8, size = 3.0})
	world._hint(&"boss_breath", "Every attack costs him breath. Keep out of the way until he has none left")


# ------------------------------------------------------------------- the strong one
## Keeps his distance and never stands quite still.
func _sway(dt: float, d: Vector2) -> void:
	_pose(S_IDLE + int(age * (6.0 - tired() * 1.2)) % 4)
	face(d)
	var want := world.player.global_position - d.normalized().rotated(0.5 * sin(age * 0.8)) * 108.0
	velocity = (_inside(want) - global_position).limit_length(1.0) * 74.0
	gold = move_toward(gold, 0.0, dt * 3.0)


## The redder his face, the more of it runs off him.
func _sweat(dt: float) -> void:
	if randf() < dt * [0.0, 5.0, 13.0][tired()]:
		var at := global_position + Vector2(randf_range(-14, 14), randf_range(-84, -56))
		world.fx.burst(at, Art.SKY, 1, 40.0, {rise = -160.0, life = 0.6, size = 3.0})


func _line_up(count: int, then_flop: bool) -> void:
	punches = count
	thrown = 0
	to_flop = then_flop
	_aim_dash()


func _aim_dash() -> void:
	var to := lead(0.3)
	aim = global_position.direction_to(to)
	left = run_length(global_position, aim, minf(global_position.distance_to(to) + 80.0, 240.0), 17.0)
	face(aim)
	landed = false
	var seconds: float = DASH_TELL[thrown] * (0.92 if phase == 3 else 1.0)
	enter(&"dash_wind", seconds)
	warning = world.fx.warn_line(global_position, global_position + aim * (left + 10.0), FIST * 2.0, seconds)


func _dash(dt: float) -> void:
	_pose(S_PUNCH)
	var before := global_position
	var go := minf(DASH * dt, left)
	left -= go
	global_position += aim * go
	landed = world.hurt_player_segment(before, global_position + aim * 10.0, FIST, title) or landed
	world.smash_props(global_position, FIST)
	if int(age * 30.0) % 2:
		world.fx.ghost(sprite, Color(Art.GOLD, 0.6), 0.2)
	if left > 0.5:
		return
	_spend(&"dash", landed)
	punches -= 1
	thrown += 1
	world.shake(2.5)
	world.fx.ring(global_position + aim * 24.0, 20.0, Art.GOLD, 0.2, 3.0)
	Sfx.play(&"smack", 0.05, -4.0, 0.8)
	if punches > 0:
		_aim_dash()
	elif to_flop:
		_spend(&"flop", false)
		hops = 0
		enter(&"crouch", 0.3)
	else:
		_after(0.35)


func _flex() -> void:
	enter(&"flexed", 0.5)
	gold = 1.0
	var p := world.player
	Sfx.play(&"flex", 0.0)
	world.shake(6.0)
	world.fx.ring(global_position, FLEX_REACH, Art.GOLD, 0.45, 8.0)
	world.fx.disc(global_position, FLEX_REACH * 0.7, Color(Art.GOLD, 0.35), 0.2)
	var out := global_position.direction_to(p.global_position)
	var held := p.anchor.holding()
	landed = false
	if global_position.distance_to(p.global_position) < FLEX_REACH:
		if held:
			world.fx.text(p.global_position + Vector2(0, -26), "Held fast", Art.MINT)
		elif p.iframes <= 0.0 or p.state == Player.NORMAL:
			landed = world.hurt_player_circle(p.global_position, 4.0, title)
			p.velocity = out * THROWN
	_spend(&"flex", landed)


func _aim_hook() -> void:
	var to := lead(0.3)
	face(to - global_position)
	aim = hand().direction_to(to)
	var far := run_length(hand(), aim, minf(hand().distance_to(to) + 70.0, 210.0), 8.0)
	goal = hand() + aim * far
	enter(&"aim", 0.64 if phase == 2 else 0.56)
	warning = world.fx.warn_line(hand(), goal, GoldAnchor.WIDE * 2.0, timer)
	Sfx.play(&"hook", 0.0, -2.0, 0.7)


## His chain goes along with the diver's anchor, and he with it.
func _yanked() -> void:
	if state != &"cast":
		return
	_spend(&"cast", false)
	hook.drop()
	combo.clear()
	attacking = false
	enter(&"down", FELLED * STUN)
	face(to_player())
	world.hitstop(0.12)
	world.shake(5.0)
	world.charge(0.05)
	squash(0.3)
	Sfx.play(&"trip", 0.0, 2.0, 0.7)
	Sfx.play(&"flop", 0.0, -4.0, 1.2)
	world.fx.ring(global_position, 50.0, Art.GOLD, 0.3, 4.0)
	world.fx.text(global_position + Vector2(0, -60), "PULLED OVER", Art.GOLD, 20, 1.1)


## Out of breath.
func _pop() -> void:
	combo.clear()
	attacking = false
	gold = 0.0
	_wear(ROUND)
	enter(&"popped", POPPED)
	_huff = 0.25
	squash(0.4)
	world.shake(3.0)
	Sfx.play(&"pop_back", 0.0)
	world.fx.disc(global_position + Vector2(0, -30), 34.0, Art.CREAM, 0.2)
	world.fx.burst(global_position + Vector2(0, -34), Art.GOLD, 22, 170.0, {size = 3.0})
	world.fx.bubbles(global_position + Vector2(0, -40), 12)
	world.fx.text(global_position + Vector2(0, -66), "OUT OF BREATH", Art.GOLD, 20, 1.2)


func _pull_up() -> void:
	enter(&"pull_up", 0.5)


# ---------------------------------------------------------------------- moments
## Whatever he was in the middle of is off, and he is back on the floor.
func _break_off() -> void:
	world.fx.cancel(warning)
	wave.clear()
	hook.drop()
	combo.clear()
	hops = 0
	punches = 0
	attacking = false
	iron_back = false
	gone = false
	gold = 0.0
	if height > 0.0:
		height = 0.0
		global_position = _inside(global_position)


func hurt(hit: Hit) -> bool:
	if gone or dying >= 0.0:
		return false
	var iron := world.player.anchor
	if blocks(hit) and not hit.pierce:
		if hit.kind == &"throw" and iron.state == Anchor.FLYING and iron.global_position.distance_to(global_position) < radius + 26.0:
			_dent()
			return false
		return super(hit)
	match state:
		&"prone", &"lunch", &"eat", &"sad", &"down":
			hit.damage *= OPEN_TIMES
		&"popped":
			hit.damage *= POP_TIMES
	var solid := hit.kind in [&"zip", &"slam", &"whale", &"blast"] or (hit.kind in [&"throw", &"haul"] and iron.swing >= SOLID)
	if not super(hit):
		return false
	if solid and dying < 0.0 and state in [&"lunch", &"eat"]:
		_lose_lunch()
	return true


func on_phase(n: int) -> void:
	plan.clear()
	_break_off()
	world.shake(4.0)
	if n == 2:
		Sfx.stop_music(0.5)
		if not crumbs.visible:
			_drop_sandwich(Vector2(1.0 if world.player.global_position.x < global_position.x else -1.0, 0.0))
		_wear(SHINING)
		face(crumbs.position - global_position)
		_step = 0
		gone = true  # out of reach until he is done
		enter(&"change", CHANGE)
		return
	_lay()
	world.fx.ring(global_position, 110.0, Art.GOLD, 0.5, 4.0)
	Sfx.play(&"flex", 0.0, -3.0, 0.8)
	if look == STRONG:
		_rest(0.6)
	else:  # caught out of breath, or on his belly
		_pull_up()


func can_shrug() -> bool:
	return state in [&"stroll", &"poise", &"cast"]


func on_shrug() -> void:
	squash(0.3)


func die(hit: Hit) -> void:
	if dying >= 0.0:
		return
	_break_off()
	super(hit)
	state = &"bye"
	_wear(ROUND)
	velocity = Vector2.ZERO
	world.set_gloom(0.0, 0.4)
	Sfx.play(&"pop_back", 0.0)
	world.fx.disc(global_position + Vector2(0, -30), 40.0, Art.CREAM, 0.25)
	world.fx.burst(global_position + Vector2(0, -34), Art.GOLD, 30, 200.0, {size = 3.0})


## Round again. A shrug, a wave, and he swims off.
func go_down(dt: float) -> void:
	velocity = Vector2.ZERO
	if dying < 0.6:
		sprite.frame = R_UP
	elif dying < 1.7:
		sprite.frame = R_SHRUG
	else:
		if dying - dt < 1.7:
			Sfx.play(&"wave_bye", 0.0)
		sprite.frame = R_WAVE + int(age * 6.0) % 2
	if dying > 2.8:
		var k := (dying - 2.8) / (death_time - 2.8)
		height = 230.0 * k * k
		sprite.modulate.a = 1.0 - smoothstep(0.7, 1.0, k)
		crumbs.modulate.a = sprite.modulate.a
		if randf() < dt * 26.0:
			world.fx.bubbles(global_position + Vector2(randf_range(-20, 20), -height - 10.0), 2)
	ground.queue_redraw()
	queue_redraw()


func on_death() -> void:
	wave.remove()
	hook.remove()
	crumbs.queue_free()
	ground.queue_free()


# --------------------------------------------------------------------- drawing
func _paint() -> void:
	super()
	var side := -1.0 if sprite.flip_h else 1.0
	sprite.offset = Vector2(look[3].x * side, look[3].y)
	sprite.position.y = -height
	if look == STRONG and dying < 0.0:  # the more tired, the slower and deeper he breathes
		var deep: float = [0.006, 0.014, 0.026][tired()]
		sprite.scale.y *= 1.0 + deep * sin(age * [7.0, 5.0, 3.6][tired()])
	elif state == &"popped":
		sprite.scale *= Vector2(1.0 + 0.04 * sin(age * 9.0), 1.0 - 0.04 * sin(age * 9.0))
	lunch.visible = state in [&"lunch", &"eat"]
	if lunch.visible:
		lunch.frame = clampi(BITES - bites, 0, 3) if state == &"eat" else 0
		lunch.flip_h = sprite.flip_h
		lunch.position = Vector2(-1.0 * side, -32.0 if sprite.frame == R_LUNCH else -42.0)
	glow.queue_redraw()
	ground.queue_redraw()
	held.queue_redraw()
	queue_redraw()


func _draw() -> void:
	var small := 1.0 - 0.45 * minf(1.0, height / 92.0)
	draw_set_transform(Vector2(0, 8), 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, 26.0 * small, Color(Art.INK, 0.45 * (sprite.modulate.a if sprite else 1.0)))


## The front of him that things bounce off, and how far the flex will reach.
func _draw_ground() -> void:
	var here := global_position
	if _bouncy() and rising <= 0.0 and dying < 0.0:
		var a := guard.angle()
		ground.draw_arc(here, radius + 7.0, a - 1.35, a + 1.35, 24, Color(Art.RED.darkened(0.15), 0.3), 6.0)
		ground.draw_arc(here, radius + 9.0, a - 1.35, a + 1.35, 24, Color(Art.RED.darkened(0.15), 0.85), 1.0)
	if state == &"flex_wind":
		var k := 1.0 - timer / FLEX_TELL
		ground.draw_circle(here, FLEX_REACH, Color(Art.GOLD, 0.08 + 0.10 * k))
		ground.draw_arc(here, FLEX_REACH, 0.0, TAU, 72, Color(Art.ORANGE, 0.95), 2.0)
		for i in 3:  # drawn in to him, faster and faster
			var r := FLEX_REACH * (1.0 - fposmod(k * (1.0 + k) * 1.5 + i / 3.0, 1.0))
			ground.draw_arc(here, maxf(r, 2.0), 0.0, TAU, 56, Color(Art.CREAM, 0.6 * k), 2.0)


## His anchor before it leaves his hand, and the end of the chain that runs up to it.
func _draw_held() -> void:
	var side := -1.0 if sprite.flip_h else 1.0
	if state == &"aim":
		var sheet := Art.tex("merman_anchor")
		held.draw_texture_rect_region(sheet, Rect2(Vector2(-26.0 * side - 18.0, -114.0), Vector2(36, 36)), Art.cell(sheet, posmod(roundi(aim.angle() / TAU * 16.0), 16), 16))
	elif state == &"cast" and hook.state != GoldAnchor.HOME:
		var tex := Art.tex("chain")
		var up := Vector2((46.0 if hook.state == GoldAnchor.OUT else 34.0) * side, -60.0)
		var down := hand() - global_position
		var way := up.direction_to(down)
		for i in int(up.distance_to(down) / GoldAnchor.LINK):
			held.draw_set_transform((up + way * (i + 0.5) * GoldAnchor.LINK).round(), way.angle())
			held.draw_texture_rect_region(tex, Rect2(-3, -3, 6, 6), Art.cell(tex, i % 2, 2), GoldAnchor.TONE)
		held.draw_set_transform(Vector2.ZERO)


func _draw_glow() -> void:
	if gold <= 0.0:
		return
	var soft := Art.tex("glow")
	var up := Vector2(0, -36 - height)
	if state == &"change":  # it fills the room
		glow.draw_rect(Rect2(world.room.rect.position - global_position - Vector2(60, 60), world.room.rect.size + Vector2(120, 120)), Color(Art.GOLD, 0.42 * gold))
		for i in 10:
			var a := i * TAU / 10.0 + age * 0.5
			var way := Vector2.from_angle(a) * (90.0 + 150.0 * gold)
			var side := way.orthogonal().normalized() * 16.0
			glow.draw_colored_polygon(PackedVector2Array([up, up + way + side, up + way - side]), Color(Art.GOLD, 0.16 * gold))
	var wide := 60.0 + 90.0 * gold
	glow.draw_texture_rect(soft, Rect2(up - Vector2(wide, wide), Vector2(wide, wide) * 2.0), false, Color(Art.GOLD, 0.7 * gold))


# ------------------------------------------------------------------- for the bot
func peril(at: Vector2) -> float:
	var d := wave.peril(at) + hook.peril(at)
	if iron_back and Feature.near_segment(at, iron_was, iron_was + aim * 110.0) < 14.0:
		d += 1.8
	if state == &"dash" and Feature.near_segment(at, global_position, global_position + aim * left) < FIST + 8.0:
		d += 1.8
	return d


func advice(p: Player) -> Dictionary:
	var here := p.global_position
	var iron := p.anchor
	var out := global_position.direction_to(here)
	match state:
		&"change":
			return {stand = global_position + out * 110.0, wait = true, plant = true, must = true}
		&"air", &"crouch":
			var there := wave.way_out() if wave.marked else global_position + out * 92.0
			return {stand = there if there != Vector2.INF else here, pull = 2.0, wait = true, must = true}
		&"prone":
			if wave.r >= 0.0 and here.distance_to(wave.at) > wave.r - 12.0 and wave.way_out() != Vector2.INF:  # stays in the lane until it has gone by
				return {stand = wave.way_out(), pull = 2.5, must = true}
		&"flex_wind":
			if here.distance_to(global_position) > FLEX_REACH + 12.0:
				return {wait = true, stand = here}
			return {at = global_position, stand = global_position + out * 92.0, plant = true, must = true}
		&"cast", &"aim":
			return _over_the_chain(here, iron)
		&"stroll", &"dent", &"start":
			return _round_the_back(here, iron)
	return {}


## Over his chain, let it land, and home again.
func _over_the_chain(here: Vector2, iron: Anchor) -> Dictionary:
	if not hook.hookable():
		return {stand = global_position + global_position.direction_to(here) * 96.0, wait = true, plant = false}
	var mid := hook.grip.lerp(hook.at, 0.5)
	var side := hook.grip.direction_to(hook.at).orthogonal()
	if side.dot(here - mid) < 0.0:
		side = -side
	if iron.state == Anchor.STUCK:
		var cut: bool = Geometry2D.segment_intersects_segment(here, iron.global_position, hook.grip, hook.at) != null
		return {stand = mid + side * 52.0, haul = cut, must = true}
	return {at = mid - side * 40.0, stand = mid + side * 52.0, pull = 1.6, wait = here.distance_to(mid) > 92.0, must = true}


## Past his shoulder, so that it lands behind him, and then through him.
func _round_the_back(here: Vector2, iron: Anchor) -> Dictionary:
	if iron.state == Anchor.STUCK and iron.global_position.distance_to(here) > 40.0:
		var lined := Feature.near_segment(global_position, iron.global_position, here) < radius + 2.0
		var good := iron.global_position.direction_to(here).dot(guard) > 0.25
		var spot := global_position + iron.global_position.direction_to(global_position) * 64.0
		return {stand = spot, pull = 2.0, wait = true, plant = not (lined and good), haul = lined and good, must = true}
	var over := here.direction_to(global_position)
	var side := over.orthogonal() * (1.0 if int(age * 0.5) % 2 else -1.0)
	return {at = global_position + side * 38.0 + over * 26.0, stand = global_position - over * 72.0, must = true}
