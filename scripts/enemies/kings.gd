class_name Kings
extends Boss
## Atlantis's second boss is two men. This runs the fight and keeps the only health bar; king.gd is one of them.
## Knock one down and his brother comes to lift him, knock both down and they lie open. Run the tight chain round
## the two of them and they are tied back to back. In the end they share one crown, and whoever wears it can't be hurt.

const GAP := [0.9, 0.6, 0.45]  ## seconds between the start of one's move and the other's, per phase
const OPEN := 3.2  ## seconds they lie there when both are down
const BOTH_TIMES := 2.0  ## damage meanwhile
const TOUCH := 8.0  ## how near the chain has to pass to catch on one of them
const SNAG := 1.6  ## seconds it holds one until it has the other
const BOUND := 3.0
const WARY := 7.0  ## seconds until they fall for it again
const POUR := 2.5  ## how long the younger keeps lightning on the spear
const STAND := 0.55  ## for getting up from the throne
const REIGN := 6.5  ## seconds with the crown on
const PASS := 0.6  ## and in the air between them

var elder: King
var younger: King
var sparks: KingSparks
var one: King  ## who wears the shared crown
var heir: King  ## who gets it next
var wary := 3.0  ## seconds until the chain can catch them
var _since := 0.0  ## the last start of a move
var _joint := 6.0  ## seconds until they may work together again
var _pouring := false  ## the elder is on his way to plant the spear
var _reign := 0.0
var _toss := -1.0  ## seconds the crown is still in the air
var _toss_from := Vector2.ZERO
var _spots: Array[Vector2] = []  ## where they knelt down to die
var _laid: Sprite2D  ## the crown, once they have put it down


func ready_up() -> void:
	title = "the Twin Kings"
	boss = true
	max_hp = 5500.0
	cuts = [0.62, 0.28]
	radius = 1.0
	weight = 900.0
	touch = false
	flying = true
	gone = true  # there is nothing here to hit
	pearls = 30
	death_time = 4.0
	collision_mask = 0
	timer = 0.8
	set_sprite("king_crowns", 3, Vector2.ZERO)
	sprite.frame = 2
	sprite.visible = false
	sparks = KingSparks.install(world)
	var seats := _set_thrones(world)
	for i in 2:
		var k: King = world.spawn(&"king", seats[i] + Vector2(0, 18), {boss = true, no_drop = true, instant = true})
		k.begin(self, i == 0)
		if i == 0:
			elder = k
		else:
			younger = k
	elder.brother = younger
	younger.brother = elder
	position = elder.position
	world.later(0.0, func() -> void: (get_meta("spot") as Node2D).visible = false)  # nobody comes up out of the water here


## Both thrones, each against the wall on its own side.
static func _set_thrones(w: World) -> Array[Vector2]:
	var r := w.room.rect
	var out: Array[Vector2] = []
	for i in 2:
		var seat := Art.sprite("king_throne", 2)
		seat.frame = i
		seat.position = r.position + Vector2(r.size.x * (0.234375 if i == 0 else 0.765625), 32.0)
		seat.offset = Vector2(0, -40)
		w._actors.add_child(seat)
		out.append(seat.position)
	return out


## The crown they shared, on the floor. It stays when the kings are gone.
static func _lay_crown(w: World) -> Sprite2D:
	var s := Art.sprite("king_crowns", 3)
	s.frame = 2
	w.fx.decal_layer.add_child(s)
	return s


## Their hall as they left it, for a diver who comes back to it.
static func put_back(w: World) -> void:
	_set_thrones(w)
	if w.remains.has("crown"):
		_lay_crown(w).position = w.remains.crown


func both() -> Array[King]:
	return [elder, younger]


func think(dt: float) -> void:
	timer -= dt
	_since += dt
	_joint -= dt
	global_position = _choice().global_position
	if state == &"start":
		if timer <= 0.0:
			enter(&"fight", 0.0)
			for k in both():
				k.enter(&"stand", STAND)
			Sfx.play(&"heave", 0.0, 0.0, 0.7)
			world._hint(&"boss_bind", "Anchor in the floor, chain tight: run it round both kings to tie them together")
		return
	_watch_chain(dt)
	if phase == 3:
		_keep_the_crown(dt)


