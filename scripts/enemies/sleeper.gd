class_name Sleeper
extends Boss
## The last thing down there. Asleep it fights with its hands: haul the anchor through a stuck one, twice,
## and the head comes down after it. Awake it looks for you, and only a wrong door leads to the seal on its
## neck. Standing, it folds the room over, and the seal in its chest is there for anyone who can get close.

const CHASM := 3  ## rows of nothing along the top of the arena
const CHASM_RISEN := 5
const SEAL_TIMES := 1.6  ## damage to the seal on the neck
const DIM_TIMES := 0.4  ## damage to the seal in the chest while stars are falling
const DOWN_TIMES := 1.9  ## damage while the head lies on the floor
const TOUGH := [0.6, 0.7, 0.8]  ## what gets through to it, per phase
const LIME := Color("acd152")
const STANDS := [Vector2(-168, 118), Vector2(-72, 142), Vector2(72, 142), Vector2(168, 118)]  ## pillars, from the top middle

var hands: Array[SleeperHand] = []  ## left, right
var rift: Rift
var gaze: Gaze
var dreams: Dreams
var nightmare: Nightmare
var pillars: Array[Pillar] = []
var look: SleeperLook

var plan: Array = []  ## [seconds to wait, move]
var cycle := 0  ## sets done in this phase
var chasm := CHASM
var breath := 0.0  ## seconds left of breathing in
var down := 0.0  ## seconds left of the head lying on the floor
var scene := -1.0  ## time into a phase change, -1 outside one
var spin := 1.0
var wheel := 0.0  ## seconds of pinwheel left
var fall := 0.0  ## seconds of falling stars left
var arm := 0.0
var shot := 0.0
var _shove := 0.0
var _done := {}  ## one-off moments of the running phase change or death


func ready_up() -> void:
	title = "the Sleeper"
	boss = true
	max_hp = 15000.0
	cuts = [0.65, 0.3]
	hardens = false
	radius = 34.0
	weight = 9000.0
	touch = false
	flying = true
	pearls = 60
	gasps = false  # sees to it itself, below
	death_time = 5.4
	collision_mask = 0
	gone = true
	position = Vector2(middle(), top() + 10.0)
	set_sprite("sleeper_head", 5, Vector2.ZERO)
	look = SleeperLook.new()
	look.setup(self)
	_move_spot.call_deferred()


func _move_spot() -> void:
	(get_meta("spot") as Node2D).position = Vector2(middle(), floor_top() - 20.0)


func middle() -> float:
	return world.room.rect.get_center().x


func top() -> float:
	return world.room.rect.position.y


func floor_top() -> float:
	return top() + chasm * 16.0


## No blows land and no attacks start while it wakes, stands up or dies.
func changing() -> bool:
	return scene >= 0.0 or dying >= 0.0


# ------------------------------------------------------------------- the fight
func think(dt: float) -> void:
	if state == &"start":
		_arrive()
		return
	timer -= dt
	if scene >= 0.0:
		scene += dt
		if phase == 2:
			_wake()
		else:
			_stand_up()
	elif down > 0.0:
		down -= dt
		if down <= 0.0:
			_head_up()
	else:
		_run_plan(dt)
	_push(dt)
	if breath > 0.0:
		breath -= dt
	if wheel > 0.0:
		_pinwheel(dt)
	if fall > 0.0:
		_starfall(dt)
	_place()


func _arrive() -> void:
	enter(&"fight", 0.0)
	rift = Rift.new(world)
	rift.on_neck = on_neck
	world.rift = rift
	world.fx.get_parent().add_child(rift)
	gaze = Gaze.new()
	gaze.setup(world, title)
	world.fx.get_parent().add_child(gaze)
	dreams = Dreams.new()
	dreams.setup(world, title)
	world.fx.get_parent().add_child(dreams)
	nightmare = Nightmare.new()
	nightmare.setup(world, title)
	world.fx.get_parent().add_child(nightmare)
	for at: Vector2 in STANDS:
		var p := Pillar.new()
		p.setup(world, world.room.cell(Vector2(middle() + at.x, top() + at.y)))
		world._actors.add_child(p)
		pillars.append(p)
	gaze.pillars = pillars
	for side: float in [-1.0, 1.0]:
		var h: SleeperHand = world.spawn(&"sleeper_hand", Vector2(middle() + side * 158.0, floor_top() - 2.0), {no_drop = true, instant = true, boss = true})
		h.begin(self, side, h.position)
		hands.append(h)
	for p in pillars:
		p.rise()
	Sfx.play(&"sleeper_breath")
	plan = [[1.6, &"slam"], [2.7, &"slam"], [2.6, &"rake"], [2.4, &"breathe"]]
	timer = plan[0][0]
	world._hint(&"sleeper_hand", "Throw past a stuck hand, then haul back through it")


