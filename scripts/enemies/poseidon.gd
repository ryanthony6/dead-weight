class_name Poseidon
extends Boss
## The end of the road through Atlantis. With the trident in his hands he turns most blows aside, so it has to be
## taken from him: when he has thrown it, hook it and win the tug of war. The diver's whale is his from the start;
## a full meter calls her back, and she comes up under him. In the end he is run through with his own trident.

const GUARD := 0.25  ## what gets through while he has the trident up
const BUSY := 0.4  ## while he swings it
const BARE := 0.6  ## while it is out of his hands
const OPEN_TIMES := 1.3  ## while he is on his knees
const TOUGH := [0.6, 0.7, 0.8]  ## and what is left of that, per phase
const WHALE_BLOW := 0.03  ## share of his full health the diver's own whale takes
const HERS := 18.0  ## seconds she stays with the diver once called back
const REACH := 118.0  ## of a thrust, from his middle
const WHIRL := 80.0  ## of the sweep
const FEET := 18.0  ## his feet are this far below the middle of him
const FEET_TALL := 22.0
const LAST_WAIT := 6.5  ## in the last moment: how long the trident stands there before he calls it back

enum { WALK, WIND = 4, THRUST, HURL, BECKON, RAISE, STRAIN = 10, KNEEL, SIT, PIERCED = 14 }  ## frames of poseidon.png

## Where the hand with the trident is, from his feet, facing right. Printed by make_tide.py.
const HANDS := {WALK: Vector2(-25, -48), WIND: Vector2(-34, -62), THRUST: Vector2(35, -59), HURL: Vector2(-21, -99), BECKON: Vector2(38, -67),
	RAISE: Vector2(-34, -94), STRAIN: Vector2(31, -54), KNEEL: Vector2(28, -8), SIT: Vector2(-24, -42), PIERCED: Vector2(-33, -40)}

var plan: Array = []  ## [seconds to wait, move]
var cycle := 0
var wait := 0.0
var aim := Vector2.DOWN  ## of the blow being struck
var blows := 0  ## thrusts still to come
var scene := -1.0  ## time into a phase change, -1 outside one
var armed := true
var pose := SIT
var hers := 0.0  ## seconds until he takes the whale again
var last := false  ## beaten: only his own trident can finish it
var spear: KingTrident  ## while it is out of his hands
var sea: KingsSea
var whale: HisWhale
var flood: KingsFlood
var wave: TidalWave
var pools: Whirlpools
var throne: Sprite2D
var held: Sprite2D  ## the trident while he has it
var cord := Node2D.new()  ## the rope of water between his hand and it
var _whirl := 0.0
var _struck := false
var _whale_blow := false  ## the next whale is hers, and it counts
var _pierced := false
var _harry := 0.0
var _clink := 0.0
var _done := {}


func ready_up() -> void:
	title = "Poseidon"
	boss = true
	max_hp = 15000.0
	cuts = [0.65, 0.3]
	hardens = false
	radius = 23.0
	weight = 9000.0
	speed = 46.0
	touch = false
	flying = true
	pearls = 60
	gasps = false
	death_time = 5.7
	collision_mask = 0
	gone = true
	set_sprite("poseidon", 15, Vector2.ZERO)
	held = Art.sprite("poseidon_trident", 1, true)
	add_child(held)
	throne = Art.sprite("throne", 1)
	throne.position = Vector2(middle(), world.room.rect.position.y)
	world.fx.decal_layer.add_child(throne)
	cord.material = Art.unlit()
	cord.draw.connect(_draw_cord)
	add_child(cord)
	position = Vector2(middle(), world.room.rect.position.y + 38.0 - FEET)
	pools = Whirlpools.install(world, self)
	wave = TidalWave.install(world, self)
	flood = KingsFlood.install(world, [wave, pools])
	_sit_down.call_deferred()


## He is there from the first moment; nothing has to boil up out of the floor.
func _sit_down() -> void:
	(get_meta("spot") as Node2D).visible = false
	visible = true
	_paint()


func middle() -> float:
	return world.room.rect.get_center().x


func tall() -> bool:
	return phase == 3


func feet() -> Vector2:
	return global_position + Vector2(0, FEET_TALL if tall() else FEET)


## Nothing lands on him while he rises, changes the hall, or dies.
func changing() -> bool:
	return scene >= 0.0 or dying >= 0.0


func finished() -> bool:
	return _pierced


func tempo() -> float:
	return [1.12, 1.28, 1.46][phase - 1] + (0.1 if hp < max_hp * 0.12 else 0.0)


func tug_pace() -> float:
	return [1.0, 1.08, 1.16][phase - 1]


