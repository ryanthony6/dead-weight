extends Enemy
## One of the Countess's reflections. It does everything the way she does, and takes a few good blows like her. Its shadow
## skips a beat now and then. Left alone for too long it goes back to her, and she is the better for it.

enum { FAN, WAIT, WIND, GLIDE, DANCE, BACK }

const SKIP := 1.9  ## seconds between two gaps in its shadow
const GAP := 0.2
const RISE := 0.45  ## it hangs there for a moment before it goes home
const HOMING := 165.0

var mother: Countess
var state: int = FAN
var seat := 0  ## its place in the ring
var timer := 0.0
var aim := Vector2.RIGHT
var left := 0.0
var dancing := false
var _beat := randf() * SKIP


func ready_up() -> void:
	title = "the Countess"
	max_hp = 60.0
	radius = 17.0
	weight = 5000.0
	touch = false
	flying = true
	pearls = 0
	collision_mask = 0
	set_sprite("countess", 9, Countess.FLOAT)


## Out of the ink, to its place in the ring.
func fan_out(who: Countess, i: int) -> void:
	mother = who
	seat = i
	timer = 0.55
	gone = true


## Her partner for the last waltz.
func dance(who: Countess) -> void:
	mother = who
	dancing = true
	state = DANCE


func cut_in() -> void:
	take_turn(0.72)


func waiting() -> bool:
	return state == WAIT


## It wasn't found in time.
func go_home() -> void:
	if dead:
		return
	world.fx.cancel(warning)
	gone = false
	attacking = false
	sprite.rotation = 0.0
	state = BACK
	timer = RISE
	sprite.material.set_shader_parameter("rim", Art.RED)
	Sfx.play(&"vampire", 0.05, -6.0, 1.4)


func think(dt: float) -> void:
	timer -= dt
	velocity = Vector2.ZERO
	if not is_instance_valid(mother) or mother.dying >= 0.0:
		vanish()
		return
	match state:
		FAN:
			global_position = global_position.lerp(mother.place(seat), 1.0 - exp(-9.0 * dt))
			sprite.frame = int(age * 6.0) % 4
			face(to_player())
			if timer <= 0.0:
				gone = false
				state = WAIT
		WAIT:
			mother.sway(self, seat, dt)
		WIND:
			attacking = true
			sprite.frame = 4 if timer > 0.2 else 5
			global_position -= aim * 20.0 * dt
			if timer <= 0.0:
				state = GLIDE
				Sfx.play(&"zip", 0.05, -2.0, 0.7)
		GLIDE:
			_glide(dt)
		DANCE:
			attacking = false
			sprite.frame = int(age * 7.0) % 4
			sprite.offset.y = Countess.FLOAT.y - absf(sin(age * 4.0)) * 4.0
			var want := mother._inside(mother.middle - Vector2.from_angle(mother.orbit) * Vector2(112.0, 92.0))
			global_position = global_position.move_toward(want, 230.0 * dt)
			face(to_player())
		BACK:
			_return(dt)


func _return(dt: float) -> void:
	sprite.frame = 5
	face(mother.global_position - global_position)
	if randf() < dt * 30.0:
		world.fx.burst(global_position + Vector2(randf_range(-12, 12), -20), Art.RED, 1, 40.0, {size = 3.0})
	if timer > 0.0 or mother.gone:
		return
	global_position = global_position.move_toward(mother.global_position, HOMING * dt)
	if global_position.distance_to(mother.global_position) < 12.0:
		mother.take_back(global_position)
		vanish()


## The same wind-up as hers, down to the sound.
func take_turn(seconds: float) -> void:
	var to := mother.lead([0.25, 0.32, 0.38][mother.phase - 1])
	aim = global_position.direction_to(to)
	left = global_position.distance_to(mother._inside(global_position + aim * (global_position.distance_to(to) + 95.0)))
	face(aim)
	state = WIND
	timer = seconds / mother.tempo()
	warning = world.fx.warn_line(global_position, global_position + aim * left, Countess.HEM * 2.0, timer)
	Sfx.play(&"cloak_open", 0.08, -8.0, 1.5)


func _glide(dt: float) -> void:
	sprite.frame = 5
	sprite.rotation = aim.angle() if aim.x >= 0.0 else wrapf(aim.angle() - PI, -PI, PI)
	var before := global_position
	var go := minf(Countess.GLIDE * dt, left)
	global_position += aim * go
	left -= go
	world.hurt_player_segment(before, global_position, Countess.HEM, title)
	world.smash_props(global_position, 14.0)
	if int(age * 24.0) != int((age - dt) * 24.0):
		world.fx.ghost(sprite, Color(Art.RED, 0.5), 0.25)
	if left > 0.5:
		return
	sprite.rotation = 0.0
	attacking = false
	if dancing:
		state = DANCE
	elif mother.masque > 0.0:
		state = WAIT
	else:
		go_home()


func hurt(hit: Hit) -> bool:
	if dead or gone or not super(hit):
		return false
	if not dead:
		_flash = 0.45  # no brighter than she does
	return true


func die(_hit: Hit) -> void:
	if dead:
		return
	world.bullets.ring(&"spark", global_position + Vector2(0, -8), 6, 82.0, randf() * TAU, {source = title, life = 2.6})
	vanish()


func vanish() -> void:
	if dead:
		return
	dead = true
	world.fx.cancel(warning)
	world.fx.burst(global_position + Vector2(0, -20), Art.SKY, 18, 130.0, {size = 3.0})
	Sfx.play(&"ward_pop", 0.1, -3.0)
	world.enemies.erase(self)
	queue_free()


func _move(_motion: Vector2) -> void:
	pass


func tick(dt: float) -> void:
	super(dt)
	if not dead:
		_beat = fmod(_beat + dt, SKIP)
		queue_redraw()


func peril(at: Vector2) -> float:
	return 1.8 if state == GLIDE and Feature.near_segment(at, global_position, global_position + aim * left) < Countess.HEM + 8.0 else 0.0


## Hers, but for the gaps: that is how to tell.
func _draw() -> void:
	if gone or _beat < GAP:
		return
	draw_set_transform(Vector2(0, 8), 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, 20.0, Color(Art.INK, 0.5))