func tempo() -> float:
	return [1.0, 1.14, 1.32][phase - 1] + (0.12 if hp < max_hp * 0.12 else 0.0)


func _run_plan(_dt: float) -> void:
	if timer > 0.0 or gaze.busy():
		return
	if plan.is_empty():
		cycle += 1
		_new_set()
		timer = plan[0][0] / tempo()
		return
	if not _go(plan[0][1]):
		timer = 0.12  # a hand it needs is still busy
		return
	plan.pop_front()
	timer = (plan[0][0] if not plan.is_empty() else 0.4) / tempo()


func _new_set() -> void:
	_pick_set()
	if cycle == 1:  # once in every phase, in the thick of it
		plan.insert(2, [1.0, &"nightmare"])


func _pick_set() -> void:
	match phase:
		1:
			var sets := [
				[[0.4, &"slam"], [0.8, &"rake"], [1.5, &"slam"], [0.9, &"slam"]],
				[[0.4, &"clap"], [2.3, &"slam"], [0.8, &"rake"], [1.6, &"pound"]],
				[[0.4, &"pound"], [1.3, &"rake"], [2.0, &"clap"], [2.4, &"slam"]],
			]
			plan = sets[(cycle - 1) % sets.size()]
			plan.append([1.6, &"breathe"])
		2:
			plan = [[0.3, &"door"], [0.7, &"slam"], [0.7, &"rake"], [1.2, &"stars"], [1.0, &"crush"], [1.4, &"breathe"],
				[0.2, &"gaze"], [0.4, &"door"], [0.3, &"clap"], [1.6, &"stars"], [0.8, &"pound"], [1.0, &"rake"]]
			if cycle % 2 == 0:
				plan = [[0.3, &"door"], [0.5, &"clap"], [1.5, &"stars"], [0.7, &"slam"], [0.8, &"crush"], [1.2, &"breathe"],
					[0.2, &"gaze"], [0.4, &"door"], [0.4, &"rake"], [0.7, &"slam"], [1.2, &"stars"]]
		3:
			var sets := [
				[[0.4, &"wheel"], [1.0, &"slam"], [1.2, &"slam"], [1.4, &"brood"], [0.7, &"rake"], [1.4, &"stars"], [1.0, &"breathe"]],
				[[0.4, &"fall"], [0.9, &"clap"], [1.8, &"pound"], [1.0, &"stars"], [1.0, &"rake"], [1.2, &"breathe"]],
				[[0.4, &"brood"], [0.6, &"wheel"], [1.2, &"rake"], [1.2, &"slam"], [1.0, &"fall"], [1.6, &"clap"], [1.6, &"breathe"]],
			]
			plan = sets[(cycle - 1) % sets.size()]


## Starts a move. False when it has to wait for a hand.
func _go(move: StringName) -> bool:
	match move:
		&"slam", &"pound", &"rake", &"crush":
			var h := _hand()
			if h == null:
				return false
			_ready_hand(h)
			match move:
				&"slam": h.slam()
				&"pound": h.slam(3)
				&"rake": h.rake()
				&"crush":
					var p := _doomed_pillar()
					if p:
						h.crush(p)
					else:
						h.slam()
		&"clap":
			if not hands[0].idle() or not hands[1].idle():
				return false
			var p := world.player.global_position
			var r := world.room.rect
			var y := clampf(p.y, floor_top() + 18.0, r.end.y - 16.0)
			var x := clampf(p.x, r.position.x + 70.0, r.end.x - 70.0)
			for h in hands:
				_ready_hand(h)
				h.clap(y, x)
		&"breathe":
			breath = 2.0
			look.breathe()
			Sfx.play(&"sleeper_breath")
			Sfx.play(&"whisper", 0.1)
		&"door":
			_open_door(8.0)
		&"gaze":
			_stare()
		&"stars":
			_star_ring()
		&"wheel":
			wheel = 4.6
			shot = 0.4
			arm = randf() * TAU
			spin = -spin
		&"fall":
			fall = 4.4
			shot = 0.2
			arm = randf() * 400.0
		&"brood":
			_call_brood(3)
		&"nightmare":
			nightmare.dream(floor_top(), tempo())
	return true