# ------------------------------------------------------------- taking turns
## Whether `who` may start a move now. Sometimes the answer is that they do one together.
func may_begin(who: King) -> bool:
	if _since < GAP[phase - 1] or _pouring:
		return false
	if phase > 1 and _joint <= 0.0 and who.brother.state == &"idle":
		_joint = randf_range(9.0, 12.0)
		_pouring = true
		_since = 0.0
		younger.attacking = true
		younger.enter(&"idle", 9.0)
		elder.leap_to(lead(0.4), 0.42)
		return false
	_since = 0.0
	return true


## Nobody starts anything new for a while.
func hold(seconds: float) -> void:
	_since = minf(_since, GAP[phase - 1] - seconds)


## The elder's spear is in the floor. If the two are at it together, the younger strikes it.
func landed() -> void:
	if not _pouring:
		return
	_pouring = false
	if not younger.able() or younger.state != &"idle":
		return
	elder.enter(&"planted", POUR)
	younger.enter(&"pour", POUR)
	_since = 0.4 - POUR
	world._hint(&"boss_spear", "The spear carries his lightning. Stand between the lines")
	var turn := randf() * TAU
	var n: int = [0, 6, 7][phase - 1]
	for i in phase:
		world.later(0.3 + i * 0.62, _surge.bind(n, turn + i * PI / n))


func _surge(n: int, turn: float) -> void:
	if dying >= 0.0 or elder.state != &"planted" or younger.state != &"pour":
		return
	var at := elder.global_position + Vector2(elder._side(17.0), 2.0)
	world.fx.bolt(younger._bowl() + Vector2(0, -24), at + Vector2(0, -40), KingSparks.PALE)
	Sfx.play(&"bowl_fork", 0.05, -2.0, 0.8)
	sparks.star(at, n, turn, 0.85, younger.title)


# --------------------------------------------------------------- the chain
## The diver runs, the chain is tight, and it catches on whoever it touches. Once it has both, they are tied.
func _watch_chain(dt: float) -> void:
	wary = maxf(0.0, wary - dt)
	for k in both():
		k.snag = maxf(0.0, k.snag - dt)
	var p := world.player
	var iron := p.anchor
	if wary > 0.0 or not iron.taut() or p.velocity.length() < 45.0:
		return
	for k in both():
		if k.can_be_bound() and Feature.near_segment(k.global_position, p.global_position, iron.global_position) < k.radius + TOUCH:
			if k.snag <= 0.0:
				Sfx.play(&"hook", 0.0, -6.0, 1.2)
				world.fx.burst(k.global_position, Art.CREAM, 5, 70.0)
			k.snag = SNAG
	if elder.snag > 0.0 and younger.snag > 0.0:
		_bind()


func _bind() -> void:
	wary = WARY + BOUND * STUN
	_called_off()
	var mid := world.room.nearest_fit((elder.global_position + younger.global_position) / 2.0, 24.0)
	var left := -1.0 if elder.global_position.x < younger.global_position.x else 1.0
	elder.tie(mid + Vector2(11.0 * left, 0), BOUND * STUN + 0.15)
	younger.tie(mid - Vector2(11.0 * left, 0), BOUND * STUN + 0.15)
	elder.face(Vector2(left, 0))
	younger.face(Vector2(-left, 0))
	world.hitstop(0.12)
	world.shake(5.0)
	world.charge(0.08)
	Sfx.play(&"bind")
	Sfx.play(&"trip", 0.0, 2.0, 0.7)
	world.fx.ring(mid, 60.0, Art.GOLD, 0.4, 5.0)
	world.fx.burst(mid, Art.SILVER, 24, 190.0, {size = 3.0})
	world.fx.text(mid + Vector2(0, -72), "BOUND", Art.GOLD, 20, 1.2)