# ------------------------------------------------------------------- the fight
func think(dt: float) -> void:
	velocity = Vector2.ZERO
	timer -= dt
	if state == &"start":
		_arrive()
	if scene >= 0.0:
		scene += dt
		[_rise, _call_the_sea, _flood_the_hall][phase - 1].call()
		return
	if last:
		_last_moment(dt)
		return
	hers -= dt
	_keep_at_it(dt)
	match state:
		&"stalk": _stalk(dt)
		&"wind": _wind()
		&"thrust": _thrust()
		&"sweep": _sweep(dt)
		&"whirl": _spin_round(dt)
		&"hurl": _hurl()
		&"away": _bare_handed(dt)
		&"tug": _tug()
		&"home": pose = BECKON
		&"call": _call()
		&"caught": pose = KNEEL if not armed else WALK
		&"open": _on_his_knees()


func _arrive() -> void:
	sea = KingsSea.new()
	sea.setup(world, title)
	world.fx.get_parent().add_child(sea)
	whale = HisWhale.new()
	whale.setup(world, self)
	world.fx.get_parent().add_child(whale)
	enter(&"stalk", 0.0)
	scene = 0.0
	_done.clear()


func _once(what: StringName, when: float, clock: float) -> bool:
	if clock < when or _done.has(what):
		return false
	_done[what] = true
	return true


## The first thing he does, still sitting, is take the whale. Then he gets up.
func _rise() -> void:
	pose = SIT if scene < 2.5 else RAISE
	if _once(&"take", 0.3, scene):
		whale.take()
	if _once(&"up", 2.5, scene):
		Sfx.play(&"poseidon_roar")
		Sfx.intensity(true)
		world.shake(6.0)
		world.fx.ring(global_position, 150.0, Art.FOAM, 0.6, 5.0)
		squash(0.12)
	if scene > 2.5:
		global_position.y = move_toward(global_position.y, world.room.rect.position.y + 78.0, 1.1)
	if scene > 3.7:
		_end_scene([[0.9, &"thrust"], [1.5, &"sweep"], [1.4, &"hurl"]])
		world._hint(&"outranked", "The whale is his now. Land hits to fill her meter, then {special} calls her back")


func _end_scene(first: Array) -> void:
	scene = -1.0
	_done.clear()
	gone = false
	cycle = 0
	plan = first
	wait = plan[0][0]
	enter(&"stalk", 0.0)


# -------------------------------------------------------------- between the blows
## Walks round the diver at a spear's length and waits for the next move.
func _stalk(dt: float) -> void:
	pose = WALK
	face(to_player())
	var d := to_player()
	var want := 92.0
	var step := Vector2.ZERO
	if d.length() > want + 14.0:
		step = d.normalized()
	elif d.length() < want - 22.0:
		step = -d.normalized() * 0.7
	step += d.normalized().orthogonal() * 0.35 * sin(age * 0.7)
	velocity = step.limit_length() * speed * tempo()
	wait -= dt
	if wait > 0.0 or wave.busy():
		return
	if not whale.his and hers <= 0.0 and whale._taken < 0.0:
		_begin_call(&"claim")
		return
	if plan.is_empty():
		cycle += 1
		_new_set()
		wait = plan[0][0] / tempo()
		return
	var move: StringName = plan.pop_front()[1]
	_go(move)
	wait = (plan[0][0] if not plan.is_empty() else 0.4) / tempo()


func _new_set() -> void:
	var sets := []
	match phase:
		1: sets = [
			[[0.5, &"thrust"], [0.7, &"sweep"], [0.8, &"hurl"]],
			[[0.5, &"sweep"], [0.7, &"thrust"], [0.6, &"thrust"], [0.8, &"hurl"]],
			[[0.4, &"thrust"], [0.7, &"hurl"], [0.7, &"sweep"], [0.6, &"thrust"]],
		]
		2: sets = [
			[[0.4, &"sharks"], [1.7, &"thrust"], [0.5, &"whale"], [1.0, &"sweep"], [0.7, &"hurl"]],
			[[0.4, &"fish"], [1.1, &"sweep"], [0.6, &"sharks"], [2.0, &"hurl"], [0.6, &"whale"], [1.0, &"thrust"]],
			[[0.4, &"whale"], [0.9, &"thrust"], [0.7, &"fish"], [1.4, &"hurl"], [0.5, &"sharks"], [1.9, &"sweep"]],
		]
		3: sets = [
			[[0.3, &"turn"], [0.6, &"thrust"], [0.5, &"wave"], [3.0, &"whale"], [0.9, &"sweep"], [0.6, &"hurl"]],
			[[0.3, &"pool"], [0.7, &"fish"], [1.0, &"thrust"], [0.6, &"turn"], [0.6, &"sharks"], [1.7, &"hurl"], [0.5, &"whale"]],
			[[0.3, &"cross"], [2.6, &"sweep"], [0.5, &"turn"], [0.6, &"wave"], [3.0, &"thrust"], [0.5, &"hurl"], [0.6, &"pool"]],
		]
	plan = sets[(cycle - 1) % sets.size()].duplicate()