func _ready_hand(h: SleeperHand) -> void:
	h.pace = tempo()
	h.stay = [1.35, 1.0, 0.55][phase - 1]
	h.glyphs = [0 if cycle < 2 else 5, 6, 5][phase - 1]


## Whichever free hand is nearer the diver.
func _hand() -> SleeperHand:
	var best: SleeperHand = null
	for h in hands:
		if h.idle() and (best == null or absf(h.home.x - world.player.global_position.x) < absf(best.home.x - world.player.global_position.x)):
			best = h
	return best


func clapped(at: Vector2) -> void:
	world.shake(5.0)
	Sfx.play(&"hand_slam", 0.05, 0.0, 1.2)
	world.fx.ring(at, 44.0, Art.CREAM, 0.3, 4.0)
	world.fx.burst(at, Art.SILVER, 20, 170.0)
	world.bullets.ring(&"glyph", at, 8 if phase == 1 else 12, 82.0, randf() * TAU, {source = title, life = 4.0})


# ------------------------------------------------------- phase 1: the head comes down
func lose_grip(from: SleeperHand) -> void:
	if changing():
		return
	world.hitstop(0.12)
	world.shake(5.0)
	if phase == 1:
		down = 3.6 * STUN
		breath = 0.0
		gone = false
		for h in hands:
			h.go_limp(down)
		look.drop()
		Sfx.play(&"boss_slam", 0.0, 0.0, 0.8)
		world.bullets.clear()
		world.fx.text(Vector2(middle(), floor_top() + 20.0), "DOWN", Art.GOLD, 20, 1.2)
		return
	from.go_limp(1.6 * STUN)
	drain(Hit.new(&"wall", 34.0))
	if phase == 2 and not changing() and rift.seal_gate() == null and not gaze.busy():
		_open_door(6.0)  # letting go tears a door open


func _head_up() -> void:
	gone = true
	look.lift()
	Sfx.play(&"sleeper_breath", 0.0, 0.0, 1.2)
	_shove = 0.5
	timer = maxf(timer, 0.9)


# --------------------------------------------------- phase 2: doors and the gaze
## A door on the floor whose other side is behind the head.
func _open_door(seconds: float) -> void:
	if rift.seal_gate():
		return
	var p := world.player.global_position
	var at := Vector2.INF
	var worst := INF
	for i in 40:
		var r := world.room.rect
		var spot := Vector2(randf_range(r.position.x + 36.0, r.end.x - 36.0), randf_range(floor_top() + 34.0, r.end.y - 26.0))
		if not world.room.fits(spot, 14.0) or spot.distance_to(p) < 46.0:
			continue
		var score := absf(spot.distance_to(p) - 95.0)
		for other in pillars:
			if other.standing and other.position.distance_to(spot) < 34.0:
				score += 60.0
		if score < worst:
			worst = score
			at = spot
	if at == Vector2.INF:
		return
	var side := 1.0 if at.x > middle() else -1.0
	rift.open(at, Vector2(middle() + side * 98.0, top() - 6.0), 0, seconds, look.crown())


## Two doors on the floor, far apart: a way past the gaze.
func _open_way_round(seconds: float) -> void:
	var r := world.room.rect
	var y := r.end.y - 34.0
	rift.open(Vector2(r.position.x + 40.0, y), Vector2(r.end.x - 40.0, y), 1, seconds)


func _stare() -> void:
	var standing := pillars.filter(func(q: Pillar) -> bool: return q.standing)
	if standing.size() < 2:  # never without somewhere to stand
		for q in pillars:
			if q.rubble and q.up <= 0.0:
				q.rise()
				break
	rift.shut(0)
	if cycle == 0:
		gaze.look(2.6, 3.6)
		world._hint(&"sleeper_gaze", "It sees everything the pillars don't hide")
	else:
		gaze.look(1.5, 2.1, 2 if hp < max_hp * 0.5 else 1)
		_open_way_round(gaze.warning_left() + 5.0)


