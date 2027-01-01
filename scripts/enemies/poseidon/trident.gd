class_name KingTrident
extends Cargo
## Poseidon's trident once it has left his hand. Stuck in the floor it can be hooked, and then it is a tug of war:
## he heaves, he draws breath, and a haul only counts while he draws breath. Enough of those tear it loose.

enum { OUT, STUCK, LOOSE, HOME }

const OUT_SPEED := 640.0
const HOME_SPEED := 560.0
const HOME_TELL := 0.85  ## warning before it flies back to him
const LENGTH := 52.0  ## from its middle to the points
const HEAVE := 0.8  ## how long he pulls
const BREATH := 0.62  ## and rests: the moment to haul
const STEP := 30.0  ## what a good haul wins
const LOSS := 16.0  ## and what one of his heaves takes back
const TOW := 62.0  ## how fast a heave drags the diver along
const LONGEST := 9.0  ## seconds after which he wins it anyway, so that it can't be held for ever
const LEASH := 152.0  ## the chain gives no more than this while it is hooked

var king: Poseidon
var state := OUT
var dir := Vector2.RIGHT  ## the way it points
var need := 3  ## good hauls it takes
var won := 0
var heaving := true
var beat := 0.0  ## seconds left of this heave or breath
var idle := 0.0  ## seconds it has stood there, hooked or not
var _to := Vector2.ZERO
var _tell := 0.0
var _pulled := false  ## this breath has had its haul
var _slipped := false  ## and this heave its mistake
var _tugged := 0.0  ## seconds on the hook
var _slide := Vector2.ZERO  ## distance still to go
var _spin := 0.0
var _high := 0.0  ## how far off the floor
var _age := 0.0
var _mark: Fx.Mark
var sprite: Sprite2D
var marks := Node2D.new()  ## pips and arrows, over everything


func _init() -> void:
	heavy = true
	radius = 14.0
	sprite = Art.sprite("poseidon_trident", 1, false, false)
	add_child(sprite)
	marks.material = Art.unlit()
	marks.z_index = 6
	marks.draw.connect(_draw_marks)
	add_child(marks)


## Leaves his hand for `to`.
func launch(who: Poseidon, from: Vector2, to: Vector2, pulls: int) -> void:
	king = who
	need = pulls
	_to = to
	dir = from.direction_to(to)
	_high = 26.0
	king.world.terrain.add_cargo(self, from)
	_pose()
	Sfx.play(&"trident_throw", 0.03)


func in_floor() -> bool:
	return state == STUCK


func tugging() -> bool:
	return state == STUCK and hooked


## He has it: right at his feet, or held on to for too long without winning.
func lost() -> bool:
	return tugging() and heaving and (position.distance_to(king.global_position) < 40.0 or _tugged > LONGEST)


## The haul that counts, for the marks, the sound and the test bot.
func slack() -> bool:
	return tugging() and not heaving and not _pulled


func can_hook() -> bool:
	return state == STUCK and not hooked and not gone


## The attack button while it is hooked. Only a tear lets the anchor come home.
func resists() -> bool:
	if state != STUCK:
		return false
	var hand := world.player.global_position
	if not slack():
		if heaving and not _slipped:  # against him: it slips, and he gets a longer pull out of it
			_slipped = true
			beat += 0.25
			Sfx.play(&"block", 0.05, -4.0, 0.7)
			world.fx.burst(position, Art.CORAL, 5, 80.0)
		return true
	_pulled = true
	won += 1
	beat = minf(beat, 0.2)
	world.shake(3.0)
	world.hitstop(0.05)
	world.fx.burst(position, Art.GOLD, 14, 150.0)
	world.fx.ring(position, 26.0, Art.GOLD, 0.25, 3.0)
	if won < need:
		_slide = position.direction_to(hand) * STEP
		Sfx.play(&"box_drag", 0.05, 2.0, 1.0 + 0.12 * won)
		return true
	king.torn_away.call_deferred()
	_let_go()
	return false


func _let_go() -> void:
	if hooked:
		hooked = false
		world.player.anchor.cargo = null


