class_name Atlas
extends Boss
## The first king of Atlantis, and the last boss there. He carries the dome over the city and has never once put it down, so he fights
## with one arm at a time while the other holds. Rest the anchor on the plates and three columns take the load off him:
## he lets go, his head comes down on the floor, and that is where he is beaten. Every phase a part of the dome falls for good.

const TOUGH := 0.5  ## what gets through to him while he stands
const OPEN := 5.6  ## and while his head lies on the floor
const DOWN := [4.8, 4.4, 4.0]  ## seconds it lies there
const FALL := 1.0  ## until it does; `atlas_slump` puts it on the floor then
const RISE := 0.9
const SWEPT := 66.0  ## room to leave him when he gets up
const COLLAPSE := 2.2  ## warning before a part of the dome comes down
const REST_SIZE := Vector2(96, 80)  ## the floor he takes up then
const SEATS := [0.0, -88.0, 88.0, -56.0]  ## where he may sit down in the end, from the middle

enum { WEARY, STRAIN, SLUMPED, UP, REST }  ## frames of atlas_head.png

var arms: Array[AtlasArm] = []  ## left, right
var columns: AtlasColumns
var dome: AtlasDome
var look: AtlasLook
var boulders: Array[AtlasBoulder] = []
var plan: Array = []  ## [seconds to wait, move]
var cycle := 0
var sigh := 0.0  ## seconds left of a breather
var topples := 0
var scene := -1.0  ## time into a phase change, -1 outside one
var _done := {}
var _seat := 0.0
var _taken: Array[Vector2i] = []
var _block: StaticBody2D
var _hammer_at := Vector2.ZERO
var _fists := 0  ## of the two, how many have landed


func ready_up() -> void:
	title = "Atlas"
	boss = true
	max_hp = 7000.0
	cuts = [0.65, 0.3]
	radius = 25.0
	weight = 9000.0
	touch = false
	flying = true
	pearls = 40
	death_time = 7.6
	blows_up = false
	collision_mask = 0
	hug_blast = 30.0
	hug_reach = 30.0
	set_sprite("atlas_head", 5, Vector2(0, -30))
	position = top() + Vector2(0, 44)
	columns = AtlasColumns.install(world, top())
	columns.rose.connect(_column_up)
	columns.pushes.connect(_shudder)
	dome = AtlasDome.install(world, title)
	dome.shy = _striking_at
	look = AtlasLook.new()
	look.setup(self)
	_take_ground(0.0, Vector2(160, 64))
	_be_there.call_deferred()


## Too big to come up out of the floor: he has been here all along.
func _be_there() -> void:
	if world.player == null or world.boss != self:  # the room is gone already
		return
	visible = true
	(get_meta("spot") as Node2D).visible = false
	_paint()
	for side: float in [-1.0, 1.0]:
		var a: AtlasArm = world.spawn(&"atlas_arm", top(), {no_drop = true, instant = true, boss = true})
		a.begin(self, side)
		a._paint()
		arms.append(a)


## Middle of the north edge of the floor.
func top() -> Vector2:
	return _top(world)


static func _top(w: World) -> Vector2:
	return Vector2(w.room.rect.get_center().x, w.room.rect.position.y)


## What is left of the floor.
func ground() -> Rect2:
	var r := world.room.rect
	if phase >= 2 and not (phase == 2 and changing()):
		r = r.grow_individual(-48.0, 0.0, -48.0, 0.0)
	if phase == 3 and not changing():
		r.size.y -= 32.0
	return r


func strain() -> Vector2:
	return look.strain()


func lies() -> bool:
	return state in [&"slump", &"open"]


## No blows land and no attacks start while a part of the dome comes down.
func changing() -> bool:
	return scene >= 0.0 or dying >= 0.0


func one_armed() -> bool:
	return not lies() and arms.any(func(a: AtlasArm) -> bool: return not a.idle())


func busy_side() -> float:
	var out := 0.0
	for a in arms:
		out += a.side * float(not a.idle())
	return out


## The floor he takes up, closed to walkers. Throws go over it, or his head would be out of reach.
func _take_ground(x: float, size: Vector2) -> void:
	_leave_ground()
	_block = _shut(world, x, size, _taken)


