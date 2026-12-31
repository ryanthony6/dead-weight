class_name Shipworm
extends Boss
## The Wreck's first boss, and the floor is its food. It gnaws along under the planks, bursts up and leaves
## a hole. While its head is out, haul the anchor through it and the whole worm comes out like a cork.
## Later its tail comes up too, it goes for a chain left lying about, and it eats through the masts.

const FOOT := Vector2(0, -36)  ## the sheet's middle, seen from the middle of the hole
const BURST := 34.0
const HEAD_TIMES := 1.0  ## damage while only its head is out
const OPEN_TIMES := 2.3  ## and with all of it on the deck
const GRIP := [1, 2, 2]  ## good hauls it takes to pull it out, per phase
const FLOP := [4.5, 4.2, 3.8]
const PINNED := 4.6
const BLOW := 230.0  ## a mast across the back
const SOLID := 0.72  ## swing behind a haul that can pull it out
const SHAKE := 1.1  ## seconds the anchor may rest before the chain begins to shake
const FOUND := 2.0  ## and before it goes for it
const TAUT := 0.6  ## seconds it only holds the chain, before it pulls
const TUG := 210.0

enum { LOW, UP, LEAN, SPIT, PULL, BITE }  ## frames of shipworm.png

var plan: Array[StringName] = []
var move := &""
var goal := Vector2.ZERO
var hops := 0  ## bursts still to come in a chase
var fans := 0  ## mouthfuls of splinters left
var grip := 1  ## hauls it still holds out against
var gulp := 0.0  ## until the next one
var iron_time := 0.0  ## how long the anchor has been lying in the floor
var from := Vector2.ZERO
var way := 1.0
var holes: WormHoles
var masts: Masts
var mast: Masts.Mast
var tail: ShipwormTail
var out: Sprite2D  ## all of it, lying on the deck
var _crumb := 0.0


func ready_up() -> void:
	title = "the Shipworm"
	boss = true
	max_hp = 3000.0
	cuts = [0.64, 0.32]
	radius = 16.0
	weight = 900.0
	touch = false
	flying = true
	pearls = 18
	death_time = 3.0
	timer = 1.5
	hug_reach = 20.0
	hug_blast = 26.0
	collision_mask = 0
	set_sprite("shipworm", 6, FOOT)
	sprite.visible = false
	out = Art.sprite("shipworm_out", 3, true)
	out.offset = Vector2(0, -8)
	out.visible = false
	add_child(out)
	holes = WormHoles.install(world)
	masts = Masts.install(world, title)
	masts.landed.connect(_mast_landed)
	gone = true


func think(dt: float) -> void:
	timer -= dt
	velocity = Vector2.ZERO
	_mind_the_chain(dt)
	match state:
		&"start":  # nothing to see yet, only something chewing
			_gnaw(dt)
			if timer <= 0.0:
				world._hint(&"boss_cork", "While its head is out, throw past it and haul it out of the floor")
				_next()
		&"under":
			_gnaw(dt)
			global_position = global_position.move_toward(lead(0.2), [165.0, 190.0, 210.0][phase - 1] * dt)
			if timer <= 0.0:
				_come_up(lead(0.5), _tell())
		&"rise":
			_gnaw(dt)
			global_position = global_position.lerp(goal, 1.0 - exp(-7.0 * dt))
			if timer <= 0.0:
				_burst()
		&"up":
			_sway()
			if fans > 0:
				_mouthful(dt)
			elif timer <= 0.0:
				_dive()
		&"hop":  # only looks round, between two bursts of a chase
			sprite.frame = LOW
			if timer <= 0.0:
				_dive()
		&"dive":
			sprite.frame = LOW
			if timer <= 0.0:
				_submerge()
		&"popping":
			_fly_out()
		&"flop":
			_thrash(9.0)
			if timer <= 0.0:
				_wriggle_off()
		&"pinned":
			_thrash(4.0)
			if timer <= 0.0:
				_wriggle_off()
		&"off":  # back to the nearest hole, tail first
			_thrash(14.0)
			global_position = global_position.move_toward(goal, 150.0 * dt)
			if timer <= 0.0 or global_position.distance_to(goal) < 3.0:
				_submerge()
		&"chew_go":
			_gnaw(dt)
			global_position = global_position.move_toward(goal, 310.0 * dt)
			if timer <= 0.0 or global_position.distance_to(goal) < 4.0:
				masts.gnaw(mast)
				enter(&"chew", 0.9)
		&"chew":
			_gnaw(dt * 2.0)
			world.shake(1.0)
			world.fx.burst(mast.foot + Vector2(0, -10), Art.WOOD, 2, 120.0)
			if timer <= 0.0:
				masts.fell(mast)
				fans = 0
				enter(&"under", 0.35)
		&"nip":  # under the anchor
			_gnaw(dt)
			global_position = global_position.lerp(goal, 1.0 - exp(-9.0 * dt))
			if timer <= 0.0:
				_bite()
		&"tug":
			_pull(dt)


