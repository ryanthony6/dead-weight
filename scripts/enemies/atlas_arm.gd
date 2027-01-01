class_name AtlasArm
extends Enemy
## One arm of Atlas. It holds up the dome until he sends it down: it slams, sweeps along a bow round his shoulder, or flicks a boulder.
## It has no health of its own; what hurts it hurts him, a little.

const LIFT := 74.0  ## how high it hangs before a slam
const BLOW := 31.0  ## radius of a slam
const HAMMER := 50.0  ## of both fists together
const BAND := 42.0  ## width of a sweep
const SHOULDER := Vector2(62, 14)  ## from the middle of the north edge
const HOLDS := Vector2(90, 0)
const SWING := 0.95  ## half the angle a sweep covers
const RAKE := 235.0  ## px/s along the bow

enum { GRIP, OPEN, FIST, FLAT, FLICK }  ## frames of atlas_hand.png

const HOLD := &"hold"
const STUCK := &"stuck"

var head: Boss
var side := 1.0  ## 1 is the arm on the right of the screen
var state := HOLD
var timer := 0.0
var span := 1.0
var high := 0.0
var pace := 1.0
var stay := 1.4  ## how long the fist lies there after a blow
var chips := 0  ## splinters thrown up by a blow
var again := 0  ## blows left after this one
var back := 0  ## and sweeps
var boulder: AtlasBoulder

var _from := Vector2.ZERO
var _lift_to := Vector2.ZERO
var _then := &""
var _mark: Fx.Mark
var _bow: Array[float] = [0.0, 0.0, 0.0]  ## radius, first angle, last angle of a sweep
var _aim := Vector2.ZERO
var _along := 0.0
var _limb := CanvasGroup.new()  ## the arm itself, under all marks on the floor
var _floor := Node2D.new()  ## the bow it will sweep


func ready_up() -> void:
	title = "Atlas"
	max_hp = 1.0
	radius = 23.0
	weight = 5000.0
	touch = false
	flying = true
	pearls = 0
	gone = true
	collision_mask = 0
	set_sprite("atlas_hand", 5, Vector2(0, -14))


func begin(owner_head: Boss, which: float) -> void:
	head = owner_head
	side = which
	sprite.flip_h = side < 0.0
	global_position = home()
	var bones := Node2D.new()
	bones.draw.connect(_draw_limb.bind(bones))
	_limb.add_child(bones)
	world._stage.add_child(_limb)
	world._stage.move_child(_limb, world.fx.floor_layer.get_index())
	_floor.material = Art.unlit()
	_floor.draw.connect(_draw_bow)
	world.fx.floor_layer.add_child(_floor)


func _exit_tree() -> void:
	for n: Node in [_limb, _floor]:
		if is_instance_valid(n):
			n.queue_free()


func idle() -> bool:
	return state == HOLD


func top() -> Vector2:
	return head.call(&"top")


func home() -> Vector2:
	return top() + Vector2(HOLDS.x * side, HOLDS.y) + (head.call(&"strain") as Vector2)


func shoulder() -> Vector2:
	return top() + Vector2(SHOULDER.x * side, SHOULDER.y) + (head.call(&"strain") as Vector2)


func _enter(next: StringName, seconds: float) -> void:
	state = next
	span = maxf(seconds / pace, 0.01)
	timer = span


func progress() -> float:
	return clampf(1.0 - timer / span, 0.0, 1.0)


# ------------------------------------------------------------------- orders
## Follows the diver from above, stops, comes down. `times` blows in a row.
func slam(times := 1) -> void:
	again = times - 1
	_rise_to(_on_floor(world.player.global_position), &"hover", 0.45)


## Half of a blow with both fists. The head draws the mark and deals it out.
func hammer(at: Vector2) -> void:
	_rise_to(at + Vector2(side * 24.0, 0), &"join", 0.55)


