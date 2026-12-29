extends Boss
## Last boss. The arms do the work while the eye stays shut. Outlast a set, or cut the arms at
## the root, and the eye opens for a few seconds. Cork a whirlpool and the water bursts up under the
## lid, which opens it early.

const ARM_COST := 0.015  ## share of full health lost with each arm cut

var home := Vector2.ZERO
var plan: Array = []  ## [seconds to wait before it, move]
var current := Vector2.ZERO  ## the drag on the diver
var flow := 0.0
var spin := 1.0
var ink := 0.0
var aim := 0.0
var arms: Array[Enemy] = []
var pools: Whirlpools
var wave: TidalWave
var black: InkPools
var extra := 0.0  ## seconds until an arm joins in while the eye is open
var shine := Node2D.new()  ## the open eye glows, so it can be found in the dark


func ready_up() -> void:
	title = "the Undertow"
	boss = true
	max_hp = 5500.0
	radius = 30.0
	weight = 5000.0
	touch = false
	flying = true
	pearls = 10
	death_time = 3.4
	timer = 1.6
	collision_mask = 0
	set_sprite("undertow", 7, Vector2(0, -2))
	shine.material = Art.unlit(true)
	shine.draw.connect(_draw_shine)
	add_child(shine)
	pools = Whirlpools.install(world, self)
	wave = TidalWave.install(world, self)
	black = InkPools.install(world, self)
	home = Vector2(world.room.rect.get_center().x, world.room.rect.position.y + 32.0)
	position = home
	_move_spot.call_deferred()


## The water has to boil where it will come up, not where the world meant to put it.
func _move_spot() -> void:
	(get_meta("spot") as Node2D).position = home


func tempo() -> float:
	return [1.2, 1.38, 1.58][phase - 1]


func think(dt: float) -> void:
	timer -= dt
	velocity = Vector2.ZERO
	_push_current(dt)
	match state:
		&"start":
			var k := clampf(1.0 - timer / 1.6, 0.0, 1.0)
			sprite.frame = 6
			sprite.offset.y = -2.0 - (1.0 - k) * 40.0
			sprite.modulate.a = k
			if timer <= 0.0:
				sprite.offset.y = -2.0
				sprite.frame = 5
				Sfx.play(&"roar", 0.0, 0.0, 0.7)
				world.shake(5.0)
				_new_set()
		&"set":
			sprite.frame = 6
			if timer <= 0.0:
				_step()
		&"stir":  # the lid lifts
			sprite.frame = 4
			if timer <= 0.0:
				enter(&"open", [4.2, 3.8, 3.4][phase - 1])
				ink = 0.6
				extra = 1.0
				spin = [-1.0, 1.0].pick_random()
		&"open":
			animate(0, 4, 4.0)
			if _flash > 0.1:
				sprite.frame = 5
			ink -= dt
			if ink <= 0.0:
				_spit_ink()
			extra -= dt
			if extra <= 0.0 and _arms_up() < phase:
				extra = 1.9 / tempo()
				_raise_arm(&"slam")
			if timer <= 0.0:
				Sfx.play(&"clam_shut", 0.0, -4.0, 0.7)
				_new_set()


# ------------------------------------------------------------------ the sets
func _new_set() -> void:
	attacking = true
	match phase:
		1: plan = [[0.4, &"slam"], [1.2, &"wave"], [3.6, &"slam"], [0.9, &"pool"], [0.9, [&"slam", &"sweep"].pick_random()], [1.1, &"fan"], [0.9, &"slam"]]
		2: plan = [[0.4, &"slam"], [0.6, &"ink"], [1.6, &"slam"], [0.9, &"pool"], [1.4, &"wave"], [3.6, &"sweep"], [1.1, &"grab"], [1.0, &"fan"], [0.9, &"slam"], [0.7, &"grab"]]
		3: plan = [[0.3, &"ink"], [0.8, &"pool"], [0.6, &"slam"], [1.2, &"wave"], [3.4, &"slam"], [0.35, &"slam"], [0.35, &"slam"], [1.1, &"sweep"], [0.8, &"grab"], [0.9, &"fan"], [0.6, &"sweep"], [0.8, &"slam"], [0.3, &"slam"]]
	if phase == 2:
		current = Vector2(34.0 * [-1.0, 1.0].pick_random(), 0.0)
	enter(&"set", plan[0][0] / tempo())