# ---------------------------------------------------------------- what comes next
func _next() -> void:
	attacking = true
	if plan.is_empty():
		_deal()
	move = plan.pop_front()
	_last = move
	fans = 0
	hops = 0
	match move:
		&"spit":
			fans = [2, 3, 3][phase - 1]
		&"chase":
			hops = [2, 3, 3][phase - 1]
		&"tail":
			fans = 3
			_both_ends()
			return
		&"mast":
			mast = masts.pick(world.player.global_position.y)
			if mast:
				world._hint(&"boss_mast", "The mast is coming down. Stand in its way, and the worm will come up there. Then run")
				goal = mast.foot + Vector2(mast.way * 14.0, 0)
				enter(&"chew_go", 2.2)
				return
			fans = 3
	enter(&"under", [0.5, 0.4, 0.32][phase - 1])


## A fresh round of moves, never the same one twice running, and nothing hard to begin with.
func _deal() -> void:
	match phase:
		1: plan.assign([&"sway", &"spit", &"chase", &"spit"])
		2: plan.assign([&"sway", &"spit", &"tail", &"chase", &"tail"])
		3: plan.assign([&"mast", &"spit", &"tail", &"chase", &"mast"])
	plan.shuffle()
	while not _well_dealt():
		plan.shuffle()


func _well_dealt() -> bool:
	if _last == &"" and plan[0] == &"chase":
		return false
	var before := _last
	for m in plan:
		if m == before:
			return false
		before = m
	return true


# -------------------------------------------------------------- under the planks
func _tell() -> float:
	return [0.9, 0.81, 0.74][phase - 1]


## Dust and cracks over its back, so it can be followed.
func _gnaw(dt: float) -> void:
	_crumb -= dt
	if _crumb > 0.0:
		return
	_crumb = 0.09
	var at := global_position + Vector2(randf_range(-8, 8), randf_range(-6, 6))
	world.fx.burst(at, Art.WOOD, 3, 55.0)
	world.fx.decal(at, Color(Art.INK, 0.5))
	if randf() < 0.16:
		Sfx.play(&"gnaw", 0.08, -4.0)
		world.shake(0.8)


func _come_up(near: Vector2, seconds: float) -> void:
	goal = holes.nearest(near)
	enter(&"rise", seconds)
	warning = world.fx.warn_circle(goal, BURST, seconds)
	Sfx.play(&"creak", 0.05, 0.0, 1.2)


func _burst() -> void:
	global_position = goal
	gone = false
	world.shake(4.0)
	Sfx.play(&"burst", 0.05, 0.0, 0.7)
	world.hurt_player_circle(goal, BURST - 2.0, title)
	holes.dig(goal)
	_off_the_hole()
	squash(-0.35)
	if hops > 0:
		hops -= 1
		enter(&"hop", 0.32)
		return
	world.bullets.ring(&"spine", goal, [6, 7, 8][phase - 1], 100.0, randf() * TAU, {source = title, life = 2.8})  # room for a diver between any two
	gulp = 0.5
	grip = GRIP[phase - 1]
	enter(&"up", [2.7, 2.4, 2.2][phase - 1])