## Along a bow round his shoulder, through where the diver stands.
func sweep(times := 1) -> void:
	back = times - 1
	var s := shoulder()
	var to := world.player.global_position - s
	var r := clampf(to.length(), 84.0, 230.0)
	var mid := to.angle()
	var way := side if randf() < 0.7 else -side  # from outside in, mostly
	_lay_bow(r, mid - SWING * way, mid + SWING * way)
	_rise_to(_bow_at(0.0), &"lay", 0.5)


## Picks something up and takes aim.
func flick(bounces: int, columns: AtlasColumns, splinters: int) -> void:
	var at := world.room.nearest_fit(top() + Vector2(side * 118.0, 34.0), AtlasBoulder.SIZE + 3.0)
	boulder = AtlasBoulder.ready_at(world, at, head.lead(0.25), bounces, columns, title)
	boulder.chips = splinters
	_rise_to(at + Vector2(0, -8), &"cock", 0.4)


func let_go() -> void:
	_stop_marks()
	if state == HOLD:
		return
	_from = global_position
	_enter(&"home", 0.5)


## The load is off and so is he: both arms drop where they are.
func go_limp(at: Vector2) -> void:
	_stop_marks()
	_from = global_position
	_lift_to = at
	_enter(&"limp", 0.9 * pace)


func _stop_marks() -> void:
	world.fx.cancel(_mark)
	again = 0
	back = 0
	_bow[0] = 0.0
	if is_instance_valid(boulder) and not boulder.rolling:
		boulder.shatter(0)
	boulder = null


func _rise_to(at: Vector2, then: StringName, seconds: float) -> void:
	_from = global_position
	_lift_to = at
	_then = then
	_enter(&"lift", seconds)
	squash(-0.15)


# -------------------------------------------------------------------- moving
func think(dt: float) -> void:
	timer -= dt
	velocity = Vector2.ZERO
	var k := progress()
	attacking = state in [&"drop", &"sweep"]
	match state:
		HOLD:
			sprite.frame = GRIP
			high = 0.0
			global_position = home()
		&"lift":
			sprite.frame = {&"lay": FLAT, &"cock": FLICK}.get(_then, OPEN)
			high = LIFT * ease(k, 0.45) * (0.45 if _then in [&"lay", &"cock"] else 1.0)
			global_position = _from.lerp(_lift_to, smoothstep(0.0, 1.0, k))
			if timer <= 0.0:
				_lifted()
		&"hover":
			sprite.frame = OPEN if k < 0.6 else FIST
			high = LIFT + sin(age * 9.0) * 2.0
			var want := world.player.global_position + world.player.velocity * 0.12
			global_position = global_position.move_toward(_on_floor(want), 170.0 * pace * dt)
			if timer <= 0.0:
				_poise(0.6)
		&"poise", &"join":
			sprite.frame = FIST
			high = LIFT + 10.0 * sin(k * PI * 0.5)
			if timer <= 0.0:
				_enter(&"drop", 0.1 * pace)
		&"drop":
			sprite.frame = FIST
			high = LIFT * (1.0 - k)
			if timer <= 0.0:
				_land()
		&"lay":  # on its edge, at the end of the bow
			sprite.frame = FLAT
			high = 30.0 * (1.0 - smoothstep(0.0, 0.35, k))
			if timer <= 0.0:
				_along = 0.0
				_enter(&"sweep", 9.0)
				Sfx.play(&"hand_rake", 0.05, 0.0, 0.85)
		&"sweep":
			_sweep(dt)
		&"cock":
			sprite.frame = FLICK
			high = 8.0 + sin(age * 40.0) * k
			if is_instance_valid(boulder):
				boulder.path.fill = k
			if timer <= 0.0:
				sprite.frame = OPEN
				if is_instance_valid(boulder):
					boulder.let_go()
					Sfx.play(&"atlas_flick")
					world.shake(2.0)
					world.fx.burst(global_position, Art.CREAM, 12, 140.0)
				boulder = null
				squash(-0.3)
				_enter(&"after", 0.3)
		&"after":
			sprite.frame = OPEN
			if timer <= 0.0:
				let_go()
		STUCK:
			high = 0.0
			sprite.rotation = 0.0
			if timer < 0.35:  # works itself loose
				sprite.offset.x = sin(age * 60.0) * 1.5
			if timer <= 0.0:
				sprite.offset.x = 0.0
				let_go()
		&"limp":
			sprite.frame = OPEN
			high = 40.0 * sin(k * PI)
			global_position = _from.lerp(_lift_to, smoothstep(0.0, 1.0, k))
			if timer <= 0.0:
				high = 0.0
				_enter(&"lying", 99.0)
				world.shake(3.0)
				world.fx.burst(global_position, Art.CREAM, 14, 120.0)
				Sfx.play(&"thunk", 0.1, 0.0, 0.5)
		&"lying":
			high = 0.0
		&"home":
			sprite.frame = OPEN if k < 0.7 else GRIP
			high = 34.0 * sin(k * PI)
			global_position = _from.lerp(home(), smoothstep(0.0, 1.0, k))
			if timer <= 0.0:
				state = HOLD
				world.shake(1.2)
				squash(0.12)
				Sfx.play(&"thunk", 0.1, -8.0, 0.5)
	gone = state in [HOLD, &"home"] or high > 14.0 or head.call(&"changing")