func _go(move: StringName) -> void:
	match move:
		&"thrust":
			blows = [2, 3, 4][phase - 1]
			_next_thrust()
		&"sweep":
			enter(&"sweep", 1.05 / tempo())
			_struck = false
			warning = world.fx.warn_circle(global_position, WHIRL, timer)
			Sfx.play(&"bowl_ring", 0.0, -8.0, 1.6)
		&"hurl":
			_take_aim()
		&"turn":
			flood.turn()
		&"whale":
			whale.hunt([0, 2, 3][phase - 1], 1.5 / tempo())
			if whale.his:
				world._hint(&"his_whale", "Red water is where he sends her. Win her back and she comes up under him")
		_:
			_begin_call(move)


## From the second phase on the sea does something of its own every few seconds, whatever he is busy with.
## It leaves the diver alone while he lies open: that was earned.
func _keep_at_it(dt: float) -> void:
	if phase == 1 or state in [&"open", &"caught"] or wave.busy():
		return
	_harry -= dt
	if _harry > 0.0:
		return
	_harry = [0.0, 5.2, 4.2][phase - 1] * randf_range(0.85, 1.15)
	var busy := sea.busy() or whale.busy()
	if state == &"tug" or busy or randf() < 0.55:
		sea.swordfish(global_position + Vector2(0, -10), phase if state != &"tug" else 1, 0.4, tempo())
	elif whale.his and randf() < 0.5:
		whale.hunt(1, 1.0)
	else:
		sea.sharks(3, phase == 3 and randf() < 0.5, tempo())


## Water thrown off the trident.
func _spray(at: Vector2, count: int, speed_of: float) -> void:
	world.bullets.ring(&"wave", at, count, speed_of, randf() * TAU, {source = title, life = 4.0})


# ------------------------------------------------------------------------ the trident
func _next_thrust() -> void:
	blows -= 1
	enter(&"wind", (0.72 if blows == [1, 2, 3][phase - 1] else 0.5) / tempo())
	aim = global_position.direction_to(lead(0.12))
	face(aim)
	warning = world.fx.warn_line(global_position + aim * 14.0, global_position + aim * REACH, 26.0, timer)


func _wind() -> void:
	pose = WIND
	if timer <= 0.0:
		enter(&"thrust", 0.24)
		_struck = false
		Sfx.play(&"spear_thrust", 0.05, 0.0, 0.85)


func _thrust() -> void:
	pose = THRUST
	if not _struck:
		_struck = true
		world.shake(1.6)
		world.fx.streak(global_position + aim * 20.0, global_position + aim * REACH, Art.FOAM, 0.2, 20.0)
		world.fx.burst(global_position + aim * REACH, Art.FOAM, 8, 120.0, {dir = aim, spread = 1.2})
		world.hurt_player_segment(global_position + aim * 14.0, global_position + aim * (REACH - 8.0), 11.0, title)
		if blows == 0 or phase == 3:  # the water goes on where the trident stops
			var n := 3 if phase < 3 else 5
			for i in n:
				var way := aim.rotated((i - (n - 1) / 2.0) * 0.26)
				world.bullets.fire(&"wave", global_position + way * (REACH - 20.0), way * 150.0, {source = title, life = 2.6})
	velocity = aim * 95.0
	if timer <= 0.0:
		if blows > 0:
			_next_thrust()
		else:
			enter(&"stalk", 0.0)


## He strides at the diver while he winds up, and plants his feet for the last moment of it.
func _sweep(_dt: float) -> void:
	pose = WIND
	if timer > 0.36 and to_player().length() > 34.0:
		velocity = to_player().normalized() * 128.0
		face(to_player())
	warning.a = global_position
	if timer <= 0.0:
		enter(&"whirl", 0.34)
		_whirl = 0.0
		Sfx.play(&"heave", 0.0, 2.0, 0.6)


## Once round, at arm's length. From the second phase on the water it drags along flies off.
func _spin_round(dt: float) -> void:
	pose = THRUST
	_whirl += dt / 0.34
	if not _struck:
		_struck = true
		world.shake(3.5)
		world.fx.ring(global_position, WHIRL, Art.FOAM, 0.3, 6.0)
		world.hurt_player_circle(global_position, WHIRL - 4.0, title)
		_spray(global_position, [8, 11, 14][phase - 1], 92.0)
	if timer <= 0.0:
		enter(&"stalk", 0.0)


func _take_aim() -> void:
	enter(&"hurl", (1.0 if not last else 1.25) / tempo())
	var p := world.player.global_position
	aim = global_position.direction_to(p)
	face(aim)
	var at := _landing(aim, global_position.distance_to(p) + 46.0)
	set_meta("target", at)
	warning = world.fx.warn_line(global_position + aim * 10.0, at, 20.0, timer)