## Past the diver and down onto the floor.
func fly_loose() -> void:
	var hand := world.player.global_position
	state = LOOSE
	_slide = Vector2.ZERO
	var way := position.direction_to(hand)
	_to = position
	for reach: float in [190.0, 150.0, 110.0, 70.0, 40.0]:
		var at := position + way * reach
		if world.room.rect.grow(-40.0).has_point(at) and world.room.fits(at, 10.0):
			_to = at
			break
	Sfx.play(&"trident_haul", 0.0, 2.0)


## He wants it back. The way it will come is marked first.
func call_home(tell := HOME_TELL) -> void:
	if state == HOME:
		return
	_let_go()
	state = HOME
	_tell = tell
	_mark = world.fx.warn_line(position, king.grip(), 22.0, tell)


## Straight back at him, points first: the end.
func run_him_through() -> void:
	_let_go()
	state = HOME
	_tell = 0.0


func vanish() -> void:
	_let_go()
	world.fx.cancel(_mark)
	gone = true


func tick(dt: float) -> void:
	_age += dt
	match state:
		OUT: _fly_out(dt)
		STUCK: _stand(dt)
		LOOSE: _tumble(dt)
		HOME: _fly_home(dt)
	if not gone:
		_pose()
		queue_redraw()
		marks.queue_redraw()


func _fly_out(dt: float) -> void:
	var before := position
	position = position.move_toward(_to, OUT_SPEED * dt)
	_high = move_toward(_high, 10.0, 60.0 * dt)
	world.hurt_player_segment(before, position, 9.0, king.title)
	world.fx.burst(position - Vector2(0, _high), Art.GOLD, 1, 30.0, {life = 0.3})
	if position == _to:
		state = STUCK
		idle = 0.0
		_high = 0.0
		world.shake(4.0)
		world.fx.ring(position, 34.0, Art.GOLD, 0.3, 3.0)
		world.fx.burst(position, Art.FOAM, 18, 170.0)
		world.hurt_player_circle(position, 20.0, king.title)
		king.landed(position)
		Sfx.play(&"trident_stick", 0.03)


func _stand(dt: float) -> void:
	idle += dt
	if not hooked:
		won = 0
		_tugged = 0.0
		beat = HEAVE * 0.75  # the first heave is a short one
		heaving = true
		_slide = Vector2.ZERO
		return
	var p := world.player
	p.snared = true  # the chain is busy: the dodge button rolls
	_tugged += dt
	beat -= dt
	if beat <= 0.0:
		heaving = not heaving
		_pulled = false
		_slipped = false
		beat = (HEAVE if heaving else BREATH) / king.tug_pace()
		if heaving:
			_slide = position.direction_to(king.global_position) * LOSS
			Sfx.play(&"creak", 0.05, -6.0, 1.4)
		else:
			Sfx.play(&"skill_ready", 0.0, 4.0)
	var step := _slide.limit_length(maxf(30.0, _slide.length() * 7.0) * dt)
	_slide -= step
	if not world.room.solid_at(position + step + step.normalized() * 8.0):
		position += step
	var to_it := p.global_position.direction_to(position)
	var far := p.global_position.distance_to(position)
	var tow := TOW * float(heaving and far > 46.0) + maxf(0.0, far - LEASH) * 6.0
	if tow > 0.0 and not world.room.pit_at(p.global_position + to_it * 20.0):
		p.shove += to_it * tow


func _tumble(dt: float) -> void:
	if position == _to:
		return
	var far := position.distance_to(_to)
	position = position.move_toward(_to, maxf(90.0, far * 5.0) * dt)
	_spin += dt * 16.0
	_high = minf(30.0, far * 0.5)
	if position == _to:
		_spin = 0.3
		_high = 0.0
		Sfx.play(&"clank")
		world.fx.burst(position, Art.GOLD, 10, 120.0)


func _fly_home(dt: float) -> void:
	var goal := king.grip()
	if _tell > 0.0:
		_tell -= dt
		if _mark:
			_mark.a = position
			_mark.b = goal
		return
	var before := position
	dir = position.direction_to(goal)
	_high = move_toward(_high, 22.0, 120.0 * dt)
	position = position.move_toward(goal, HOME_SPEED * dt)
	if not king.finished():
		world.hurt_player_segment(before, position, 8.0, king.title)
	world.fx.burst(position - Vector2(0, _high), Art.CORAL, 1, 30.0, {life = 0.3})
	if position == goal:
		gone = true
		king.caught_it()