func _on_floor(at: Vector2) -> Vector2:
	var r: Rect2 = head.call(&"ground")
	return at.clamp(r.position + Vector2(18, 72), r.end - Vector2(18, 14))


func _lifted() -> void:
	match _then:
		&"hover":
			_enter(&"hover", 0.5)
		&"join":
			_enter(&"join", 0.8)
		&"lay":
			_enter(&"lay", 0.75)
			world.shake(1.5)
			Sfx.play(&"thunk", 0.05, -2.0, 0.45)
		&"cock":
			_enter(&"cock", 0.75)
			Sfx.play(&"grave", 0.05, -4.0, 1.2)


func _poise(seconds: float) -> void:
	_enter(&"poise", seconds)
	_mark = world.fx.warn_circle(global_position, BLOW, span + 0.1)


func _land() -> void:
	high = 0.0
	squash(0.25)
	world.shake(4.5)
	world.smash_props(global_position, BLOW)
	world.fx.burst(global_position, Art.SILVER, 16, 150.0)
	world.ambience.ripple(global_position, 0.8)
	if _then == &"join":
		head.call(&"hammered")
	else:
		Sfx.play(&"atlas_slam", 0.06, -2.0)
		world.fx.ring(global_position, BLOW + 8.0, Art.CREAM, 0.25, 4.0)
		world.hurt_player_circle(global_position, BLOW - 1.0, title)
		if chips > 0:
			world.bullets.ring(&"shot", global_position, chips, 80.0, randf() * TAU, {source = title, life = 2.6, radius = 3.0})
	sprite.frame = FIST
	if again > 0:
		again -= 1
		_rise_to(_on_floor(world.player.global_position), &"hover", 0.35)
		return
	_enter(STUCK, stay * pace)  # the pause doesn't shrink with the tempo


# -------------------------------------------------------------------- the sweep
func _lay_bow(r: float, from: float, to: float) -> void:
	var inside := func(a: float) -> bool: return (head.call(&"ground") as Rect2).grow(-16.0).has_point(shoulder() + Vector2.from_angle(a) * r)
	var mid := (from + to) / 2.0
	for i in 40:  # no further than the floor goes
		if not inside.call(from):
			from = move_toward(from, mid, 0.05)
		if not inside.call(to):
			to = move_toward(to, mid, 0.05)
	_bow = [r, from, to]


func _bow_at(t: float) -> Vector2:
	return shoulder() + Vector2.from_angle(lerpf(_bow[1], _bow[2], t)) * _bow[0]