func _step() -> void:
	if plan[0][1] == &"wave" and _arms_up() > 1:  # one thing at a time
		timer = 0.2
		return
	if plan[0][1] not in [&"fan", &"pool", &"wave", &"ink"] and _arms_up() >= 2 + phase:  # enough to look at already
		timer = 0.2
		return
	var move: StringName = plan.pop_front()[1]
	if move == &"fan":
		_fan()
	elif move == &"pool":
		_open_pools()
	elif move == &"wave":
		wave.rise()
		world._hint(&"boss_wave", "Plant the anchor in the floor and hold on")
	elif move == &"ink":
		black.spill(2 + phase)
		world._hint(&"boss_ink", "Drag the anchor through the ink to wipe it away")
	else:
		_raise_arm(move)
	if plan.is_empty():
		enter(&"stir", 1.5 / tempo())
		attacking = false
		Sfx.play(&"clam_open", 0.0, -2.0, 0.6)
	else:
		timer = plan[0][0] / tempo()


func _open_pools() -> void:
	world._hint(&"boss_pool", "Throw into a whirlpool to cork it")
	var p := world.player.global_position
	for i in phase - pools.pools.size():
		for tries in 20:
			var at := p + Vector2.from_angle(randf() * TAU) * randf_range(58.0, 125.0)
			if world.room.rect.grow(-30.0).has_point(at) and world.room.fits(at, 16.0) and at.distance_to(home) > 95.0 \
					and not pools.crowded(at) and pools.nearest(at).distance_to(at) > 80.0:
				pools.open(at, [9.0, 8.5, 8.0][phase - 1])
				break
	Sfx.play(&"whirlpool", 0.05, 0.0)


## Whoever stood fast sends the wave home, and it breaks on the eye.
func backwash() -> void:
	world.fx.text(global_position + Vector2(0, 40), "Backwash", Art.GOLD, 10, 1.0)
	_burst(0.012)


## Its own ink, torn: it feels that.
func ink_wiped(at: Vector2) -> void:
	if dying < 0.0:
		world.fx.bolt(at, global_position, Art.LILAC)
		hurt(Hit.new(&"wall", max_hp * 0.006))


## The water from a corked whirlpool comes up right under the lid.
func spout() -> void:
	_burst(0.025)


func _burst(cost: float) -> void:
	Sfx.play(&"spout")
	world.shake(5.0)
	world.fx.ring(global_position, 70.0, Art.MINT, 0.4, 4.0)
	world.fx.burst(global_position + Vector2(0, 20), Art.FOAM, 40, 260.0, {rise = 160.0, size = 3.0, life = 0.7})
	hurt(Hit.new(&"wall", max_hp * cost))
	if dying < 0.0 and state == &"set":
		plan.clear()
		attacking = false
		enter(&"stir", 0.7)
		Sfx.play(&"clam_open", 0.0, -2.0, 0.6)


func can_shrug() -> bool:
	return state != &"start"


func _raise_arm(how: StringName) -> void:
	var p := world.player.global_position
	var at := Vector2.ZERO
	if how == &"grab":
		at = home + Vector2(74.0 * (-1.0 if p.x < home.x else 1.0), 26.0)
	else:
		var gap := 92.0 if how == &"slam" else 66.0
		var start := randf() * TAU
		at = world.room.nearest_fit(p + Vector2.from_angle(start) * gap, 12.0)
		for i in 14:
			var spot := p + Vector2.from_angle(start + i * TAU / 14.0) * gap
			if world.room.rect.grow(-14.0).has_point(spot) and world.room.fits(spot, 12.0) \
					and spot.distance_to(home) > 70.0 and _clear_of_arms(spot):
				at = spot
				break
	var arm: Tentacle = world.spawn(&"tentacle", at, {no_drop = true, instant = true})
	arm.begin(self, how, tempo(), 1 if how == &"slam" and phase > 1 else 0)
	arms.append(arm)


func _arms_up() -> int:
	var n := 0
	for e in world.enemies:
		if e is Tentacle:
			n += 1
	return n


func _clear_of_arms(spot: Vector2) -> bool:
	for e in world.enemies:
		if e is Tentacle and e.global_position.distance_to(spot) < 44.0:
			return false
	return true


func arm_lost(arm: Enemy) -> void:
	if dying >= 0.0:
		return
	world.fx.bolt(arm.global_position, global_position, Art.LILAC)
	hurt(Hit.new(&"wall", max_hp * ARM_COST))  # "wall" gets past the shut eye


# ------------------------------------------------------------------------ ink
func _fan() -> void:
	var at := to_player().angle()
	var n := 7 + phase * 2
	for i in n:
		var dir := Vector2.from_angle(at + (i - (n - 1) / 2.0) * 0.2)
		world.bullets.fire(&"ink", global_position + dir * 26.0, dir * (84.0 + 8.0 * phase), {source = title, life = 6.0, radius = 4.5})
	squash(0.06)
	Sfx.play(&"spawn", 0.05, -3.0, 0.8)