# ---------------------------------------------------------------------- looks
func _pose() -> void:
	sprite.scale = Vector2.ONE
	match state:
		OUT:
			sprite.rotation = dir.angle()
			sprite.position = -dir * LENGTH * 0.5 - Vector2(0, _high)
		STUCK:
			var lean := 0.42 * (1.0 if dir.x >= 0.0 else -1.0)
			var toward := 0.0
			if tugging():
				var to: Vector2 = king.global_position if heaving else world.player.global_position
				toward = clampf((to.x - position.x) * 0.01, -0.3, 0.3) + sin(_age * 45.0) * (0.03 if heaving else 0.0)
			var a := PI / 2.0 - lean - toward
			sprite.rotation = a
			sprite.position = -Vector2.from_angle(a) * (LENGTH - 7.0)
			var hum := sin(_age * 50.0) * maxf(0.0, 0.5 - idle) * 6.0
			sprite.position.x += hum
		LOOSE:
			sprite.rotation = _spin
			sprite.position = Vector2(0, -_high - 3.0)
		HOME:
			if _tell > 0.0:
				sprite.position = Vector2(sin(_age * 60.0), -LENGTH * 0.6)
				sprite.rotation = lerp_angle(sprite.rotation, position.angle_to_point(king.grip()), 0.12)
			else:
				sprite.rotation = dir.angle()
				sprite.position = -dir * LENGTH * 0.5 - Vector2(0, _high)


func _draw() -> void:
	draw_set_transform(Vector2(0, 2), 0.0, Vector2(1.0, 0.42))
	draw_circle(Vector2.ZERO, 13.0, Color(Art.INK, 0.4))
	draw_set_transform(Vector2.ZERO)


## What the diver has to read: whose turn it is, how long it lasts, and how many hauls are left.
func _draw_marks() -> void:
	if state != STUCK or king.dying >= 0.0:
		return
	if not hooked:  # hook me
		var r := 17.0 + sin(_age * 7.0) * 2.5
		marks.draw_arc(Vector2.ZERO, r, 0.0, TAU, 28, Color(Art.INK, 0.7), 4.0)
		marks.draw_arc(Vector2.ZERO, r, 0.0, TAU, 28, Art.GOLD, 2.0)
		return
	var tone := Art.GOLD if slack() else (Art.CORAL if heaving else Art.SILVER)
	var part := clampf(beat / ((HEAVE if heaving else BREATH) / king.tug_pace()), 0.0, 1.0)
	marks.draw_arc(Vector2.ZERO, 20.0, 0.0, TAU, 32, Color(Art.INK, 0.7), 5.0)
	marks.draw_arc(Vector2.ZERO, 20.0, -PI / 2.0, -PI / 2.0 + TAU * part, 32, tone, 3.0)
	# arrows on the floor: toward him while he pulls, toward the diver when it is their turn
	var to := king.global_position if heaving else world.player.global_position
	var way := position.direction_to(to)
	var side := way.orthogonal()
	for i in 3:
		var k := fposmod(_age * 2.2 + i / 3.0, 1.0)
		var at := way * (26.0 + k * 26.0)
		var a := sin(k * PI)
		marks.draw_colored_polygon(PackedVector2Array([at - side * 7.0, at + way * 7.0, at + side * 7.0, at + way * 2.0]), Color(tone, a))
	for i in need:
		var c := Vector2((i - (need - 1) / 2.0) * 13.0, -118.0 if king.tall() else -112.0).round()
		var s := 5.0
		marks.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s - 1), c + Vector2(s + 1, 0), c + Vector2(0, s + 1), c + Vector2(-s - 1, 0)]), Art.INK)
		marks.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s + 1), c + Vector2(s - 1, 0), c + Vector2(0, s - 1), c + Vector2(-s + 1, 0)]), Art.GOLD if i < won else Color("22365c"))
	if slack():
		var f := world.fx.font
		var w := f.get_string_size("Haul!", HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		var at := Vector2(-w / 2.0, -122.0 - absf(sin(_age * 14.0)) * 3.0).round()
		for d: Vector2 in [Vector2(2, 0), Vector2(-2, 0), Vector2(0, 2), Vector2(0, -2)]:
			marks.draw_string(f, at + d, "Haul!", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Art.INK)
		marks.draw_string(f, at, "Haul!", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Art.GOLD)