func _doomed_pillar() -> Pillar:
	var standing := pillars.filter(func(q: Pillar) -> bool: return q.standing)
	if standing.size() < 2:
		return null
	standing.sort_custom(func(a: Pillar, b: Pillar) -> bool:
		return a.position.distance_squared_to(world.player.global_position) < b.position.distance_squared_to(world.player.global_position))
	return standing[0]


## The diver went through the door on foot or on the chain: lands on the neck, then hops down in front.
func on_neck() -> Vector2:
	var p := world.player
	p.slam(global_position)
	p.strike(self, 14.0, &"slam", Vector2.ZERO, 0.0, global_position)
	world.fx.text(global_position + Vector2(0, 6), "The seal!", Art.GOLD, 10, 0.9)
	rift.shut(0)
	return world.room.nearest_fit(Vector2(middle() + signf(randf() - 0.5) * 44.0, floor_top() + 26.0), 6.0)


# ------------------------------------------------------------------ stars and brood
func _star_ring() -> void:
	var from := _mouth()
	var n := 16 if phase == 2 else 20
	var gap := from.angle_to_point(world.player.global_position) + randf_range(0.35, 0.6) * (1.0 if randf() < 0.5 else -1.0)
	for i in n * 2:
		var a := gap + i * PI / n
		if absf(angle_difference(a, gap)) > 0.34 and sin(a) > -0.2:
			world.bullets.fire(&"star", from + Vector2.from_angle(a) * 14.0, Vector2.from_angle(a) * 78.0, {source = title, life = 5.0})
	Sfx.play(&"seal_hit", 0.05, -6.0, 0.7)
	look.pulse()


func _mouth() -> Vector2:
	return Vector2(middle(), top() + (52.0 if phase < 3 else 66.0))


func _pinwheel(dt: float) -> void:
	wheel -= dt
	shot -= dt
	if shot > 0.0:
		return
	shot = 0.21 / tempo()
	arm += 0.29 * spin
	for i in 3:
		var dir := Vector2.from_angle(arm + i * TAU / 3.0)
		world.bullets.fire(&"star", _mouth() + dir * 16.0, dir * 70.0, {turn = 0.34 * spin, source = title, life = 6.0})
	Sfx.play(&"spine", 0.1, -12.0, 0.6)


func _starfall(dt: float) -> void:
	fall -= dt
	shot -= dt
	if shot > 0.0:
		return
	shot = 0.3 / tempo()
	arm += 57.0 * spin
	var r := world.room.rect
	for i in 3:
		var x := r.position.x + 10.0 + fposmod(arm + i * r.size.x / 3.0, r.size.x - 20.0)
		world.bullets.fire(&"star", Vector2(x, floor_top() - 14.0), Vector2(22.0 * spin, 84.0), {turn = -0.12 * spin, source = title, life = 4.0})


func _call_brood(count: int) -> void:
	for i in count:
		if helpers_alive() >= 4:
			return
		call_helper(&"spawnling", world.player.global_position + Vector2.from_angle(randf() * TAU) * 90.0)


# -------------------------------------------------------------- what moves the diver
func _push(dt: float) -> void:
	var p := world.player
	if breath > 0.0:
		var to := Vector2(middle(), top() + 20.0) - p.global_position
		var brink := clampf((p.global_position.y - floor_top() - 14.0) / 30.0, 0.0, 1.0)  # lets go before the edge
		p.drift += to.normalized() * 36.0 * brink
	if _shove > 0.0:
		_shove -= dt
		if p.global_position.y < world.room.rect.end.y - 30.0:
			p.shove += Vector2(0, 110.0) * minf(1.0, _shove * 2.0)


# ---------------------------------------------------------------- the big moments
func on_phase(n: int) -> void:
	scene = 0.0
	_done.clear()
	plan.clear()
	cycle = -1
	world.drop(&"air", world.room.nearest_fit(Vector2(middle(), floor_top() + 70.0), 8.0), 1)  # it coughs one up
	down = 0.0
	breath = 0.0
	wheel = 0.0
	fall = 0.0
	gone = true
	hp = max_hp * cuts[n - 2]
	gaze.stop()
	nightmare.stop()
	rift.shut()
	world.bullets.clear()
	for h in hands:
		h.let_go()
	world.hitstop(0.2)
	world.shake(6.0)