func _spit_ink() -> void:
	var o := {source = title, life = 6.0, radius = 4.5}
	match phase:
		1:
			ink = 0.95
			aim = randf() * TAU
			world.bullets.ring(&"ink", global_position, 16, 62.0, aim, o)
		2:
			ink = 0.75
			aim += PI / 16.0
			world.bullets.ring(&"ink", global_position, 16, 72.0, aim, o)
		3:
			ink = 0.16
			aim += 0.3 * spin
			for i in 3:
				var dir := Vector2.from_angle(aim + i * TAU / 3.0)
				world.bullets.fire(&"ink", global_position + dir * 24.0, dir * 82.0, o)
	Sfx.play(&"ward_pop", 0.1, -7.0, 0.6)


# -------------------------------------------------------------------- current
func _push_current(dt: float) -> void:
	if phase == 3:  # it breathes in and out
		var pull := (home + Vector2(0, 20) - world.player.global_position).normalized()
		current = pull * (26.0 + 22.0 * sin(age * 0.9))
	if current == Vector2.ZERO:
		return
	world.player.drift += current
	flow -= dt
	if flow <= 0.0:
		flow = 0.04
		var r := world.room.rect
		var at := Vector2(randf_range(r.position.x, r.end.x), randf_range(r.position.y, r.end.y))
		var dir := current if phase == 2 else home - at
		world.fx.burst(at, Color(Art.SKY, 0.7), 1, 150.0, {dir = dir.normalized(), spread = 0.1, drag = 0.2, life = 0.7, size = 1.5})


func on_phase(n: int) -> void:
	world.bullets.clear()
	wave.calm()
	black.drain_away()
	if state == &"set":
		_new_set()  # with its new trick first
	world.shake(5.0)
	world.fx.ring(global_position, 140.0, Art.LILAC, 0.6, 5.0)
	Sfx.play(&"roar", 0.0, 0.0, 0.8 - 0.06 * n)
	if n == 3:
		world.set_gloom(0.7, 1.5)


# --------------------------------------------------------------------- damage
func blocks(_hit: Hit) -> bool:
	return state != &"open"


func hurt(hit: Hit) -> bool:
	if hit.pierce and blocks(hit):  # Star Iron gets through the lid, just not very far
		hit.damage *= 0.35
	return super(hit)


func die(hit: Hit) -> void:
	if dying >= 0.0:
		return
	super(hit)
	world.set_gloom(0.0, 2.5)
	pools.drain_away()
	wave.calm()
	black.drain_away()
	current = Vector2.ZERO
	for arm: Variant in arms:
		if is_instance_valid(arm) and not arm.dead:
			arm.die(hit)
	arms.clear()


func sink(dt: float) -> void:
	var k := dying / death_time
	sprite.frame = 5 if int(age * 12.0) % 2 else 4
	if k > 0.45:
		sprite.frame = 6
		sprite.offset.y += 12.0 * dt
		sprite.modulate.a = 1.0 - smoothstep(0.6, 1.0, k)
	if randf() < 0.4:
		world.fx.bubbles(global_position + Vector2(randf_range(-40, 40), randf_range(-20, 40)), 2)


func _move(_motion: Vector2) -> void:
	pass


func tick(dt: float) -> void:
	super(dt)
	shine.queue_redraw()
	queue_redraw()


func _draw_shine() -> void:
	if state == &"open" and dying < 0.0:
		var r := 54.0 + sin(age * 5.0) * 4.0
		shine.draw_texture_rect(Art.tex("glow"), Rect2(-r, -r, r * 2.0, r * 2.0), false, Color(Art.GOLD, 0.28))


func _draw() -> void:
	draw_set_transform(Vector2(0, 26), 0.0, Vector2(1.0, 0.35))
	draw_circle(Vector2.ZERO, 46.0, Color(Art.INK, 0.45 * sprite.modulate.a))


# ------------------------------------------------------------------- for the bot
func advice(p: Player) -> Dictionary:
	var here := p.global_position
	if state == &"open":
		return {stand = global_position + global_position.direction_to(here) * 100.0}
	if wave.busy():
		var held := p.anchor.state == Anchor.STUCK
		return {at = here + here.direction_to(world.room.rect.get_center() + Vector2(0, 20)) * 70.0, stand = here, must = true, plant = held}
	var blot := black.nearest(here)
	if blot != Vector2.INF and blot.distance_to(here) < 110.0:
		return {at = blot, stand = blot + blot.direction_to(here) * 74.0, must = true}
	var pool := pools.nearest(here)
	if pool != Vector2.INF:
		return {at = pool, stand = pool + pool.direction_to(here) * 78.0, must = true, plant = p.anchor.global_position.distance_to(pool) < 18.0}
	for arm: Variant in arms:  # an arm lying on the floor
		if is_instance_valid(arm) and not arm.dead and arm.global_position.distance_to(here) < 130.0:
			return {at = arm.global_position, stand = arm.global_position + arm.global_position.direction_to(here) * 88.0}
	return {wait = true, stand = world.room.rect.get_center() + Vector2(0, 30), pull = 0.6}