## Adds the tiles it closes to `cells`.
static func _shut(w: World, x: float, size: Vector2, cells: Array[Vector2i]) -> StaticBody2D:
	var r := Rect2(_top(w) + Vector2(x - size.x / 2.0, 0), size)
	for j in int(r.size.y / Room.T):
		for i in int(r.size.x / Room.T):
			cells.append(w.room.cell(r.position + Vector2(i + 0.5, j + 0.5) * Room.T))
	for c in cells:
		w.room.set_prop(c, true)
	var block := StaticBody2D.new()
	block.collision_mask = 0
	block.position = r.get_center()
	var shape := RectangleShape2D.new()
	shape.size = r.size
	var cs := CollisionShape2D.new()
	cs.shape = shape
	block.add_child(cs)
	w.terrain.add_child(block)
	return block


func _leave_ground() -> void:
	for c in _taken:
		world.room.set_prop(c, false)
	_taken.clear()
	if _block:
		_block.queue_free()
		_block = null


# ------------------------------------------------------------------- the fight
func tempo() -> float:
	return [1.45, 1.65, 1.8][phase - 1]


func think(dt: float) -> void:
	timer -= dt
	velocity = Vector2.ZERO
	sigh = maxf(0.0, sigh - dt)
	if scene >= 0.0:
		scene += dt
		_lose_a_part()
		_place()
		return
	match state:
		&"start":
			enter(&"fight", 0.0)
			plan = [[1.0, &"slam"], [2.0, &"flick"], [1.6, &"sweep"], [1.4, &"breathe"]]
			timer = plan[0][0]
			Sfx.play(&"dome_groan", 0.0, -2.0)
			world._hint(&"boss_plates", "Leave the anchor on a plate and a column takes some of the load off him")
		&"fight":
			if sigh <= 0.0 and columns.working_on():  # he can feel it, and doesn't want it
				timer = minf(timer, 0.25)
			_run_plan()
		&"slump":
			if timer <= 0.0:
				_floored()
		&"open":
			if timer <= 0.0:
				_get_up()
		&"rise":
			if timer <= 0.0:
				_risen()
	_place()
	_sag()


func _run_plan() -> void:
	if timer > 0.0:
		return
	if plan.is_empty():
		cycle += 1
		_new_set()
		timer = plan[0][0] / tempo()
		return
	if not _go(plan[0][1]):
		timer = 0.1  # the arm it needs is still busy
		return
	plan.pop_front()
	timer = maxf(sigh, (plan[0][0] if not plan.is_empty() else 0.4) / tempo())


func _new_set() -> void:
	match phase:
		1:
			var sets := [
				[[0.3, &"slam"], [1.8, &"slam"], [1.8, &"sweep"], [1.8, &"flick"], [1.4, &"breathe"]],
				[[0.3, &"sweep"], [1.8, &"flick"], [1.6, &"slam"], [1.8, &"rain"], [1.6, &"breathe"]],
			]
			plan = sets[cycle % sets.size()]
		2:
			var sets := [
				[[0.2, &"rain"], [1.2, &"slam"], [1.4, &"sweep"], [1.6, &"flick"], [1.0, &"slam"], [1.4, &"breathe"]],
				[[0.2, &"flick"], [1.0, &"slam"], [1.4, &"rain"], [1.4, &"sweep"], [1.6, &"slam"], [1.4, &"breathe"]],
			]
			plan = sets[cycle % sets.size()]
		3:
			var sets := [
				[[0.2, &"slam"], [1.0, &"slam"], [1.6, &"flick"], [1.0, &"sweep"], [2.2, &"hammer"], [2.0, &"breathe"]],
				[[0.2, &"hammer"], [2.0, &"flick"], [0.7, &"flick"], [1.6, &"slam"], [1.0, &"sweep"], [2.2, &"breathe"]],
			]
			plan = sets[cycle % sets.size()]


## Starts a move. False when it has to wait for an arm.
func _go(move: StringName) -> bool:
	match move:
		&"slam", &"sweep", &"flick":
			var a := _arm()
			if a == null:
				return false
			a.pace = tempo()
			a.stay = [1.5, 1.3, 1.0][phase - 1]
			a.chips = [6, 8, 8][phase - 1]
			match move:
				&"slam": a.slam(1 if phase == 1 else 2)
				&"sweep": a.sweep(1 if phase == 1 else 2)
				&"flick":
					a.flick([0, 1, 1][phase - 1], columns, [5, 6, 7][phase - 1])
					boulders.append(a.boulder)
		&"hammer":
			if arms.any(func(a: AtlasArm) -> bool: return not a.idle()):
				return false
			var r := ground().grow(-AtlasArm.HAMMER)
			var at := lead(0.2).clamp(Vector2(r.position.x, r.position.y + 50.0), r.end)
			_hammer_at = at
			_fists = 0
			for a in arms:
				a.pace = tempo()
				a.stay = 1.4
				a.hammer(at)
			warning = world.fx.warn_circle(at, AtlasArm.HAMMER, (0.55 + 0.8) / tempo() + 0.1)
			Sfx.play(&"thunk", 0.05, -2.0, 0.4)
		&"rain":
			_rain()
		&"breathe":
			if arms.any(func(a: AtlasArm) -> bool: return not a.idle()):
				return false
			sigh = [2.8, 2.5, 2.2][phase - 1]  # nothing falls and nothing strikes: the time to go for a plate
			Sfx.play(&"sleeper_breath", 0.05, -6.0, 1.3)
			world.fx.bubbles(global_position + Vector2(0, 10), 14)
	return true