func _sweep(dt: float) -> void:
	sprite.frame = FLAT
	high = 0.0
	var long := maxf(_bow[0] * absf(_bow[2] - _bow[1]), 1.0)
	var before := global_position
	_along = minf(1.0, _along + RAKE * pace * dt / long)
	global_position = _bow_at(_along)
	world.hurt_player_segment(before, global_position, BAND * 0.5 - 3.0, title)
	world.smash_props(global_position, 22.0)
	world.shake(1.4)
	if before != global_position:
		world.fx.burst(global_position + Vector2(0, 8), Art.CREAM, 2, 90.0, {dir = global_position.direction_to(before), spread = 1.2})
	var post: AtlasColumns.Column = (head.get(&"columns") as AtlasColumns).met(before, global_position, 12.0)
	if post:  # bronze doesn't give
		world.shake(4.0)
		world.fx.burst(post.at, Art.GOLD, 14, 140.0)
		Sfx.play(&"clank", 0.05, 2.0, 0.6)
		world.fx.text(global_position + Vector2(0, -40), "Ow", Art.GOLD, 10, 0.8)
		_bow[0] = 0.0
		_enter(STUCK, stay * 1.4 * pace)
	elif _along >= 1.0:
		if back > 0:
			back -= 1
			var r := clampf(shoulder().distance_to(world.player.global_position), 84.0, 230.0)
			_lay_bow(r, _bow[2], _bow[1])
			_from = global_position
			_lift_to = _bow_at(0.0)
			_then = &"lay"
			_enter(&"lift", 0.2)
		else:
			_bow[0] = 0.0
			_enter(STUCK, stay * 0.7 * pace)


## Within the bow it is about to sweep, or still has to.
func in_bow(at: Vector2, margin := 9.0) -> bool:
	if _bow[0] <= 0.0 or state not in [&"lift", &"lay", &"sweep"]:
		return false
	var off := at - shoulder()
	if absf(off.length() - _bow[0]) > BAND / 2.0 + margin:
		return false
	var mid := lerp_angle(_bow[1], _bow[2], 0.5)
	return absf(angle_difference(mid, off.angle())) < absf(_bow[2] - _bow[1]) / 2.0 + (BAND / 2.0 + margin) / _bow[0]


## Where a blow is due or a fist lies. No glass there as well.
func busy_at(at: Vector2) -> bool:
	if state in [&"poise", &"drop", STUCK, &"lying", &"limp"] and at.distance_to(global_position) < BLOW + 26.0:
		return true
	if is_instance_valid(boulder) and boulder.path.peril(at, AtlasBoulder.PACE, 3.0) > 0.0:
		return true
	return in_bow(at, 20.0)


# -------------------------------------------------------------------- damage
func hurt(hit: Hit) -> bool:
	if dead or gone or head == null or head.dying >= 0.0:
		return false
	hit.damage *= 0.5 if state == STUCK else 0.25
	fresh = false
	_flash = 0.35
	_squash = 0.08
	world.fx.number(global_position + Vector2(0, -14), hit.damage, Art.GOLD if hit.heave else Art.SILVER)
	head.call(&"drain", hit)
	return true


func die(_hit: Hit) -> void:
	pass  # goes when the head does


func leave() -> void:
	_stop_marks()
	dead = true
	world.enemies.erase(self)
	queue_free()


func _move(_motion: Vector2) -> void:
	pass