## Sound floor along that line, as near to `far` as there is any.
func _landing(way: Vector2, far: float) -> Vector2:
	var best := global_position + way * 70.0
	var off := INF
	for i in range(14, 60):
		var at := global_position + way * i * 8.0
		if world.room.rect.grow(-16.0).has_point(at) and world.room.fits(at, 12.0) and absf(i * 8.0 - far) < off:
			off = absf(i * 8.0 - far)
			best = at
	return world.room.nearest_fit(best, 12.0)


func _hurl() -> void:
	pose = HURL
	if timer > 0.0:
		return
	armed = false
	spear = KingTrident.new()
	spear.launch(self, global_position + aim * 24.0, get_meta("target"), 4 if last else 3)
	enter(&"away", 3.6 / tempo())
	squash(0.1)
	world._hint(&"trident", "Hook the trident before he has it back", true)


## The trident has come down.
func landed(at: Vector2) -> void:
	_spray(at, [8, 10, 12][phase - 1] if not last else 6, 84.0)


## Nothing in his hands. He goes to fetch it, and calls it when that takes too long.
func _bare_handed(_dt: float) -> void:
	if _lost_it():
		return
	pose = WALK
	if spear.tugging():
		_start_tug()
		return
	if not spear.in_floor():
		return
	face(spear.position - global_position)
	var to := spear.position - global_position
	velocity = to.normalized() * speed * 0.8 * tempo()
	if to.length() < 34.0 or timer <= 0.0:
		enter(&"home", 3.0)
		spear.call_home(0.5 if to.length() < 34.0 else KingTrident.HOME_TELL / tempo())


## The trident can't get lost, but if it ever did he must not stand there for good.
func _lost_it() -> bool:
	if is_instance_valid(spear) and not spear.gone:
		return false
	caught_it()
	return true


func _start_tug() -> void:
	enter(&"tug", 9.0)
	Sfx.play(&"whale_ready", 0.0, -8.0, 0.6)
	world._hint(&"tug", "He heaves, then he draws breath. Haul when it turns gold", true)


func _tug() -> void:
	if _lost_it():
		return
	pose = STRAIN if spear.heaving else BECKON
	face(spear.position - global_position)
	if not spear.tugging():
		if spear.in_floor():
			enter(&"away", 1.2)
		return
	if spear.lost():
		world.fx.text(global_position + Vector2(0, -70), "He has it", Art.CORAL, 10, 1.0)
		spear.vanish()
		caught_it()
		_go(&"sweep")


## Torn out of his reach, and he goes down with it.
func torn_away() -> void:
	if dying >= 0.0:
		return
	world.hitstop(0.14)
	world.shake(6.0)
	world.charge(0.08)
	if last:
		_run_through()
		return
	spear.fly_loose()
	world.fx.text(global_position + Vector2(0, -60), "Torn loose", Art.GOLD, 20, 1.1)
	sea.clear()
	world.bullets.clear()
	_fall_open([3.6, 3.3, 3.0][phase - 1])


func _fall_open(seconds: float) -> void:
	world.fx.cancel(warning)
	enter(&"open", seconds)
	squash(0.25)
	Sfx.play(&"boss_slam", 0.0, -2.0, 0.9)
	world.fx.burst(feet(), Art.FOAM, 26, 180.0)


func _on_his_knees() -> void:
	pose = KNEEL
	if timer > 0.0:
		return
	if armed:
		enter(&"stalk", 0.0)
	else:
		enter(&"home", 3.0)
		if is_instance_valid(spear) and not spear.gone:
			spear.call_home()
		else:
			caught_it()


## Where it comes back to.
func grip() -> Vector2:
	return global_position + Vector2(0, 6)


func caught_it() -> void:
	spear = null
	armed = true
	if _pierced:
		world.hitstop(0.3)
		world.fx.disc(global_position, 60.0, Color.WHITE, 0.25)
		world.fx.burst(global_position, Art.GOLD, 40, 260.0)
		die(Hit.new(&"haul", 1.0, global_position.direction_to(world.player.global_position)))
		return
	Sfx.play(&"catch", 0.0, 0.0, 0.7)
	world.fx.ring(global_position, 40.0, Art.CORAL, 0.25, 3.0)
	if dying < 0.0:
		if state in [&"away", &"home", &"tug"]:
			enter(&"stalk", 0.0)
		wait = maxf(wait, 0.6)


# -------------------------------------------------------------------- calling the sea
func _begin_call(what: StringName) -> void:
	enter(&"call", 0.7 / tempo())
	set_meta("call", what)
	if what == &"claim":
		timer = 1.0
		whale.take()


