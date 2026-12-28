extends Boss
## First boss. Stand with your back to a wall and he'll run into it. His hook works like your
## anchor, so mind it on the way back too.

const RUN := 270.0
const SLAM := 48.0
const HOOK_REACH := 200.0

var aim := Vector2.RIGHT
var left := 0.0  ## distance still to charge
var crash := false  ## this charge ends in a wall
var charges := 0
var waves := 0
var hook := -1.0  ## how far out the hook is, -1 when it's on his arm
var hook_back := false
var hook_throws := 0


func ready_up() -> void:
	title = "the Bosun"
	boss = true
	max_hp = 900.0
	speed = 40.0
	radius = 18.0
	weight = 60.0
	touch = false
	pearls = 20
	set_sprite("bosun", 7, Vector2(0, -20))


func _rest(seconds: float) -> void:
	attacking = false
	enter(&"walk", seconds * [1.0, 0.8, 0.6][phase - 1])


func think(dt: float) -> void:
	timer -= dt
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
				_rest(0.4)
		&"slam_wind":
			velocity = Vector2.ZERO
			sprite.frame = 4
			sprite.offset.y = -20.0 - 10.0 * sin(clampf(1.0 - timer / 0.65, 0.0, 1.0) * PI * 0.5)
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
					_rest(1.1)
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
				_rest(1.0)


func _choose(d: Vector2) -> void:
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
			_aim_charge(0.75)
		&"slam":
			enter(&"slam_wind", 0.65)
			aim = d.normalized()
			squash(-0.15)
			Sfx.play(&"heave", 0.0, -3.0, 0.7)
			warning = world.fx.warn_circle(global_position, SLAM, 0.65)
		&"hook":
			hook_throws = 2 if phase == 3 else 1
			_aim_hook(0.6)
		&"call":
			enter(&"call", 0.9)
			Sfx.play(&"roar", 0.0, -3.0, 1.2)
			world.shake(2.0)
			for i in (2 if phase == 1 else 3):
				var who := &"puffer" if i == 2 else &"deckhand"
				call_helper(who, world.player.global_position + Vector2.from_angle(randf() * TAU) * 80.0)


# --------------------------------------------------------------------- charge
func _aim_charge(seconds: float) -> void:
	aim = to_player().normalized()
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
		_aim_charge(0.45)
	else:
		_rest(1.0)


func _hit_wall() -> void:
	enter(&"dazed", 2.4)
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
	aim = (world.player.global_position - _hand()).normalized()
	enter(&"hook_wind", seconds)
	Sfx.play(&"haul", 0.0, -4.0, 0.7)
	warning = world.fx.warn_line(_hand(), _hand() + aim * HOOK_REACH, 13.0, seconds)


func _hand() -> Vector2:
	return global_position + Vector2(-20.0 if sprite.flip_h else 20.0, -8.0)


func _fly_hook(dt: float) -> void:
	var before := _hand() + aim * hook
	if not hook_back:
		hook += 400.0 * dt
		if hook >= HOOK_REACH or world.room.wall_at(_hand() + aim * hook):
			hook_back = true
			timer = 0.35  # hangs there a moment, then comes home
			world.fx.burst(_hand() + aim * hook, Art.SILVER, 8, 100.0)
			Sfx.play(&"thunk", 0.05, -2.0, 0.8)
	elif timer < 0.0:
		hook -= 330.0 * dt
	world.hurt_player_segment(before, _hand() + aim * maxf(hook, 0.0), 7.0, title)
	if hook_back and hook <= 0.0:
		hook = -1.0
		hook_throws -= 1
		Sfx.play(&"catch", 0.0, -3.0, 0.7)
		if hook_throws > 0:
			_aim_hook(0.4)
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
	enter(&"call", 1.0)


func die(hit: Hit) -> void:
	hook = -1.0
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