## An arm that is free, usually the one nearer the diver. Only in the last phase does he send both.
func _arm() -> AtlasArm:
	var free := arms.filter(func(a: AtlasArm) -> bool: return a.idle())
	if free.is_empty() or (free.size() < 2 and phase < 3):
		return null
	var x := world.player.global_position.x - top().x
	free.sort_custom(func(a: AtlasArm, b: AtlasArm) -> bool: return a.side * x > b.side * x)
	return free[0] if randf() < 0.8 else free[-1]


## Both fists come down together, so the second one to land strikes the blow.
func hammered() -> void:
	_fists += 1
	if _fists < 2:
		return
	Sfx.play(&"atlas_slam", 0.0, 1.0, 0.85)
	world.shake(7.0)
	world.fx.ring(_hammer_at, AtlasArm.HAMMER + 12.0, Art.CREAM, 0.35, 5.0)
	world.fx.ring(_hammer_at, AtlasArm.HAMMER * 1.8, Color(Art.SILVER, 0.6), 0.5, 2.0)
	world.hurt_player_circle(_hammer_at, AtlasArm.HAMMER - 2.0, title)
	world.bullets.ring(&"shot", _hammer_at, 10, 84.0, randf() * TAU, {source = title, life = 3.2, radius = 3.0})


## He shrugs, and a row of panes comes down across the floor, one after another.
func _rain() -> void:
	var r := ground().grow(-22.0)
	var y := clampf(world.player.global_position.y + randf_range(-16.0, 16.0), r.position.y + 76.0, r.end.y)
	var way := 1.0 if randf() < 0.5 else -1.0
	var n := int(r.size.x / 50.0) + 1
	for i in n:
		var x := r.get_center().x + way * (i - (n - 1) / 2.0) * 50.0
		dome.drop(Vector2(x, y + (13.0 if i % 2 else -13.0)), i * 0.13, 1.05)
	Sfx.play(&"dome_groan", 0.04, 0.0, 1.25)
	world.shake(3.0)


## A column pushing in shakes loose what is above the diver: that is the price of it.
func _shudder() -> void:
	if sigh > 0.0:
		return
	world.shake(2.0)
	for i in 1 + phase:
		var at := world.player.global_position + Vector2.from_angle(randf() * TAU) * (randf_range(0.0, 12.0) if i == 0 else randf_range(48.0, 80.0))
		dome.drop(at, 0.15 * i)


## How badly the dome sags this moment. Every column under it takes a quarter of that away.
func _sag() -> void:
	var amount := 0.0
	if state == &"fight" and sigh <= 0.0:
		amount = 1.4 if phase == 3 else (2.0 if one_armed() else 0.0)
	dome.most = 1 if phase == 1 else 2
	dome.sag = amount * (1.0 - columns.standing() * 0.25) * tempo()


func _striking_at(at: Vector2) -> bool:
	if is_instance_valid(warning) and world.fx._shapes.has(warning) and warning.a.distance_to(at) < warning.radius + 26.0:
		return true
	return arms.any(func(a: AtlasArm) -> bool: return a.busy_at(at))


# ------------------------------------------------------------------- the load comes off
func _column_up(standing: int) -> void:
	look.flare()
	if standing < AtlasColumns.PLACES.size():
		world.fx.text(top() + Vector2(0, 104), "%d of 3" % standing, Art.GOLD, 10, 1.1)
		return
	if state != &"fight" or changing():
		return
	topples += 1
	plan.clear()
	sigh = 0.0
	columns.working = false
	_call_off()
	enter(&"slump", FALL)
	attacking = false
	for a in arms:
		a.pace = 1.0
		a.go_limp(top() + Vector2(a.side * 78.0, 92.0))
	Sfx.play(&"atlas_slump", 0.0, 2.0)
	world.hitstop(0.12)
	world.fx.text(top() + Vector2(0, 160), "THE LOAD IS OFF", Art.GOLD, 20, 1.4)
	world.fx.ring(top() + Vector2(0, 30), 180.0, Art.GOLD, 0.6, 5.0)