## Whoever stood on it is thrown clear, not dropped in.
func _off_the_hole() -> void:
	var p := world.player
	if p.state in [Player.NORMAL, Player.ROLL] and world.room.pit_at(p.global_position):
		var side := goal.direction_to(p.global_position) if p.global_position.distance_to(goal) > 1.0 else Vector2.DOWN
		p.global_position = world.room.nearest_fit(goal + side * 26.0, 6.0)
		p.velocity = side * 170.0


func _dive() -> void:
	attacking = false
	enter(&"dive", 0.3)
	squash(0.3)
	Sfx.play(&"dig", 0.05, -3.0, 1.2)


func _submerge() -> void:
	gone = true
	world.fx.burst(global_position, Art.WOOD, 10, 90.0)
	if hops > 0:
		enter(&"under", 0.3)
	else:
		_next()


# ------------------------------------------------------------------ head out
func _sway() -> void:
	var d := to_player()
	face(d)
	sprite.frame = LEAN if absf(d.x) > 14.0 else UP
	sprite.offset.x = FOOT.x + sin(age * 5.0) * 1.5


func _mouthful(dt: float) -> void:
	timer = maxf(timer, 0.5)
	gulp -= dt
	if gulp < 0.45:
		sprite.frame = SPIT
	if gulp > 0.0:
		return
	gulp = [0.8, 0.66, 0.62][phase - 1]
	fans -= 1
	if fans == 0:  # a look round before it goes
		timer = [1.5, 1.3, 1.1][phase - 1]
	var at := global_position + Vector2(10.0 * facing.x, -6.0)
	var n: int = [5, 7, 7][phase - 1]
	var aim := at.direction_to(world.player.global_position)
	for i in n:
		world.bullets.fire(&"spine", at, aim.rotated((i - (n - 1) / 2.0) * 0.28) * 122.0, {source = title, life = 3.0})
	squash(0.16)
	Sfx.play(&"spine", 0.05, 2.0, 0.8)
	world.fx.burst(at, Art.WOOD, 8, 110.0, {dir = aim, spread = 0.9})


# ------------------------------------------------------------------- the cork
## Out it comes, toward whoever is hauling.
func _cork() -> void:
	_drop_tail()
	fans = 0
	hops = 0
	attacking = false
	from = global_position
	var toward := to_player()
	way = signf(toward.x) if toward.x else 1.0
	goal = from
	for far: float in [58.0, 50.0, 42.0, 34.0]:  # on sound floor, and not on top of the diver
		var at := from + toward.normalized() * minf(far, maxf(toward.length() - 26.0, 34.0))
		if world.room.fits(at, 12.0):
			goal = at
			break
	enter(&"popping", 0.34)
	sprite.frame = PULL
	world.hitstop(0.12)
	world.shake(6.0)
	world.charge(0.05)
	Sfx.play(&"cork", 0.0, 3.0, 0.7)
	world.fx.ring(from, 46.0, Art.GOLD, 0.3, 4.0)
	world.fx.burst(from, Art.WOOD, 24, 210.0, {size = 3.0})
	world.fx.text(from + Vector2(0, -66), "OUT IT COMES", Art.GOLD, 20, 1.1)


func _fly_out() -> void:
	var k := clampf(1.0 - timer / 0.34, 0.0, 1.0)
	if k > 0.3:
		_lie_down(true)
		out.position.y = -30.0 * sin((k - 0.3) / 0.7 * PI)
		out.rotation = (1.0 - k) * -0.9 * way
	global_position = from.lerp(goal, k)
	if timer > 0.0:
		return
	out.position.y = 0.0
	out.rotation = 0.0
	enter(&"flop", FLOP[phase - 1] * STUN)
	world.shake(4.0)
	Sfx.play(&"smack", 0.0, 0.0, 0.8)
	world.fx.burst(global_position, Art.CREAM, 16, 140.0)