func _once(what: StringName, when: float, clock: float) -> bool:
	if clock < when or _done.has(what):
		return false
	_done[what] = true
	return true


func _wake() -> void:
	if _once(&"dark", 0.0, scene):
		look.lift()
		world.set_gloom(1.0, 0.6)
		Sfx.play(&"sleeper_wake")
	world.shake(1.0 + scene * 1.6)
	if _once(&"pillars", 0.9, scene):
		for p in pillars:
			if not p.standing and p.up <= 0.0:
				p.rise()
	if _once(&"half", 1.0, scene):
		look.open_eyes(0.5)
	if _once(&"eyes", 1.5, scene):  # where sleeper_wake peaks
		look.open_eyes(1.0)
		Sfx.intensity(true)
		world.fx.ring(_mouth(), 220.0, LIME, 0.7, 5.0)
		world.hitstop(0.12)
	if _once(&"roar", 2.1, scene):
		Sfx.play(&"sleeper_roar")
		look.roar(1.0)
		world.set_gloom(0.0, 0.5)
		world.shake(7.0)
		_shove = 0.9
	if scene > 3.4:
		_end_scene()
		gone = false
		_place()
		_open_door(12.0)
		world._hint(&"sleeper_door", "Throw into the door. It comes out behind the head")
		cycle = 0
		plan = [[5.0, &"slam"], [2.4, &"breathe"], [0.3, &"gaze"], [1.0, &"door"], [1.6, &"slam"], [1.6, &"rake"]]
		timer = plan[0][0]


func _stand_up() -> void:
	if _once(&"grip", 0.0, scene):
		Sfx.play(&"sleeper_wake", 0.0, 0.0, 0.8)
		for h in hands:
			h.soft_grip = 0.35
		var r := world.room.rect
		var y := floor_top() + (CHASM_RISEN - CHASM) * 8.0
		world.fx.warn_line(Vector2(r.position.x, y), Vector2(r.end.x, y), (CHASM_RISEN - CHASM) * 16.0, 1.9)
	if _once(&"crack", 0.3, scene):
		for x in range(1, world.room.size.x - 1):
			for row in range(CHASM, CHASM_RISEN):
				var c := Vector2i(x, row + 2)
				(world.terrain.pits.get(&"planks") as Dictionary)[c] = 1.5 + 0.012 * absf(x - world.room.size.x * 0.5) + randf() * 0.1
	if _once(&"pillars", 1.0, scene):
		for p in pillars:
			p.fall()
			p.rubble = false
	world.shake(1.5 + minf(scene, 2.0) * 1.8)
	if _once(&"rise", 1.6, scene):
		chasm = CHASM_RISEN
		look.stand(1.5)
		Sfx.play(&"sleeper_roar", 0.0, 0.0, 0.85)
		for h in hands:
			h.home = Vector2(middle() + h.side * 172.0, floor_top() - 2.0)
			h.let_go()
	if _once(&"wings", 2.9, scene):
		look.spread(0.9)
		world.shake(7.0)
		world.fx.ring(Vector2(middle(), top() + 40.0), 300.0, Art.LILAC, 0.8, 6.0)
		rift.folded = true
		Sfx.play(&"gate", 0.0, 0.0, 0.6)
		_shove = 0.7
	if scene > 4.2:
		_end_scene()
		gone = false
		_place()
		dreams.most = 1
		dreams.leave_one(world.player.global_position)
		world._hint(&"sleeper_dream", "Your throws come back to you. So does the far side of the room")
		cycle = 0
		plan = [[3.4, &"stars"], [1.4, &"slam"], [1.6, &"wheel"], [2.2, &"slam"], [1.6, &"brood"], [1.6, &"breathe"]]
		timer = plan[0][0]


func _end_scene() -> void:
	scene = -1.0
	_done.clear()


# -------------------------------------------------------------------- where it is
## Puts the part that can be hurt where it belongs.
func _place() -> void:
	match phase:
		1:
			radius = 34.0
			global_position = Vector2(middle(), floor_top() + 8.0) if down > 0.0 else Vector2(middle(), top() + 10.0)
		2:
			radius = 38.0
			global_position = Vector2(middle(), top() - 4.0)
		3:
			radius = 17.0
			global_position = Vector2(middle(), look.seal_y())
	if phase == 3 and dreams and dreams.most > 0:
		dreams.most = 2 if hp < max_hp * 0.16 else 1