# ------------------------------------------------------------------- down
func one_down(who: King) -> void:
	_called_off()
	if not who.brother.lying():
		world.fx.text(who.global_position + Vector2(0, -52), "Down", Art.GOLD, 20, 1.0)
		world._hint(&"boss_lift", "His brother will lift him up. Knock that one down too, and both lie open")
		return
	for k in both():
		world.fx.cancel(k.warning)
		k.warning = null
		k.enter(&"down", OPEN)
	world.shake(6.0)
	world.hitstop(0.16)
	world.charge(0.08)
	Sfx.play(&"boss_slam", 0.0, 0.0, 0.7)
	world.fx.text((elder.global_position + younger.global_position) / 2.0 + Vector2(0, -62), "BOTH DOWN", Art.GOLD, 20, 1.5)


## What they were doing together comes to nothing, and marks that haven't burned yet go out.
func _called_off() -> void:
	if _pouring or elder.state == &"planted" or younger.state == &"pour":
		sparks.clear()
	_pouring = false
	if younger.state in [&"idle", &"pour"]:
		younger.rest(0.5)


# --------------------------------------------------------------- the one crown
func wears(who: King) -> bool:
	if dying >= 0.9:
		return false
	return one == who if phase == 3 else true


func _keep_the_crown(dt: float) -> void:
	if _toss >= 0.0:
		_toss -= dt
		var k := clampf(1.0 - _toss / PASS, 0.0, 1.0)
		var to := heir.global_position + Vector2(0, -56)
		sprite.visible = true
		sprite.global_position = _toss_from.lerp(to, k) + Vector2(0, -38.0 * sin(k * PI))
		if randf() < dt * 40.0:
			world.fx.burst(sprite.global_position, Art.GOLD, 1, 40.0)
		if _toss < 0.0:
			sprite.visible = false
			one = heir
			heir = one.brother
			_reign = REIGN
			world.fx.ring(one.global_position + Vector2(0, -26), 44.0, Art.GOLD, 0.35, 4.0)
			Sfx.play(&"crown_pass", 0.0, 0.0, 1.1)
			world._hint(&"boss_crown", "Nothing hurts the one who wears the crown. Strike the other")
		return
	_reign -= dt
	if _reign > 0.0 or not elder.able() or not younger.able() or elder.state == &"lift" or younger.state == &"lift":
		return
	_toss = PASS
	_toss_from = (one if one else younger).global_position + Vector2(0, -56)
	one = null
	Sfx.play(&"crown_pass", 0.0, -2.0, 0.9)


func on_phase(n: int) -> void:
	_pouring = false
	_joint = 3.0 if n == 2 else 5.0
	_since = -0.6
	sparks.clear()
	world.bullets.clear()
	world.shake(4.0)
	world.fx.ring(global_position, 110.0, Art.GOLD, 0.5, 4.0)
	Sfx.play(&"roar", 0.0, -4.0, 1.3)
	for k in both():
		k.plan.clear()
		if k.able():
			k.break_off()
			k.rest(0.8)
	if n == 3:  # the younger takes his off, and there is only one from now on
		heir = elder
		_reign = 0.7
		world.fx.burst(younger.global_position + Vector2(0, -54), Art.FOAM, 14, 120.0)
		world.fx.text(younger.global_position + Vector2(0, -72), "One crown", Art.GOLD, 10, 1.4)


# --------------------------------------------------------------------- the end
func die(hit: Hit) -> void:
	if dying >= 0.0:
		return
	sparks.clear()
	_pouring = false
	_toss = -1.0
	sprite.visible = false
	for k in both():
		k.break_off()
		k.gone = true
		k.snag = 0.0
		k.enter(&"end", 9.0)
		k.sprite.frame = King.BOUND
		_spots.append(k.global_position)
	super(hit)
	one = null