func _lie_down(on: bool) -> void:
	out.visible = on
	sprite.visible = not on
	out.scale.x = way
	radius = 24.0 if on else 16.0


func _thrash(pace: float) -> void:
	out.frame = int(age * pace) % 2
	if randf() < 0.15:
		world.fx.burst(global_position + Vector2(randf_range(-40, 40), 4), Art.CREAM, 1, 50.0)


func _wriggle_off() -> void:
	goal = holes.nearest(global_position)
	enter(&"off", 0.6)
	Sfx.play(&"dig", 0.05, -2.0, 1.4)


# ------------------------------------------------------------------- both ends
## The tail near the diver, the head well away from them.
func _both_ends() -> void:
	var p := world.player.global_position
	var at := holes.nearest(p + Vector2.from_angle(randf() * TAU) * 54.0)
	var r := world.room.rect.grow(-34.0)
	var far := Vector2(r.position.x if p.x > r.get_center().x else r.end.x, clampf(p.y + randf_range(-70, 70), r.position.y, r.end.y))
	far = p + p.direction_to(far) * minf(p.distance_to(far), 175.0)
	world.fx.warn_circle(at, 24.0, 0.9)
	Sfx.play(&"creak", 0.05, 0.0, 1.4)
	world.later(0.9, _tail_out.bind(at, phase))
	global_position = p.lerp(far, 0.6)
	_come_up(far, 1.1)
	world._hint(&"boss_tail", "Hit its tail and the head comes to you")


func _tail_out(at: Vector2, in_phase: int) -> void:
	if dying >= 0.0 or phase != in_phase or move != &"tail" or state not in [&"rise", &"up"]:
		return
	holes.dig(at)
	var p := world.player
	if p.state in [Player.NORMAL, Player.ROLL] and world.room.pit_at(p.global_position):
		p.global_position = world.room.nearest_fit(p.global_position, 6.0)
	tail = world.spawn(&"shipworm_tail", at, {no_drop = true, instant = true})
	tail.begin(self, phase)
	world.shake(2.5)


func _drop_tail() -> void:
	if is_instance_valid(tail):
		tail.leave()
	tail = null


## Down goes the far end, and up comes the head where it can be got at, with nothing in its mouth.
func tail_struck() -> void:
	tail = null
	if dying >= 0.0 or state not in [&"rise", &"up", &"dive", &"under"]:
		return
	world.fx.cancel(warning)
	world.fx.text(world.player.global_position + Vector2(0, -30), "It felt that", Art.GOLD, 10, 1.0)
	Sfx.play(&"roar", 0.0, -4.0, 1.7)
	fans = 0
	hops = 0
	move = &"sway"
	gone = true
	var p := world.player.global_position
	var near := p + p.direction_to(world.room.rect.get_center()) * 70.0
	global_position = near
	_come_up(near, 0.75)


# ------------------------------------------------------------------- the chain
## From the second phase on it feels an anchor that is left lying, and comes for it.
func _mind_the_chain(dt: float) -> void:
	var iron := world.player.anchor
	if phase < 2 or iron.state != Anchor.STUCK or state == &"tug":
		iron_time = 0.0
		return
	var was := iron_time
	iron_time += dt
	if iron_time > SHAKE:
		if was <= SHAKE:
			world._hint(&"boss_bite", "Don't leave the anchor lying. If it bites the chain, haul, or roll free")
			Sfx.play(&"creak", 0.0, 0.0, 1.8)
		if randf() < dt * 40.0:
			world.fx.burst(iron.global_position.lerp(world.player.global_position, randf()), Art.SILVER, 1, 60.0)
			world.shake(0.8)
	if iron_time > FOUND and state in [&"under", &"up"] and not is_instance_valid(tail) and masts.falling() == null:
		iron_time = 0.0
		goal = world.room.nearest_fit(iron.global_position, 10.0)
		if goal.distance_to(iron.global_position) > 20.0:  # in a hole, or in the wall: it can't get its teeth round that
			return
		gone = true
		if global_position.distance_to(goal) > 90.0:
			global_position = goal + goal.direction_to(global_position) * 90.0
		enter(&"nip", 0.5)
		warning = world.fx.warn_circle(goal, 20.0, 0.5)


