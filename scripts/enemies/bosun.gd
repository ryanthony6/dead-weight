extends Boss
## First boss. Stand with your back to a wall and he'll run into it. His hook works like your
## anchor, so mind it on the way back too. When he whistles, the hull guns run out: find the quiet
## lane, or trip a gun and let him have it. From phase 2 he lobs lit kegs over your head: haul one back.

const RUN := 330.0
const SLAM := 54.0
const HOOK_REACH := 200.0
const FLOORED := 1.25  ## he takes this much more while a keg has him down

var aim := Vector2.RIGHT
var left := 0.0  ## distance still to charge
var crash := false  ## this charge ends in a wall
var charges := 0
var waves := 0
var hook := -1.0  ## how far out the hook is, -1 when it's on his arm
var hook_back := false
var hook_throws := 0
var guns: HullGuns
var whistle_in := 3.5  ## seconds until the next broadside
var powder_in := 0.0  ## and until the next powder run, from phase 2
var kegs: Array[PowderKeg] = []
var spots: Array[Vector2] = []  ## where the next ones go
var floored := false


func ready_up() -> void:
	title = "the Bosun"
	boss = true
	max_hp = 3000.0
	speed = 40.0
	radius = 18.0
	weight = 60.0
	touch = false
	pearls = 20
	set_sprite("bosun", 7, Vector2(0, -20))
	guns = HullGuns.install(world, self)


func _rest(seconds: float) -> void:
	attacking = false
	enter(&"walk", seconds * [0.6, 0.42, 0.3][phase - 1])


func think(dt: float) -> void:
	timer -= dt
	whistle_in -= dt
	powder_in -= dt
	var d := to_player()
	match state:
		&"start":
			velocity = Vector2.ZERO
			face(d)
			sprite.frame = 4
			if timer <= 0.0:
				Sfx.play(&"roar")
				world.shake(3.0)
				_rest(0.8)
		&"walk":
			face(d)
			velocity = path_dir() * speed * (1.0 + 0.15 * phase)
			animate(0, 4, 5.0 + phase)
			if timer <= 0.0:
				_choose(d)
		&"charge_wind":
			velocity = -aim * 14.0
			sprite.frame = 4
			if timer <= 0.0:
				enter(&"charge", 3.0)
				Sfx.play(&"heave", 0.0, 0.0, 0.6)
		&"charge":
			_charge(dt)
		&"dazed":
			velocity = Vector2.ZERO
			sprite.frame = 6
			if int(age * 6.0) != int((age - dt) * 6.0):
				world.fx.burst(global_position + Vector2(0, -52), Art.GOLD, 2, 40.0, {life = 0.5, drag = 1.0})
			if timer <= 0.0:
				floored = false
				_rest(0.4)
		&"lob":
			velocity = Vector2.ZERO
			face(d)
			sprite.frame = 4 if timer > 0.0 else 5
			if timer <= 0.0:
				_lob()
		&"slam_wind":
			velocity = Vector2.ZERO
			sprite.frame = 4
			sprite.offset.y = -20.0 - 10.0 * sin(clampf(1.0 - timer / 0.6, 0.0, 1.0) * PI * 0.5)
			if timer <= 0.0:
				sprite.offset.y = -20.0
				waves = phase
				_slam()
		&"slam":
			velocity = Vector2.ZERO
			sprite.frame = 5
			if timer <= 0.0:
				if waves > 0:
					_wave()
				else:
					_rest(0.9)
		&"hook_wind":
			velocity = Vector2.ZERO
			sprite.frame = 4
			if timer <= 0.0:
				hook = 0.0
				hook_back = false
				enter(&"hook", 9.0)
				Sfx.play(&"throw", 0.0, 0.0, 0.75)
		&"hook":
			velocity = Vector2.ZERO
			sprite.frame = 5
			_fly_hook(dt)
		&"call":
			velocity = Vector2.ZERO
			sprite.frame = 4
			if timer <= 0.0:
				_rest(0.5)
		&"whistle":
			velocity = Vector2.ZERO
			face(d)
			sprite.frame = 4
			if timer <= 0.0:
				guns.run_out([2, 1, 1][phase - 1], [1.4, 1.15, 0.95][phase - 1])
				whistle_in = [9.5, 7.0, 5.0][phase - 1]
				if phase == 1 and age < 9.0:
					enter(&"watch", 1.8)  # the first time round he only looks on
				elif phase < 3:
					_rest(0.5)
				else:  # and he comes along with it
					charges = 2
					_aim_charge(0.8)
		&"watch":
			velocity = Vector2.ZERO
			face(d)
			sprite.frame = 0
			if timer <= 0.0:
				_rest(0.3)


