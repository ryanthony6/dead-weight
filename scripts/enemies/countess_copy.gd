extends Enemy
## One of the Countess's reflections. It throws no shadow, and one touch of the anchor bursts it.

enum { FAN, WAIT, WIND, GLIDE, DANCE }

var mother: Countess
var state: int = FAN
var timer := 0.0
var aim := Vector2.RIGHT
var left := 0.0
var spot := Vector2.ZERO
var delay := 0.0
var dancing := false


func ready_up() -> void:
	title = "the Countess"
	max_hp = 1.0
	radius = 16.0
	weight = 5000.0
	touch = false
	flying = true
	pearls = 0
	collision_mask = 0
	set_sprite("countess", 9, Countess.FLOAT)


## Out of the ink to `to`, and a glide after `wait` seconds.
func fan_out(who: Countess, to: Vector2, wait: float) -> void:
	mother = who
	spot = to
	delay = wait
	timer = 0.55
	gone = true


## Her partner for the last waltz.
func dance(who: Countess) -> void:
	mother = who
	dancing = true
	state = DANCE


func cut_in() -> void:
	_aim(0.72)


func think(dt: float) -> void:
	timer -= dt
	velocity = Vector2.ZERO
	var d := to_player()
	sprite.offset.y = Countess.FLOAT.y + sin(age * 3.0) * 2.0
	match state:
		FAN:
			global_position = global_position.lerp(spot, 1.0 - exp(-9.0 * dt))
			sprite.frame = int(age * 6.0) % 4
			face(d)
			if timer <= 0.0:
				gone = false
				state = WAIT
				timer = delay - 0.55
		WAIT:
			sprite.frame = int(age * 6.0) % 4
			face(d)
			if timer <= 0.0:
				_aim(0.68)
		WIND:
			attacking = true
			sprite.frame = 4 if timer > 0.2 else 5
			if timer <= 0.0:
				state = GLIDE
				Sfx.play(&"zip", 0.05, -4.0, 0.8)
		GLIDE:
			_glide(dt)
		DANCE:
			attacking = false
			if not is_instance_valid(mother):
				vanish()
				return
			sprite.frame = int(age * 7.0) % 4
			var want := mother._inside(mother.middle - Vector2.from_angle(mother.orbit) * Vector2(112.0, 92.0))
			global_position = global_position.move_toward(want, 230.0 * dt)
			face(d)


func _aim(seconds: float) -> void:
	var p := world.player.global_position
	aim = global_position.direction_to(p)
	left = global_position.distance_to(mother._inside(global_position + aim * (global_position.distance_to(p) + 95.0)))
	face(aim)
	state = WIND
	timer = seconds / mother.tempo()
	warning = world.fx.warn_line(global_position, global_position + aim * left, Countess.HEM * 2.0, timer)


func _glide(dt: float) -> void:
	sprite.frame = 5
	sprite.rotation = aim.angle() if aim.x >= 0.0 else wrapf(aim.angle() - PI, -PI, PI)
	var before := global_position
	var go := minf(Countess.GLIDE * dt, left)
	global_position += aim * go
	left -= go
	world.hurt_player_segment(before, global_position, Countess.HEM, title)
	if left <= 0.5:
		sprite.rotation = 0.0
		if dancing:
			state = DANCE
		else:
			vanish()


func hurt(hit: Hit) -> bool:
	if dead or gone or hit.kind == &"burn":
		return false
	world.bullets.ring(&"spark", global_position + Vector2(0, -8), 6, 82.0, randf() * TAU, {source = title, life = 2.6})
	vanish()
	return true


func vanish() -> void:
	if dead:
		return
	dead = true
	world.fx.cancel(warning)
	world.fx.burst(global_position + Vector2(0, -20), Art.SKY, 18, 130.0, {size = 3.0})
	Sfx.play(&"ward_pop", 0.1, -3.0)
	world.enemies.erase(self)
	queue_free()


func die(_hit: Hit) -> void:
	vanish()


func _move(_motion: Vector2) -> void:
	pass


func peril(at: Vector2) -> float:
	return 1.8 if state == GLIDE and Feature.near_segment(at, global_position, global_position + aim * left) < Countess.HEM + 8.0 else 0.0


func _draw() -> void:
	pass  # no shadow: that is how to tell