func _bite() -> void:
	gone = false
	global_position = goal
	fans = 0
	hops = 0
	squash(-0.3)
	world.shake(3.0)
	world.fx.burst(goal, Art.WOOD, 18, 160.0)
	Sfx.play(&"bite", 0.0, 0.0, 0.7)
	var iron := world.player.anchor
	if iron.state == Anchor.STUCK and iron.global_position.distance_to(goal) < 26.0:
		enter(&"tug", 2.4)
		world.fx.text(world.player.global_position + Vector2(0, -28), "Haul!", Art.GOLD, 10, 1.1)
	else:
		enter(&"up", 1.4)


func _pull(dt: float) -> void:
	var p := world.player
	var d := -to_player()
	face(-d)
	sprite.frame = BITE
	sprite.offset.x = sin(age * 40.0)
	var brink := world.room.pit_at(p.global_position + d.normalized() * 12.0)  # it never drags anyone into a hole
	if p.state == Player.ROLL or p.anchor.state != Anchor.STUCK or brink or timer <= 0.0:  # a full haul has pulled it out by now
		_give_back()
		enter(&"up", 1.2)
	elif timer < 2.4 - TAUT and d.length() < radius + 14.0:
		Sfx.play(&"jaws", 0.0, -6.0, 1.3)
		world.hurt_player_circle(p.global_position, 4.0, title)
		_give_back()
		enter(&"up", 0.6)
	else:
		p.snared = true
		p.shove += d.normalized() * (TUG if timer < 2.4 - TAUT else 20.0)
		if randf() < dt * 30.0:
			world.fx.burst(global_position.lerp(p.global_position, randf()), Art.SILVER, 1, 50.0)


func _give_back() -> void:
	if state == &"tug" and world.player.anchor.state == Anchor.STUCK:
		world.player.anchor.haul()
		world.player.anchor._hit[self] = true  # let go of, not hit with


# ------------------------------------------------------------------- the masts
func _mast_landed(m: Masts.Mast) -> void:
	if dying >= 0.0 or gone or state == &"popping":
		return
	if Feature.near_segment(global_position, m.foot, masts.tip(m)) > Masts.HALF + radius - 4.0:
		return
	_give_back()
	fans = 0
	way = -m.way
	attacking = false
	enter(&"pinned", PINNED * STUN)
	_lie_down(true)
	out.position.y = 0.0
	out.rotation = 0.0
	world.hitstop(0.16)
	world.fx.ring(global_position, 70.0, Art.GOLD, 0.4, 5.0)
	world.fx.text(global_position + Vector2(0, -54), "PINNED", Art.GOLD, 20, 1.2)
	hurt(Hit.new(&"wall", BLOW / OPEN_TIMES, Vector2.ZERO, 0.0, global_position))


# ---------------------------------------------------------------------- moments
func hurt(hit: Hit) -> bool:
	if gone or dying >= 0.0:
		return false
	hit.damage *= OPEN_TIMES if out.visible else HEAD_TIMES
	var pulled: bool = hit.kind == &"haul" and world.player.anchor.swing >= SOLID and state in [&"up", &"tug"]
	var was := phase
	if not super(hit):
		return false
	if pulled and dying < 0.0 and phase == was:
		grip -= 1
		if grip <= 0 or state == &"tug":
			_cork()
		else:
			world.fx.text(global_position + Vector2(0, -60), "It slips", Art.MINT, 10, 0.8)
			squash(-0.3)
			timer = maxf(timer, 0.9)
	return true


