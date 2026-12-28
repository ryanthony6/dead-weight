extends Enemy
## Keeps its distance, draws a bead, fires three shots, then takes an age to reload.
## Close the gap while it reloads: a zip lands you right on top of it.

enum { WALK, AIM, LOCKED, RELOAD }

const FAR := 135.0
const NEAR := 78.0

var state := WALK
var timer := 0.8
var aim := Vector2.RIGHT
var side := 1.0
var kick := 0.0
var gun: Sprite2D
var bead := Node2D.new()  ## the line it aims along, bright even in the dark


func ready_up() -> void:
	title = "a gunner"
	max_hp = 20.0
	speed = 40.0
	radius = 7.0
	pearls = 2
	timer = randf_range(0.6, 1.4)
	side = [-1.0, 1.0].pick_random()
	set_sprite("gunner", 6, Vector2(0, -7))
	sprite.material.set_shader_parameter("rim", Color("565a94"))  # his coat is lost on dark planks without it
	bead.material = Art.unlit()
	bead.draw.connect(_draw_bead)
	add_child(bead)
	gun = Art.sprite("gun")
	add_child(gun)


func think(dt: float) -> void:
	timer -= dt
	var d := to_player()
	match state:
		WALK:
			attacking = false
			aim = d.normalized()
			_keep_away(d, 1.0)
			if timer <= 0.0 and d.length() < 210.0 \
					and world.room.sees(global_position, world.player.global_position) and world.may_attack(self):
				state = AIM
				attacking = true
				timer = 0.55
				squash(0.15)
		AIM:
			velocity = Vector2.ZERO
			sprite.frame = 4
			aim = aim.slerp(d.normalized(), minf(1.0, dt * 9.0)).normalized()
			if timer <= 0.0:
				state = LOCKED
				timer = 0.38
				warning = world.fx.warn_line(_muzzle(), _muzzle() + aim * 170.0, 5.0, 0.38)
				Sfx.play(&"ui_move", 0.0, -4.0, 0.7)
		LOCKED:
			velocity = Vector2.ZERO
			if timer <= 0.0:
				_shoot()
		RELOAD:
			attacking = false
			aim = aim.slerp(d.normalized(), minf(1.0, dt * 3.0)).normalized()
			_keep_away(d, 0.75)
			if timer <= 0.0:
				state = WALK
				timer = randf_range(0.2, 0.7)
	face(aim)


func _keep_away(d: Vector2, pace: float) -> void:
	var gap := d.length()
	var dir := d.normalized().orthogonal() * side * 0.5
	if gap < NEAR:
		dir -= d.normalized()
	elif gap > FAR or not world.room.sees(global_position, world.player.global_position):
		dir = path_dir()
	if world.room.solid_at(global_position + dir.normalized() * 14.0):
		side = -side
	velocity = dir.limit_length(1.0) * speed * pace
	animate(0, 4, 7.0 * pace)


func _shoot() -> void:
	state = RELOAD
	timer = 2.0
	sprite.frame = 5
	kick = 1.0
	knock = -aim * 70.0
	for spread: float in [-0.2, 0.0, 0.2]:
		world.bullets.fire(&"shot", _muzzle(), aim.rotated(spread) * 112.0, {source = title, life = 2.6})
	world.fx.burst(_muzzle(), Art.ORANGE, 8, 130.0, {dir = aim, spread = 1.0})
	world.shake(0.8)
	Sfx.play(&"shoot")


func _muzzle() -> Vector2:
	return global_position + aim * 15.0 + Vector2(0, -4)


func tick(dt: float) -> void:
	super(dt)
	if dead:
		return
	bead.queue_redraw()
	kick = move_toward(kick, 0.0, dt * 4.0)
	var droop := 0.7 if state == RELOAD and timer > 0.4 else 0.0
	gun.rotation = aim.angle() + droop * signf(aim.x)
	gun.flip_v = aim.x < 0.0
	gun.position = Vector2(0, -4) + aim * (6.0 - kick * 5.0)
	move_child(gun, 1 if aim.y < -0.5 else get_child_count() - 1)


func _draw_bead() -> void:
	if state == AIM and stun <= 0.0:
		var from := _muzzle() - global_position
		bead.draw_dashed_line(from, from + aim * 170.0, Color(Art.RED, 0.75), 1.0, 5.0)