func _call() -> void:
	pose = RAISE
	if timer > 0.0:
		return
	enter(&"stalk", 0.0)
	var what: StringName = get_meta("call")
	match what:
		&"sharks":
			sea.sharks(2 if phase == 2 else 2, false, tempo())
		&"cross":  # one way, and then across it
			sea.sharks(3, false, tempo())
			world.later(1.5, func() -> void:
				if not changing() and not last:
					sea.sharks(4, true, tempo()))
		&"fish":
			sea.swordfish(global_position + Vector2(0, -10), [0, 5, 7][phase - 1], 0.32, tempo())
		&"wave":
			wave.rise()
			world._hint(&"boss_wave", "Plant the anchor in the floor and hold on")
		&"pool":
			_open_pool()
			world._hint(&"boss_pool", "Throw into a whirlpool to cork it")


func _open_pool() -> void:
	var p := world.player.global_position
	for tries in 40:
		var at := p + Vector2.from_angle(randf() * TAU) * randf_range(62.0, 130.0)
		if world.room.rect.grow(-30.0).has_point(at) and world.room.fits(at, 26.0) and at.distance_to(global_position) > 40.0:
			pools.open(at, 8.0)
			Sfx.play(&"whirlpool", 0.05)
			return


## Whoever stood fast sends the wave home, and it takes his legs away.
func backwash() -> void:
	if changing() or last or state in [&"tug", &"open"]:
		return
	world.fx.text(global_position + Vector2(0, -60), "Backwash", Art.GOLD, 10, 1.0)
	_spout(0.006, 1.5)


## A corked whirlpool bursts out under his feet.
func spout() -> void:
	if changing() or last:
		return
	_spout(0.012, 2.2)


func _spout(cost: float, seconds: float) -> void:
	Sfx.play(&"spout")
	world.shake(5.0)
	world.fx.ring(global_position, 60.0, Art.MINT, 0.4, 4.0)
	world.fx.burst(feet(), Art.FOAM, 40, 260.0, {rise = 160.0, size = 3.0, life = 0.7})
	hurt(Hit.new(&"wall", max_hp * cost))
	if not changing() and not last and state in [&"stalk", &"wind", &"sweep", &"hurl", &"call"]:
		_fall_open(seconds)


# ---------------------------------------------------------------------- the whale
func holds_whale() -> bool:
	return dying < 0.0 and not last and whale != null and whale.his


func whale_may_come() -> bool:
	return not changing() and not last and whale != null and whale._taken < 0.0


func has_her() -> void:
	if not _done.has(&"met"):
		Game.run.breach = 0.0 if scene >= 0.0 and phase == 1 else Game.run.breach


## The meter was full and the diver called her by name. She comes up under him.
func whale_called(at: Vector2) -> Vector2:
	_whale_blow = true
	hers = HERS
	if whale.his:
		whale.let_her_go()
		Sfx.play(&"whale_freed", 0.0, 2.0)
		world.fx.text(world.player.global_position + Vector2(0, -30), "She's yours again", Art.MINT, 10, 1.6)
	if state in [&"tug", &"away", &"home"]:
		return at if at.distance_to(global_position) < Breach.RADIUS else global_position
	world.fx.cancel(warning)
	enter(&"caught", 1.0)
	return global_position


func _breached() -> void:
	_whale_blow = false
	world.fx.text(global_position + Vector2(0, -70), "Outranked", Art.MINT, 20, 1.2)
	world.hitstop(0.18)
	sea.clear()
	wave.calm()
	if is_instance_valid(spear) and spear.hooked:
		return
	_fall_open([4.2, 4.0, 3.6][phase - 1])


# ---------------------------------------------------------------- the big moments
func on_phase(n: int) -> void:
	_clean_up()
	scene = 0.0
	_done.clear()
	_done[&"met"] = true
	plan.clear()
	gone = true
	hp = max_hp * cuts[n - 2]
	enter(&"stalk", 0.0)
	world.drop(&"air", world.room.nearest_fit(world.room.rect.get_center(), 8.0), 1)
	world.hitstop(0.2)
	world.shake(6.0)


## Everything he had going stops.
func _clean_up() -> void:
	world.fx.cancel(warning)
	world.bullets.clear()
	sea.clear()
	whale.calm()
	wave.calm()
	pools.drain_away()
	if is_instance_valid(spear):
		spear.vanish()
	spear = null
	armed = true
	_whale_blow = false


## Phase 2: up with both arms, and whatever swims is his.
func _call_the_sea() -> void:
	pose = RAISE
	velocity = Vector2.ZERO
	var home := Vector2(middle(), world.room.rect.position.y + 84.0)
	global_position = global_position.lerp(home, 0.05)
	if _once(&"roar", 0.2, scene):
		Sfx.play(&"poseidon_roar", 0.0, 0.0, 0.95)
		world.set_gloom(0.35, 1.0)
		world.fx.ring(global_position, 220.0, Art.SKY, 0.9, 6.0)
	if _once(&"take", 1.0, scene):
		if whale.his:
			Sfx.play(&"whale_taken", 0.0)
		else:
			whale.take()
	world.shake(1.0 + scene)
	if randf() < 0.5:
		var r := world.room.rect
		world.fx.bubbles(Vector2(randf_range(r.position.x, r.end.x), randf_range(r.position.y, r.end.y)), 3)
	if scene > 3.2:
		_end_scene([[0.2, &"sharks"], [2.2, &"whale"], [3.4, &"thrust"], [0.9, &"fish"], [2.0, &"hurl"]])