func _choose(d: Vector2) -> void:
	if phase > 1 and powder_in <= 0.0 and live_kegs().is_empty():
		_powder_run()
		return
	if whistle_in <= 0.0:
		attacking = true
		enter(&"whistle", 0.55)
		Sfx.play(&"whistle", 0.0)
		world._hint(&"boss_guns", "Find the quiet lane, or hit a gun with the anchor first")
		world.fx.text(global_position + Vector2(0, -54), "Run out the guns!", Art.CREAM, 10, 1.1)
		return
	var pool := [&"charge", &"slam", &"hook"]
	if helpers_alive() < 2:
		pool.append(&"call")
	if d.length() < 60.0:
		pool.erase(&"hook")
	elif d.length() > 130.0:
		pool.erase(&"slam")
	attacking = true
	match pick(pool):
		&"charge":
			charges = phase
			_aim_charge([0.6, 0.5, 0.42][phase - 1])
		&"slam":
			enter(&"slam_wind", 0.6)
			aim = d.normalized()
			squash(-0.15)
			Sfx.play(&"heave", 0.0, -3.0, 0.7)
			warning = world.fx.warn_circle(global_position, SLAM, 0.6)
		&"hook":
			hook_throws = phase
			_aim_hook(0.48)
		&"call":
			enter(&"call", 0.6)
			Sfx.play(&"roar", 0.0, -3.0, 1.2)
			world.shake(2.0)
			for i in 1 + phase:
				var who := &"puffer" if i == 2 else &"deckhand"
				call_helper(who, world.player.global_position + Vector2.from_angle(randf() * TAU) * 80.0)


# ----------------------------------------------------------------- powder run
## Over the diver's head, so that hauling one back brings it past them and on to him.
func _powder_run() -> void:
	attacking = true
	powder_in = [0.0, 15.0, 12.0][phase - 1]
	world._hint(&"boss_powder", "Hook a lit keg and haul it past you, into him")
	world.fx.text(global_position + Vector2(0, -54), "Powder!", Art.ORANGE, 10, 1.1)
	Sfx.play(&"roar", 0.0, -3.0, 1.25)
	squash(-0.12)
	var p := lead(0.4)
	var out := global_position.direction_to(p)
	spots.clear()
	for turn: float in [0.5, -0.5, 1.0, -1.0, 0.0, 1.5, -1.5, 2.1, -2.1]:
		if spots.size() >= 2:
			break
		var at := p + out.rotated(turn) * 76.0
		if world.room.rect.grow(-12.0).has_point(at) and world.room.fits(at, 9.0) and world.room.sees(p, at) \
				and spots.all(func(s: Vector2) -> bool: return s.distance_to(at) > 44.0):
			spots.append(at)
	if phase == 3:  # and one that won't let the diver stay put
		spots.append(world.room.nearest_fit(world.player.global_position, 9.0))
	enter(&"lob", 0.45)


func _lob() -> void:
	if spots.is_empty():
		enter(&"watch", [0.0, 1.5, 0.7][phase - 1])
		return
	kegs.append(PowderKeg.lob(world, self, spots.pop_front(), 0.85, [2.6, 2.6, 2.3][phase - 1]))
	squash(0.14)
	Sfx.play(&"throw", 0.05, 0.0, 0.7)
	enter(&"lob", 0.28)


func live_kegs() -> Array[PowderKeg]:
	kegs = kegs.filter(func(k: Variant) -> bool: return is_instance_valid(k) and not k.gone)
	return kegs


## His own powder.
func blown_up(at: Vector2, damage: float) -> void:
	if dying >= 0.0:
		return
	hook = -1.0
	sprite.offset.y = -20.0
	world.fx.cancel(warning)
	attacking = false
	spots.clear()
	var over := at.direction_to(global_position)
	knock = over * 170.0
	tripped = 1.5 * STUN
	sprite.flip_h = over.x > 0.0
	floored = true
	enter(&"dazed", 2.2 * STUN)
	world.hitstop(0.14)
	world.shake(7.0)
	world.charge(0.08)
	Sfx.play(&"hit_heavy", 0.0, 2.0, 0.7)
	Sfx.play(&"smack", 0.0, 0.0, 0.7)
	world.fx.ring(global_position, 80.0, Art.GOLD, 0.4, 5.0)
	world.fx.burst(global_position + Vector2(0, -16), Art.GOLD, 28, 230.0, {size = 3.0})
	world.fx.text(global_position + Vector2(0, -76), "BLOWN AWAY", Art.GOLD, 20, 1.2)
	hurt(Hit.new(&"wall", damage, Vector2.ZERO, 0.0, at))