## Everything he has under way.
func _call_off() -> void:
	world.fx.cancel(warning)
	dome.clear()
	for b in boulders:
		if is_instance_valid(b):
			b.shatter(0)
	boulders.clear()
	world.bullets.clear()


func _floored() -> void:
	enter(&"open", DOWN[phase - 1])
	world.shake(7.0)
	world.fx.ring(global_position, 60.0, Art.CREAM, 0.35, 5.0)
	world.fx.burst(global_position + Vector2(0, 20), Art.CREAM, 26, 170.0)
	world.ambience.ripple(global_position, 1.4)


func _get_up() -> void:
	enter(&"rise", RISE)
	warning = world.fx.warn_circle(top() + Vector2(0, 86), SWEPT, RISE)
	Sfx.play(&"dome_groan", 0.0, 0.0, 1.3)
	for a in arms:
		a.let_go()


func _risen() -> void:
	var at := top() + Vector2(0, 86)
	world.shake(5.0)
	world.fx.ring(at, SWEPT + 6.0, Art.CREAM, 0.3, 4.0)
	world.fx.burst(at, Art.CREAM, 18, 180.0)
	if world.hurt_player_circle(at, SWEPT - 2.0, title):
		world.player.velocity = at.direction_to(world.player.global_position) * 300.0
	Sfx.play(&"thunk", 0.0, 2.0, 0.5)
	columns.give_out(phase == 3)
	columns.working = true
	enter(&"fight", 0.8)


# --------------------------------------------------------------- a part of the dome falls
func on_phase(n: int) -> void:
	scene = 0.0
	_done.clear()
	plan.clear()
	cycle = -1
	sigh = 0.0
	gone = true
	attacking = false
	_call_off()
	columns.give_out(false)
	columns.working = false
	columns.phase = n
	enter(&"fight", 0.0)
	for a in arms:
		a.let_go()
	world.shake(6.0)
	world.hitstop(0.15)
	Sfx.play(&"dome_groan", 0.0, 3.0)
	dome.groan(n - 2, COLLAPSE)
	world.fx.text(top() + Vector2(0, 100), "The dome!", Art.CORAL, 20, 1.4)


func _once(what: StringName, when: float, clock: float) -> bool:
	if clock < when or _done.has(what):
		return false
	_done[what] = true
	return true


func _lose_a_part() -> void:
	world.shake(1.0 + scene)
	dome.sag = 0.0
	if scene < COLLAPSE + 0.7:
		return
	scene = -1.0
	_done.clear()
	gone = false
	columns.working = true
	plan = [[0.6, &"rain"], [1.5, &"slam"], [1.4, &"sweep"], [1.4, &"flick"], [1.4, &"breathe"]]
	if phase == 3:
		plan = [[0.6, &"hammer"], [2.2, &"slam"], [0.9, &"slam"], [1.4, &"flick"], [1.8, &"breathe"]]
		world.fx.text(top() + Vector2(0, 88), "Both hands free", Art.CORAL, 10, 1.4)
	timer = plan[0][0]


# -------------------------------------------------------------------- where he is
func _place() -> void:
	var lean := AtlasLook.LEAN if phase == 3 and not changing() and state != &"rise" else 0.0
	var up := top() + Vector2(lean, 44)
	var low := top() + Vector2(0, 88)
	match state:
		&"slump":
			var k := clampf(1.0 - timer / FALL, 0.0, 1.0)
			global_position = global_position.lerp(low, k * k * k)
		&"open":
			global_position = low
		&"rise":
			global_position = low.lerp(up, smoothstep(0.3, 1.0, 1.0 - timer / RISE))
		_:
			global_position = global_position.move_toward(up, 3.0)
	radius = 29.0 if state == &"open" else 25.0


func can_shrug() -> bool:
	return state == &"fight" and not changing()


## Pushes the diver out from under his head, and only then.
func _make_room() -> void:
	if lies():
		super()


func hurt(hit: Hit) -> bool:
	if changing() or gone:
		return false
	if lies():
		hit.damage *= OPEN
	else:
		hit.damage *= maxf(TOUGH, 0.7 if hit.kind == &"whale" else 0.0)
	return super(hit)