func _through_door() -> bool:
	for f in world.player.anchor.folds:
		if f.seal:
			return true
	return false


func blocks(hit: Hit) -> bool:
	if phase != 2 or hit.kind in [&"slam", &"whale", &"bolt", &"blast"]:
		return false
	return not _through_door()


func hurt(hit: Hit) -> bool:
	if changing() or gone:
		return false
	if phase == 1:
		hit.damage *= DOWN_TIMES
	elif phase == 2:
		if hit.pierce and not _through_door():  # Star Iron gets through the skull, just not very far
			hit.damage *= 0.35
		elif hit.kind in [&"throw", &"haul", &"slam"] and not blocks(hit):
			hit.damage *= SEAL_TIMES
			Sfx.play(&"seal_hit")
			look.pulse()
			world.fx.ring(global_position, 26.0, LIME, 0.25, 2.0)
	else:
		if dim():
			hit.damage *= DIM_TIMES
		if hit.kind != &"bolt":
			Sfx.play(&"seal_hit", 0.05, -3.0 if not dim() else -9.0)
			look.pulse()
	hit.damage *= TOUGH[phase - 1]
	var landed := super(hit)
	_flash = minf(_flash, 0.2)  # any more hides the face
	return landed


## The seal in the chest closes its eye while stars are falling.
func dim() -> bool:
	return wheel > 0.0 or fall > 0.0


## Damage passed on by a hand.
func drain(hit: Hit) -> void:
	if changing():
		return
	hp -= hit.damage * TOUGH[phase - 1]
	_flash = maxf(_flash, 0.12)
	if hp <= 0.0:
		die(hit)
	else:
		check_phase()


# ----------------------------------------------------------------------- the end
func die(hit: Hit) -> void:
	if dying >= 0.0:
		return
	_done.clear()
	wheel = 0.0
	fall = 0.0
	breath = 0.0
	dreams.clear()
	nightmare.stop()
	super(hit)
	Sfx.play(&"seal_crack")
	Sfx.play(&"sleeper_die")
	world.player.iframes = 9.0
	look.crack()


## Light comes out of the cracks, it loses one hand, then the other, and goes back down looking at you.
func go_down(dt: float) -> void:
	var t := dying
	if t < 3.6:
		world.shake(1.5 + t)
	if randf() < dt * (6.0 + t * 5.0):
		var at := global_position + Vector2(randf_range(-70, 70), randf_range(-50, 30))
		world.fx.burst(at, [LIME, Color("fdeea0"), Art.CREAM].pick_random(), 6, 130.0)
	if _once(&"left", 1.6, t):
		_slip(hands[0])
	if _once(&"right", 3.1, t):  # the last blow in sleeper_die
		_slip(hands[1])
		look.sink(2.2)
		rift.folded = false
	if _once(&"eyes", 3.9, t):
		look.open_eyes(0.4)
	if _once(&"shut", 4.4, t):
		look.open_eyes(0.0)
		world.set_gloom(0.8, 0.5)
	if _once(&"quiet", 4.9, t):
		world.shake(7.0)
		world.set_gloom(0.0, 1.2)
		world.fx.bubbles(Vector2(middle(), floor_top() - 10.0), 60)
		world.fx.ring(Vector2(middle(), floor_top()), 260.0, Art.MINT, 0.9, 6.0)


func _slip(h: SleeperHand) -> void:
	world.shake(6.0)
	Sfx.play(&"hand_slam", 0.0, 0.0, 0.8)
	world.fx.burst(h.global_position, Art.SILVER, 24, 170.0, {size = 3.0})
	h.leave()


func can_shrug() -> bool:
	return phase == 3 and not changing()


func tick(dt: float) -> void:
	super(dt)
	if dead:
		_clear_up()
		return
	if rift:
		rift.tick(dt)
		gaze.eye = look.eye()
		gaze.tick(dt)
		dreams.tick(dt)
		nightmare.tick(dt)
		for p in pillars:
			p.tick(dt)
	look.tick(dt)


func _clear_up() -> void:
	rift.shut()
	world.rift = null
	gaze.stop()


func _paint() -> void:
	super()
	look.paint(_flash)


func _make_room() -> void:
	if not gone and phase == 1:
		super()


func _move(_motion: Vector2) -> void:
	pass


func _draw() -> void:
	pass