func hurt(hit: Hit) -> bool:
	if floored and state == &"dazed":
		hit.damage *= FLOORED
	return super(hit)


func _snuff_all() -> void:
	spots.clear()
	for k in live_kegs():
		k.snuff()
	kegs.clear()


# --------------------------------------------------------------------- charge
func _aim_charge(seconds: float) -> void:
	aim = global_position.direction_to(lead([0.15, 0.3, 0.35][phase - 1]))
	face(aim)
	var want := to_player().length() + 95.0
	left = run_length(global_position, aim, want)
	crash = left < want - 4.0
	enter(&"charge_wind", seconds)
	squash(0.12)
	Sfx.play(&"roar", 0.05, -5.0, 1.3)
	warning = world.fx.warn_line(global_position, global_position + aim * (left + 14.0), 32.0, seconds)


func _charge(dt: float) -> void:
	animate(0, 4, 16.0)
	velocity = aim * RUN
	left -= RUN * dt
	world.smash_props(global_position + aim * 16.0, 20.0)
	world.hurt_player_circle(global_position, radius + 2.0, title)
	if int(age * 20.0) != int((age - dt) * 20.0):
		world.fx.ghost(sprite, Color(Art.SKY, 0.6), 0.25)
		world.fx.burst(global_position + Vector2(0, 8), Art.CREAM, 2, 50.0, {dir = -aim, spread = 1.0})
	if left > 0.0:
		return
	velocity = Vector2.ZERO
	charges -= 1
	if crash:
		_hit_wall()
	elif charges > 0:
		_aim_charge([0.45, 0.45, 0.38][phase - 1])
	else:  # digs his heels in
		world.shake(3.0)
		Sfx.play(&"boss_slam", 0.05, -4.0, 1.2)
		_wave()
		waves = 0


func _hit_wall() -> void:
	enter(&"dazed", [2.2, 1.9, 1.6][phase - 1] * STUN)
	attacking = false
	world.shake(5.0)
	world.hitstop(0.08)
	Sfx.play(&"boss_slam")
	Sfx.play(&"smack")
	var at := global_position + aim * 18.0
	world.fx.burst(at, Art.CREAM, 18, 150.0)
	world.fx.ring(at, 40.0, Art.CREAM, 0.3, 3.0)
	hurt(Hit.new(&"wall", 22.0, Vector2.ZERO, 0.0, at))


# ----------------------------------------------------------------------- slam
func _slam() -> void:
	squash(0.18)
	world.shake(4.0)
	Sfx.play(&"boss_slam")
	world.fx.ring(global_position, SLAM, Art.CREAM, 0.25, 4.0)
	world.fx.burst(global_position, Art.WOOD, 16, 150.0)
	world.smash_props(global_position, SLAM)
	world.hurt_player_circle(global_position, SLAM, title)
	_wave()


## A ring of shockwave with two openings, one of them a short step from where you stand.
func _wave() -> void:
	waves -= 1
	enter(&"slam", 0.5 if waves > 0 else 0.35)
	var turned := to_player().angle() + randf_range(0.3, 0.5) * (1.0 if randf() < 0.5 else -1.0)
	for i in 20:
		if i % 10 < 3:
			continue
		var dir := Vector2.from_angle(turned + (i - 1) * TAU / 20.0)
		world.bullets.fire(&"wave", global_position + dir * 26.0, dir * 112.0, {source = title, life = 2.4})
	Sfx.play(&"tentacle", 0.05, -6.0)


# ----------------------------------------------------------------------- hook
func _aim_hook(seconds: float) -> void:
	face(to_player())
	aim = _hand().direction_to(lead([0.1, 0.25, 0.3][phase - 1]))
	enter(&"hook_wind", seconds)
	Sfx.play(&"haul", 0.0, -4.0, 0.7)
	warning = world.fx.warn_line(_hand(), _hand() + aim * HOOK_REACH, 13.0, seconds)


func _hand() -> Vector2:
	return global_position + Vector2(-20.0 if sprite.flip_h else 20.0, -8.0)


func _fly_hook(dt: float) -> void:
	var before := _hand() + aim * hook
	if not hook_back:
		hook += 460.0 * dt
		if hook >= HOOK_REACH or world.room.wall_at(_hand() + aim * hook):
			hook_back = true
			timer = 0.35  # hangs there a moment, then comes home
			world.fx.burst(_hand() + aim * hook, Art.SILVER, 8, 100.0)
			Sfx.play(&"thunk", 0.05, -2.0, 0.8)
	elif timer < 0.0:
		hook -= 380.0 * dt
	world.hurt_player_segment(before, _hand() + aim * maxf(hook, 0.0), 7.0, title)
	if hook_back and hook <= 0.0:
		hook = -1.0
		hook_throws -= 1
		Sfx.play(&"catch", 0.0, -3.0, 0.7)
		if hook_throws > 0:
			_aim_hook(0.38)
		else:
			_rest(0.9)