# -------------------------------------------------------------------- looks
func _paint() -> void:
	super()
	sprite.position.y = -high
	sprite.offset.y = -18.0 if sprite.frame == GRIP else -14.0
	z_index = 2 if high > 14.0 else 0
	var hides := _covers(world.player.global_position)
	for p in world._pickups:
		hides = hides or _covers(p.position)
	sprite.modulate.a = move_toward(sprite.modulate.a, 0.5 if hides else 1.0, 0.08)
	var over := false  # an arm across a plate goes glassy, so the plate can be read
	for c in (head.get(&"columns") as AtlasColumns).list:
		over = over or near_limb(c.plate.position) < 26.0
	_limb.self_modulate.a = move_toward(_limb.self_modulate.a, 0.55 if over else 1.0, 0.06)
	for n: Node2D in [_limb.get_child(0), _floor]:
		n.queue_redraw()


## Whether something standing at `at` is behind the hand.
func _covers(at: Vector2) -> bool:
	var off := at - global_position + Vector2(0, high)
	return state != HOLD and absf(off.x) < 32.0 and off.y < 2.0 and off.y > -48.0


func near_limb(at: Vector2) -> float:
	return Feature.near_segment(at, shoulder(), _wrist())


func _wrist() -> Vector2:
	if sprite.frame == GRIP:
		return global_position + Vector2(-side * 1.0, 12.0)
	return global_position + sprite.position + Vector2(side * (14.0 if sprite.frame == FLAT else 3.0), -40.0)


## Balls of flesh on a string: shoulder, upper arm, elbow, forearm.
func _draw_limb(on: Node2D) -> void:
	if head == null:
		return
	var a := shoulder()
	var c := _wrist()
	var far := a.distance_to(c)
	var elbow := (a + c) / 2.0 + Vector2(side * clampf(70.0 - far * 0.22, 12.0, 52.0), 18.0 if state == HOLD else -14.0)
	var sheet := Art.tex("atlas_limb")
	var n := int(far / 3.0) + 14
	var spots: Array[Vector2] = []
	for i in n + 1:
		var t := i / float(n)
		spots.append(a.lerp(elbow, t).lerp(elbow.lerp(c, t), t))
	for i in n + 1:
		on.draw_circle(spots[i], 14.6 - 2.6 * i / n, Art.INK)
	for i in n + 1:
		on.draw_texture_rect_region(sheet, Rect2((spots[i] - Vector2(16, 16)).round(), Vector2(32, 32)), Art.cell(sheet, mini(int(i * 5.0 / n), 4), 6))


func _draw_bow() -> void:
	if _bow[0] <= 0.0 or state not in [&"lift", &"lay", &"sweep"]:
		return
	var s := shoulder()
	var k := progress() if state == &"lay" else (1.0 if state == &"sweep" else 0.0)
	var from := lerpf(_bow[1], _bow[2], _along if state == &"sweep" else 0.0)
	_floor.draw_arc(s, _bow[0], from, _bow[2], 40, Color(Art.RED, 0.24), BAND)
	_floor.draw_arc(s, _bow[0], from, _bow[2], 40, Color(Art.RED, 0.32), maxf(1.0, BAND * k))
	for e: float in [-0.5, 0.5]:
		_floor.draw_arc(s, _bow[0] + BAND * e, from, _bow[2], 40, Color(Art.RED, 0.8), 1.0)
	var way := signf(_bow[2] - _bow[1])
	for i in 5:  # which way it goes
		var a := lerpf(from, _bow[2], (i + fmod(age * 1.4, 1.0)) / 5.0)
		var p := s + Vector2.from_angle(a) * _bow[0]
		var on := Vector2.from_angle(a + PI / 2.0 * way)
		var out := Vector2.from_angle(a) * 8.0
		_floor.draw_polyline(PackedVector2Array([p - on * 7.0 + out, p, p - on * 7.0 - out]), Color(Art.RED, 0.9), 2.0)


func _draw() -> void:
	if state == HOLD:
		return
	var near := 1.0 - clampf(high / (LIFT + 10.0), 0.0, 1.0)
	draw_set_transform(Vector2(0, 8), 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, lerpf(16.0, 29.0, near), Color(Art.INK, lerpf(0.25, 0.45, near)))
	draw_set_transform(Vector2.ZERO)