## Phase 3: the corners go, the water comes in and starts to turn, and he grows with it.
func _flood_the_hall() -> void:
	pose = RAISE
	var home := Vector2(middle(), world.room.rect.position.y + 88.0)
	global_position = global_position.lerp(home, 0.05)
	if _once(&"rise", 0.0, scene):
		Sfx.play(&"flood_rise")
		world.set_gloom(0.25, 1.5)
		flood.target = 0.0
		for c in _corners():
			world.fx.warn_circle(world.room.centre(c), 9.0, 1.7)
			(world.terrain.pits.get(&"planks") as Dictionary)[c] = 1.7 + randf() * 0.25
	if _once(&"water", 1.4, scene):
		flood.target = 1.0
	if _once(&"tall", 2.4, scene):
		sprite.texture = Art.tex("poseidon_tall")
		radius = 27.0
		global_position.y -= FEET_TALL - FEET
		Sfx.play(&"poseidon_roar", 0.0, 0.0, 0.85)
		world.fx.ring(global_position, 260.0, Art.MINT, 0.9, 6.0)
		world.hitstop(0.12)
		squash(-0.2)
	world.shake(1.0 + scene * 1.3)
	if scene > 4.0:
		_end_scene([[1.2, &"thrust"], [0.8, &"wave"], [3.4, &"whale"], [2.6, &"sweep"], [0.8, &"hurl"]])
		world._hint(&"flood", "The water turns round the hall. A planted anchor holds you")


## The floor that goes in the last phase, where nobody stands on it unwarned.
func _corners() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var s := world.room.size
	for y in range(2, s.y - 1):
		for x in range(1, s.x - 1):
			var dx := mini(x - 1, s.x - 2 - x)
			var dy := mini(y - 2, s.y - 2 - y)
			if dx + dy < 4 and dx < 4 and dy < 3 and world.room.value(Vector2i(x, y)) == 0:
				out.append(Vector2i(x, y))
	return out


# -------------------------------------------------------------------------- damage
func blocks(_hit: Hit) -> bool:
	return false


func _times() -> float:
	match state:
		&"open": return OPEN_TIMES
		&"away", &"tug", &"home": return BARE
		&"stalk", &"caught": return GUARD
	return BUSY


func hurt(hit: Hit) -> bool:
	if changing() or gone or last:
		return false
	if hit.kind == &"whale" and _whale_blow:
		hit.damage = max_hp * WHALE_BLOW / TOUGH[phase - 1]
		_breached()
	elif hit.kind != &"wall":
		var times := _times()
		hit.damage *= times
		if times == GUARD and hit.kind in [&"throw", &"haul", &"zip", &"slam"]:
			world.fx.burst(hit.from.lerp(global_position, 0.7), Art.SILVER, 7, 110.0)
			Sfx.play(&"block", 0.06, -6.0)
			world._hint(&"guard", "He turns most blows aside while the trident is in his hands")
	hit.damage *= TOUGH[phase - 1]
	var landed := super(hit)
	_flash = minf(_flash, 0.3)
	return landed


func can_shrug() -> bool:
	return not changing() and not last and state in [&"stalk", &"away", &"home"]


func on_shrug() -> void:
	squash(0.12)
	velocity = Vector2.ZERO


# ------------------------------------------------------------------- the last moment
## No blow kills him. The one that would have brings him to his knees, and he throws the trident once more.
func die(hit: Hit) -> void:
	if dying >= 0.0:
		return
	if not _pierced:
		_last_stand()
		return
	_done.clear()
	super(hit)
	Sfx.play(&"poseidon_fall")
	world._hints.clear()  # nothing more to learn about him
	world.prompt.emit("")
	world.player.iframes = 9.0
	flood.target = 0.0


func _last_stand() -> void:
	hp = 1.0
	if last:
		return
	last = true
	_clean_up()
	gone = true
	stun = 0.0
	burn = 0.0
	whale.let_her_go()
	_done.clear()
	enter(&"beaten", 1.5)
	world.hitstop(0.25)
	world.shake(7.0)
	world.fx.ring(global_position, 160.0, Art.CREAM, 0.6, 5.0)
	Sfx.play(&"boss_slam", 0.0, 0.0, 0.8)