## Damage passed on by an arm.
func drain(hit: Hit) -> void:
	if changing() or gone:
		return
	hp -= hit.damage
	_flash = maxf(_flash, 0.12)
	if hp <= 0.0:
		die(hit)
	else:
		check_phase()


# ----------------------------------------------------------------------- the end
## Nobody dies here. He looks up, sets the dome on the columns, walks aside and sits down.
func die(hit: Hit) -> void:
	if dying >= 0.0:
		return
	_call_off()
	_done.clear()
	super(hit)
	_final = Hit.new(&"pit", 0.0)  # no blood on the floor
	scene = -1.0
	state = &"fight"
	for a in arms:
		a.let_go()
	columns.rise_for_good()


func go_down(dt: float) -> void:
	var t := dying
	var mid := top()
	if sprite.visible:
		global_position = global_position.move_toward(mid + Vector2(look.shift, 44), dt * 90.0)
	if t > 2.0 and t < 3.0:
		look.gone_up = smoothstep(2.0, 3.0, t)
	if _once(&"set", 2.6, t):
		Sfx.play(&"thunk", 0.0, 2.0, 0.45)
		world.shake(4.0)
		for c in columns.list:
			world.fx.ring(c.at + Vector2(0, -AtlasColumns.TALL), 26.0, Art.GOLD, 0.5, 3.0)
		world.fx.ring(mid + Vector2(0, 20), 240.0, Color("b8efe2"), 1.0, 4.0)
	if _once(&"hands", 3.0, t):
		for a in arms:
			a.leave()
		arms.clear()
		_seat = _find_seat(world)
	if t > 3.2:
		look.shift = _seat * smoothstep(3.2, 4.4, t)
	for i in 2:
		if _once(StringName("step%d" % i), 3.7 + i * 0.5, t) and _seat != 0.0:
			world.shake(2.5)
			Sfx.play(&"boss_slam", 0.05, -8.0, 0.7)
	if _once(&"sit", 4.5, t):
		_sit_down()
	if _once(&"voice", 6.0, t):
		world.shake(2.5)
		world.set_gloom(0.35, 0.5)
		Sfx.play(&"sleeper_breath", 0.0, 2.0, 0.55)
		world.fx.text(top() + Vector2(0, 104), "Who let them in?", Color("6fcfc8"), 20, 2.6)
	if _once(&"light", 7.2, t):
		world.set_gloom(0.0, 1.0)


## Out of the way of the hatches.
static func _find_seat(w: World) -> float:
	for x: float in SEATS:
		if w.doors.all(func(d: Door) -> bool: return absf(d.position.x - _top(w).x - x) > 54.0):
			return x
	return SEATS[1]


static func _seated(w: World, x: float) -> Sprite2D:
	var s := Art.sprite("atlas_sit")
	s.position = _top(w) + Vector2(x, 80)
	s.offset = Vector2(0, -52)
	w._actors.add_child(s)
	return s


## His hall as it was in the end, for a diver who comes back to it: the columns up, the rubble, and him sitting there.
static func put_back(w: World) -> void:
	AtlasColumns.install(w, _top(w)).stand_for_good()
	var ruins := AtlasDome.install(w, "Atlas")
	for part: Array in AtlasDome.PARTS.slice(0, w.remains.get("phase", 3) - 1):
		for q: Rect2i in part:
			ruins.pile(q)
	var x := _find_seat(w)
	_seated(w, x)
	_shut(w, x, REST_SIZE, [])


func _sit_down() -> void:
	var s := _seated(world, _seat)
	sprite.visible = false
	look.stand.visible = false
	_take_ground(_seat, REST_SIZE)
	global_position = top() + Vector2(_seat, 76)
	world.shake(3.0)
	world.fx.burst(s.position, Art.CREAM, 20, 110.0)
	Sfx.play(&"atlas_rest", 0.0, 2.0)


func on_death() -> void:
	world.remains = {phase = phase}
	look.remove()


func tick(dt: float) -> void:
	super(dt)
	if dead:
		return
	for i in range(boulders.size() - 1, -1, -1):
		if not is_instance_valid(boulders[i]) or boulders[i].gone:
			boulders.remove_at(i)
		else:
			boulders[i].tick(dt)
	look.tick(dt)