func on_phase(_n: int) -> void:
	hook = -1.0
	sprite.offset.y = -20.0
	attacking = false
	world.bullets.clear()
	world.shake(4.0)
	world.fx.ring(global_position, 90.0, Art.RED, 0.5, 4.0)
	Sfx.play(&"roar", 0.0, 0.0, 1.0 - 0.1 * phase)
	enter(&"call", 0.8)
	_snuff_all()
	tripped = 0.0
	floored = false
	whistle_in = 0.0  # the first thing he does
	powder_in = 0.0 if phase == 2 else 4.0  # unless he has just come by some powder


## One of the guns was turned on him.
func shot_by_own_gun(damage: float) -> void:
	hook = -1.0
	sprite.offset.y = -20.0
	world.fx.cancel(warning)
	attacking = false
	enter(&"dazed", 1.7 * STUN)
	hurt(Hit.new(&"wall", damage, Vector2.ZERO, 0.0, global_position))


func can_shrug() -> bool:
	return state not in [&"dazed", &"charge", &"slam_wind", &"lob"]


func die(hit: Hit) -> void:
	hook = -1.0
	guns.stand_down()
	_snuff_all()
	floored = false
	super(hit)


func sink(_dt: float) -> void:
	sprite.frame = 6


func tick(dt: float) -> void:
	super(dt)
	queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2(0, 12), 0.0, Vector2(1.0, 0.35))
	draw_circle(Vector2.ZERO, 22.0, Color(Art.INK, 0.45))
	draw_set_transform(Vector2.ZERO)
	if hook < 0.0:
		return
	var from := _hand() - global_position
	var links := Art.tex("chain")
	for i in int(hook / 5.0):
		draw_set_transform(from + aim * i * 5.0, aim.angle())
		draw_texture_rect_region(links, Rect2(-3, -3, 6, 6), Art.cell(links, i % 2, 2))
	var iron := Art.tex("anchor")
	draw_set_transform(from + aim * hook, aim.angle())
	draw_texture_rect_region(iron, Rect2(-14, -12, 24, 24), Art.cell(iron, 1, 4))


# ------------------------------------------------------------------- for the bot
func peril(at: Vector2) -> float:
	var d := 0.0
	if state == &"charge" and Feature.near_segment(at, global_position, global_position + aim * left) < radius + 9.0:
		d += 1.8
	if hook >= 0.0 and Feature.near_segment(at, _hand(), _hand() + aim * HOOK_REACH) < 16.0:
		d += 1.6
	for k in live_kegs():
		var near := at.distance_to(k.to if k.air > 0.0 else k.global_position)
		if k.flying == Vector2.ZERO and near < PowderKeg.BLAST + 7.0:
			d += 1.7 if k.fuse < 1.0 and not k.hooked else 0.25
	return d


func advice(p: Player) -> Dictionary:
	var here := p.global_position
	if guns.busy():
		for g in guns.live_guns():
			if g.distance_to(here) < 112.0:
				return {at = g, stand = here, must = true}
		var best := INF
		for y in guns.quiet_lanes():
			if absf(y - here.y) < absf(best - here.y):
				best = y
		return {stand = Vector2(clampf(here.x, global_position.x - 100.0, global_position.x + 100.0), best), pull = 2.5}
	return _send_it_back(p)


## Stand so that the keg, the diver and he are in a line, hook it and haul.
func _send_it_back(p: Player) -> Dictionary:
	var here := p.global_position
	var iron := p.anchor
	if iron.cargo is PowderKeg:
		var k: PowderKeg = iron.cargo
		var way := k.global_position.direction_to(global_position)
		var lined := absf(k.global_position.direction_to(here).angle_to(way)) < 0.6
		return {stand = k.global_position + way * 74.0, haul = lined or k.fuse < 0.45, plant = true, wait = true, pull = 2.0}
	var best := {}
	var least := 70.0
	for k in live_kegs():
		if k.hooked or k.flying != Vector2.ZERO or k.air + k.fuse < 1.1:
			continue
		var at := k.to if k.air > 0.0 else k.global_position
		var way := at.direction_to(global_position)
		var stand := at + way * minf(74.0, at.distance_to(global_position) - 34.0)
		if here.distance_to(stand) < least:
			least = here.distance_to(stand)
			var lined := absf(at.direction_to(here).angle_to(way)) < 0.8
			best = {at = at, stand = stand, pull = 2.0, must = true, wait = k.air > 0.12 or not lined or here.distance_to(at) < 26.0}
	return best