func _last_moment(dt: float) -> void:
	match state:
		&"beaten":
			pose = KNEEL
			if timer <= 0.0:
				Sfx.play(&"poseidon_roar", 0.0, 0.0, 1.05)
				_take_aim()
				world._hint(&"last_haul", "Nothing you throw will finish him. His own trident will", true)
		&"hurl":
			_hurl()
			if state == &"away":
				timer = LAST_WAIT
				_harry = 1.4
		&"away":
			_plead(dt)
			if _lost_it():
				enter(&"beaten", 0.6)
			elif spear.in_floor() and not spear.tugging() and timer <= 0.0:
				enter(&"home", 3.0)
				spear.call_home()
		&"home":
			pose = BECKON
		&"stalk":
			enter(&"beaten", 0.5)
		&"through":
			pose = BECKON


## Both hands on the rope of water, on one knee, and the sea still does what he says.
func _plead(dt: float) -> void:
	pose = STRAIN if spear == null or spear.heaving else KNEEL
	if spear:
		face(spear.position - global_position)
	_harry -= dt
	if _harry <= 0.0:
		_harry = 2.6
		sea.swordfish(global_position + Vector2(0, -10), 2, 0.4, 1.0)
	if spear and spear.lost():
		spear.vanish()
		caught_it()


## He pulled with all he had, and it came.
func _run_through() -> void:
	enter(&"through", 9.0)
	_pierced = true
	sea.clear()
	world.fx.text(world.player.global_position + Vector2(0, -34), "Let go", Art.GOLD, 20, 1.0)
	Sfx.play(&"trident_haul", 0.0, 2.0)
	world._slow = 0.5
	spear.run_him_through()


# -------------------------------------------------------------------------- the end
## On his knees with his own trident in him. The hall comes down, and then the water is only water.
func go_down(dt: float) -> void:
	pose = PIERCED
	var t := dying
	if t < 3.2:
		world.shake(1.0 + t * 1.6)
	if randf() < dt * (7.0 + t * 4.0) and t < 4.6:
		var at := global_position + Vector2(randf_range(-40, 40), randf_range(-60, 20))
		world.fx.burst(at, [Art.FOAM, Art.MINT, Art.GOLD].pick_random(), 7, 130.0)
		world.fx.bubbles(at, 3)
	if _once(&"fall", 2.6, t):  # where poseidon_fall comes down
		world.shake(8.0)
		world.fx.ring(global_position, 280.0, Art.CREAM, 0.9, 6.0)
		var r := world.room.rect
		for i in 14:
			world.fx.burst(Vector2(randf_range(r.position.x, r.end.x), r.position.y), Art.SILVER, 10, 200.0, {dir = Vector2.DOWN, spread = 1.0, life = 0.9, size = 3.0})
	if _once(&"calm", 4.0, t):
		world.set_gloom(0.0, 1.5)
	if t > 3.4:  # and he comes apart into it
		var k := smoothstep(3.4, death_time, t)
		sprite.modulate.a = 1.0 - k
		held.modulate.a = 1.0 - k
		if randf() < 0.6:
			world.fx.burst(feet() + Vector2(randf_range(-26, 26), -randf() * 70.0), Art.FOAM, 2, 50.0, {rise = 60.0, life = 0.8})


func tick(dt: float) -> void:
	super(dt)
	if dead:
		return
	if sea:
		sea.tick(dt)
		whale.tick(dt)
	var r := world.room.rect
	if not (scene >= 0.0 and phase == 1):
		var roof := 52.0 if absf(global_position.x - middle()) < 84.0 else 34.0  # he doesn't walk through his throne
		global_position = global_position.clamp(r.position + Vector2(30, roof), r.end - Vector2(30, 26))
	cord.queue_redraw()
	queue_redraw()


func _move(motion: Vector2) -> void:
	position += motion


func _check_touch(_dt: float) -> void:
	pass


func on_death() -> void:
	world.set_gloom(0.0, 1.0)


# --------------------------------------------------------------------------- looks
func _hand(at_pose: int) -> Vector2:
	var h: Vector2 = HANDS[at_pose]
	if tall():
		h *= 1.25
	return Vector2(-h.x if sprite.flip_h else h.x, h.y) + Vector2(0, FEET_TALL if tall() else FEET)