func on_phase(n: int) -> void:
	plan.clear()
	_give_back()
	_drop_tail()
	masts.call_off()
	holes.board_all()
	world.bullets.clear()
	world.fx.cancel(warning)
	fans = 0
	hops = 0
	iron_time = 0.0
	world.shake(4.0)
	world.fx.ring(global_position, 100.0, Art.CREAM, 0.5, 4.0)
	Sfx.play(&"roar", 0.0, 0.0, 1.5 - 0.12 * n)
	if state in [&"flop", &"pinned", &"off", &"popping"]:
		out.position.y = 0.0
		out.rotation = 0.0
		if state == &"popping":
			enter(&"flop", FLOP[n - 1] * STUN)
	else:
		_dive()


func can_shrug() -> bool:
	return state == &"up"


func die(hit: Hit) -> void:
	if dying >= 0.0:
		return
	_give_back()
	_drop_tail()
	masts.call_off()
	holes.board_all()
	fans = 0
	super(hit)
	global_position = world.room.nearest_fit(global_position, 14.0)
	_lie_down(true)
	out.position = Vector2.ZERO
	out.rotation = 0.0


## Thrashes about on the boards it hasn't eaten, slower and slower, and then the bit stops turning.
func go_down(dt: float) -> void:
	var k := dying / death_time
	if k < 0.62:
		out.frame = int(age * lerpf(16.0, 3.0, k / 0.62)) % 2
		out.position.y = -absf(sin(age * 9.0)) * 9.0 * (1.0 - k / 0.62)
		if randf() < dt * 16.0:
			world.fx.burst(global_position + Vector2(randf_range(-46, 46), 4), Art.WOOD, 5, 130.0)
			world.shake(2.5)
			Sfx.play(&"smack", 0.2, -8.0)
	else:
		out.frame = 2
		out.position.y = 0.0
		if randf() < dt * 30.0:
			world.fx.bubbles(global_position + Vector2(randf_range(-44, 44), -8), 2)
		out.modulate.a = 1.0 - smoothstep(0.86, 1.0, k)


func on_death() -> void:
	holes.board_all()


func _make_room() -> void:
	if not gone:
		super()


func _move(_motion: Vector2) -> void:
	pass


# --------------------------------------------------------------------- drawing
func _paint() -> void:
	super()
	var lying := state in [&"popping", &"flop", &"pinned", &"off"] or dying >= 0.0
	if not lying and out.visible:
		_lie_down(false)
	sprite.visible = not gone and not out.visible
	if gone and dying < 0.0:
		out.visible = false
	var m: ShaderMaterial = sprite.material
	for k: String in ["flash", "tint"]:
		(out.material as ShaderMaterial).set_shader_parameter(k, m.get_shader_parameter(k))
	queue_redraw()


func _draw() -> void:
	if out.visible:
		draw_set_transform(Vector2(0, 8), 0.0, Vector2(1.0, 0.25))
		draw_circle(Vector2.ZERO, 52.0, Color(Art.INK, 0.45))


# ------------------------------------------------------------------- for the bot
func peril(at: Vector2) -> float:
	var d := masts.peril(at)
	if is_instance_valid(tail) and tail.winding and tail.reaches(at, 9.0):
		d += 1.8
	return d


func advice(p: Player) -> Dictionary:
	var here := p.global_position
	if state == &"tug":
		return {haul = timer < 2.1, stand = here, wait = true, must = true}
	if is_instance_valid(tail):
		return {at = tail.global_position, stand = tail.global_position + tail.global_position.direction_to(here) * 88.0, must = true}
	var m := masts.falling()
	if m == null and state in [&"chew_go", &"chew"]:
		m = mast
	if m and state in [&"chew_go", &"chew", &"under"]:  # it comes up under whoever stands here
		var x := clampf(here.x, minf(m.foot.x + m.way * 60.0, m.foot.x + m.way * 220.0), maxf(m.foot.x + m.way * 60.0, m.foot.x + m.way * 220.0))
		return {stand = Vector2(x, m.foot.y), pull = 2.5, wait = true, must = true}
	if gone:
		return {wait = true, stand = here, pull = 0.3}
	return {}