# -------------------------------------------------------------------- looks
func _paint() -> void:
	super()
	sprite.scale = Vector2.ONE
	sprite.offset = Vector2(0, -8 if lies() else -30)
	if dying >= 0.0:
		sprite.frame = STRAIN if dying < 0.9 else (UP if dying < 3.2 else REST)
	elif lies():
		sprite.frame = SLUMPED
	else:
		sprite.frame = STRAIN if one_armed() or changing() or state == &"rise" else WEARY
	sprite.position.y = 0.0
	if not lies():
		sprite.position.y = roundf(look.press + sin(age * 1.4))
		if sprite.frame == STRAIN and dying < 0.0:
			sprite.position.x += roundf(sin(age * 31.0) * 0.6)
	look.paint(_flash)
	queue_redraw()


func _draw() -> void:
	if not lies():
		return
	draw_set_transform(Vector2(0, 26), 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, 34.0, Color(Art.INK, 0.4))
	draw_set_transform(Vector2.ZERO)
	if state == &"open":  # how long he stays down
		var share := clampf(timer / DOWN[phase - 1], 0.0, 1.0)
		draw_rect(Rect2(-24, 46, 48, 5), Color(Art.INK, 0.85))
		draw_rect(Rect2(-23, 47, roundf(46.0 * share), 3), Art.GOLD)


func _move(_motion: Vector2) -> void:
	pass


# ------------------------------------------------------------------- for the bot
func peril(at: Vector2) -> float:
	var d := 0.0
	for a in arms:
		if a.in_bow(at):
			d += 1.7
		elif a.state == &"hover" and a.global_position.distance_to(at) < AtlasArm.BLOW:
			d += 0.6
	for b in boulders:
		if is_instance_valid(b):
			d += b.path.peril(at, AtlasBoulder.PACE, 1.0 if b.rolling else 0.8)
	return d


func advice(p: Player) -> Dictionary:
	var here := p.global_position
	if lies() or state == &"rise":
		var below := global_position + Vector2(clampf(here.x - global_position.x, -60.0, 60.0), 78.0)
		return {at = global_position, stand = below, wait = state == &"rise"}
	if changing():
		return {stand = ground().get_center() + Vector2(0, 40), wait = true}
	var reach: float = Anchor.REACH * Game.ANCHORS[Game.run.anchor].range * (1.0 + 0.2 * Game.run.stacks(&"chain"))
	var c := _next_column(p, reach)
	if c:
		var on := p.anchor.state == Anchor.STUCK and c.plate.pressed
		if on:
			return {at = c.plate.position, stand = here, plant = c.state != AtlasColumns.UP, haul = c.state == AtlasColumns.UP, must = true, pull = 0.3}
		var gap := here.distance_to(c.plate.position)
		var clear := world.room.line_clear(here, c.plate.position)
		return {at = c.plate.position, stand = _stand_for(c, here, reach), must = true, pull = 1.5, wait = gap < reach * 0.56 or gap > reach * 0.97 or not clear}
	for a in arms:
		if a.state == AtlasArm.STUCK and a.global_position.distance_to(here) < 170.0:
			return {at = a.global_position, stand = a.global_position + a.global_position.direction_to(here) * 84.0}
	var chin := top() + Vector2(0, 78)
	return {at = chin, stand = chin + Vector2(clampf(here.x - chin.x, -50.0, 50.0), 76.0)}


## The plate to go for: the one being worked, or the one that takes the fewest steps.
func _next_column(p: Player, reach: float) -> AtlasColumns.Column:
	var best: AtlasColumns.Column = null
	var least := INF
	for c in columns.list:
		if c.plate.pressed and c.state != AtlasColumns.SPENT:
			return c
		var far := _stand_for(c, p.global_position, reach).distance_to(p.global_position)
		if c.state == AtlasColumns.DOWN and far < least:
			least = far
			best = c
	if columns.list.any(func(c: AtlasColumns.Column) -> bool: return c.state == AtlasColumns.SPENT and c.left > 5.0):
		return null  # not all three of them in time
	return best


## Somewhere the plate lies in the second half of a throw, with nothing in between.
func _stand_for(c: AtlasColumns.Column, here: Vector2, reach: float) -> Vector2:
	var best := here
	var least := INF
	for i in 24:
		var at := c.plate.position + Vector2.from_angle(i * TAU / 24.0) * minf(reach * 0.76, 170.0)
		if world.room.fits(at, 7.0) and world.room.line_clear(at, c.plate.position) and at.distance_to(here) < least:
			least = at.distance_to(here)
			best = at
	return best