func _paint() -> void:
	super()
	var frame := pose
	match pose:
		WALK: frame = int(age * (5.0 if velocity.length() > 5.0 else 3.0)) % 4
		RAISE: frame = RAISE + int(age * 3.0) % 2
		SIT: frame = SIT + int(age * 2.0) % 2
	sprite.frame = frame
	sprite.offset.y = (FEET_TALL if tall() else FEET) - 65.0
	held.visible = armed
	var m: ShaderMaterial = held.material
	m.set_shader_parameter("flash", _flash)
	var side := -1.0 if sprite.flip_h else 1.0
	var at := _hand(pose)
	held.scale = Vector2.ONE * (1.0 if tall() else 0.9)
	held.show_behind_parent = false
	if _pierced and dying >= 0.0:
		held.rotation = PI / 2.0 + 0.5 * side
		held.position = Vector2(0, -26)
		return
	match state if scene < 0.0 else &"scene":
		&"wind", &"thrust":
			var out := -18.0 if state == &"wind" else 30.0
			held.rotation = aim.angle()
			held.position = Vector2(at.x * 0.3, at.y * 0.8) + aim * out
		&"sweep":
			held.rotation = PI if side > 0.0 else 0.0
			held.position = Vector2(-40.0 * side, -18.0)
		&"whirl":
			var a := (PI if side > 0.0 else 0.0) + _whirl * TAU * side
			held.rotation = a
			held.position = Vector2.from_angle(a) * Vector2(46.0, 34.0) + Vector2(0, -12)
			held.show_behind_parent = sin(a) < 0.0
		&"hurl":
			held.rotation = aim.angle()
			held.position = at - aim * 6.0
		_:
			held.rotation = -PI / 2.0
			held.position = at + Vector2(0, -6)


## A rope of water from his hand to the trident: slack, or tight and in his colour when he pulls.
func _draw_cord() -> void:
	if armed or not is_instance_valid(spear) or spear.gone or dying >= 0.0 or state in [&"open", &"caught"]:
		return
	if not (spear.in_floor() or state in [&"home", &"through"]):
		return
	var from := _hand(BECKON if pose == BECKON else STRAIN)
	var to := spear.global_position - global_position + Vector2(0, -34)
	var pulling := spear.tugging() and spear.heaving
	if not spear.tugging() and state == &"away" and not last:
		return
	var side := from.direction_to(to).orthogonal()
	var pts := PackedVector2Array()
	for i in 21:
		var k := i / 20.0
		var sag := sin(k * PI) * (3.0 if pulling else 14.0)
		pts.append(from.lerp(to, k) + side * sin(k * 14.0 - age * 16.0) * (1.6 if pulling else 3.6) * sin(k * PI) + Vector2(0, sag))
	cord.draw_polyline(pts, Art.INK, 7.0 if pulling else 5.0)
	cord.draw_polyline(pts, Color("d1424e") if pulling else Color("3aa0bc"), 5.0 if pulling else 3.0)
	cord.draw_polyline(pts, Color("ffc0a8") if pulling else Art.MINT, 1.0)


func _draw() -> void:
	if dying < 0.0 or sprite.modulate.a > 0.4:
		draw_set_transform(Vector2(0, FEET_TALL if tall() else FEET), 0.0, Vector2(1.0, 0.36))
		draw_circle(Vector2.ZERO, 30.0 if tall() else 25.0, Color(Art.INK, 0.45))
		if state == &"open" and dying < 0.0:  # now
			var r := 38.0 + sin(age * 9.0) * 4.0
			draw_circle(Vector2.ZERO, r, Color(Art.GOLD, 0.22))
			draw_arc(Vector2.ZERO, r, 0.0, TAU, 40, Color(Art.GOLD, 0.9), 2.0)
		draw_set_transform(Vector2.ZERO)


# --------------------------------------------------------------------- for the test bot
func advice(p: Player) -> Dictionary:
	var here := p.global_position
	var mid := world.room.rect.get_center()
	if changing():
		return {wait = true, stand = mid + Vector2(0, 30), pull = 0.6}
	if is_instance_valid(spear) and spear.in_floor():
		var off := global_position.direction_to(spear.position)
		if spear.tugging():
			return {at = spear.position, stand = spear.position + off * 80.0, plant = true, haul = spear.slack() and spear.beat < KingTrident.BREATH * 0.8}
		return {at = spear.position, stand = spear.position + off * 74.0, must = true, pull = 1.6}
	if last:
		return {wait = true, stand = mid + Vector2(0, 30), pull = 0.6}
	if wave.busy():
		var held_fast := p.anchor.state == Anchor.STUCK
		return {at = here + here.direction_to(mid) * 70.0, stand = here, must = true, plant = held_fast}
	var pool := pools.nearest(here)
	if pool != Vector2.INF:
		return {at = pool, stand = pool + pool.direction_to(here) * 78.0, must = true, plant = p.anchor.global_position.distance_to(pool) < 18.0}
	return {stand = global_position + global_position.direction_to(here) * 98.0}


func peril(at: Vector2) -> float:
	var d := 0.0
	if sea:
		d += sea.peril(at)
	if is_instance_valid(spear) and spear.state in [KingTrident.OUT, KingTrident.HOME]:
		var to: Vector2 = spear._to if spear.state == KingTrident.OUT else grip()
		if Geometry2D.get_closest_point_to_segment(at, spear.position, to).distance_to(at) < 18.0:
			d += 1.5
	return d