## They find each other, sink down back to back and put the crown on the floor between them.
func go_down(dt: float) -> void:
	var mid := world.room.nearest_fit((_spots[0] + _spots[1]) / 2.0, 26.0)
	global_position = mid
	var left := -1.0 if _spots[0].x < _spots[1].x else 1.0
	var k := smoothstep(0.1, 0.9, dying)
	for i in 2:
		var who := both()[i]
		var out := left if i == 0 else -left
		who.global_position = _spots[i].lerp(mid + Vector2(15.0 * out, 0), k)
		who.face(Vector2(out, 0) if dying >= 0.9 else mid - _spots[i])
		who.sprite.frame = King.END if dying >= 0.9 else int(age * 6.0) % 4
	if dying < 0.9:
		world.shake(1.0)
		return
	if _laid == null:
		Sfx.play(&"king_down", 0.0, 0.0, 0.8)
		world.shake(3.0)
		_laid = _lay_crown(world)
	var slide := smoothstep(0.9, 1.5, dying)
	_laid.position = mid + Vector2(0, lerpf(-34.0, 17.0, slide) - 10.0 * sin(slide * PI))
	if dying - dt < 1.5 and dying >= 1.5:
		Sfx.play(&"crown_pass", 0.0, 0.0, 0.7)
		world.fx.text(Vector2(mid.x, maxf(mid.y - 60.0, world.room.rect.position.y + 6.0)), "Together, then", Art.CREAM, 10, 1.8)
	for who in both():
		who.modulate.a = 1.0 - smoothstep(2.9, 3.9, dying)
	if dying > 2.6 and randf() < dt * 50.0:  # back to foam
		world.fx.burst(mid + Vector2(randf_range(-28, 28), randf_range(-36, 2)), [Art.FOAM, Art.CREAM, Art.GOLD].pick_random(), 2, 30.0, {rise = 50.0, life = 0.8})


func on_death() -> void:
	world.remains = {crown = _laid.position}
	sparks.remove()
	for k in both():
		k.dead = true
		world.enemies.erase(k)
		k.queue_free()


func _make_room() -> void:
	pass


func _move(_motion: Vector2) -> void:
	pass


func _draw() -> void:
	pass


## For the bar: how much poise each has left, and how he is. [share, golden, lying]
func poise_marks() -> Array:
	return both().map(func(k: King) -> Array: return [k.poise / King.POISE, k.golden(), k.lying()])


# ------------------------------------------------------------------- for the bot
func peril(at: Vector2) -> float:
	return sparks.peril(at) + elder.peril(at) + younger.peril(at)


## Who is worth a throw: never the golden one, first of all somebody who is lifting or lying there.
func _choice() -> King:
	var here := world.player.global_position
	var best := elder
	var least := INF
	for k in both():
		var cost := here.distance_to(k.global_position) + k.poise * 9.0
		if k.golden():
			cost += 1000.0
		if k.state in [&"lift", &"fetch"]:
			cost -= 120.0
		if cost < least:
			least = cost
			best = k
	return best


func advice(p: Player) -> Dictionary:
	var here := p.global_position
	if int(age / 6.0) % 3 == 1 and wary <= 0.0 and elder.can_be_bound() and younger.can_be_bound():
		var tip := _run_round(p, here)
		if tip:
			return tip
	var who := _choice()
	return {at = who.global_position, stand = who.global_position + who.global_position.direction_to(here) * 84.0, must = true, whale = true}


## Throws past both of them, then runs until the chain has been across each.
func _run_round(p: Player, here: Vector2) -> Dictionary:
	var iron := p.anchor
	var near := elder if here.distance_to(elder.global_position) < here.distance_to(younger.global_position) else younger
	var far := near.brother
	if iron.state == Anchor.HELD:
		var one_way := here.direction_to(near.global_position)
		var off := one_way.angle_to(here.direction_to(far.global_position))
		if absf(off) > 0.9 or here.distance_to(near.global_position) > 120.0:
			return {}
		return {at = here + one_way.rotated(off * 0.5) * 124.0, stand = near.global_position - one_way * 62.0, must = true}
	if iron.state != Anchor.STUCK or not iron.taut():
		return {}
	var arm := here - iron.global_position
	for k: King in [near, far]:
		var to := k.global_position - iron.global_position
		var off := arm.angle_to(to)
		if k.snag <= 0.0 and to.length() < arm.length() + 8.0 and absf(off) < 1.2:
			return {stand = iron.global_position + arm.rotated(off + 0.3 * signf(off)), pull = 2.0, wait = true, plant = true, must = true}
	return {}
