extends Enemy
## A stingray. It circles over floor, walls and pits alike, lines up, then glides straight through where you stood and leaves a
## trail of sparks that dies away. Step off the line and hit it while it coasts, or before it goes: that takes the charge out of it.

enum { DRIFT, AIM, GLIDE, COAST }

const REACH := 210.0
const PACE := 255.0
const GAP := 17.0  ## between two sparks
const SPARK := 1.2  ## seconds one lasts

var state := DRIFT
var timer := 0.0
var way := Vector2.RIGHT  ## where its nose points
var side := 1.0
var left := 0.0  ## of the glide
var next_spark := 0.0


func ready_up() -> void:
	title = "a ray"
	max_hp = 26.0
	speed = 58.0
	radius = 9.0
	weight = 0.9
	flying = true
	touch = false
	pearls = 2
	timer = randf_range(1.0, 2.0)
	side = [-1.0, 1.0].pick_random()
	way = Vector2.from_angle(randf() * TAU)
	collision_mask = 0
	set_sprite("ray", 6, Vector2(-4, 0))


func think(dt: float) -> void:
	timer -= dt
	var d := to_player()
	match state:
		DRIFT:
			attacking = false
			var want := d.normalized().orthogonal() * side + d.normalized() * clampf((d.length() - 100.0) / 50.0, -1.0, 1.0)
			_turn(want, 2.4 * dt)
			velocity = way * speed
			animate(0, 4, 5.0)
			if timer <= 0.0 and d.length() > 50.0 and d.length() < 170.0 and not world.room.wall_at(global_position) \
					and world.room.sees(global_position, world.player.global_position) and world.may_attack(self):
				_line_up(d.normalized())
		AIM:
			velocity = velocity.move_toward(Vector2.ZERO, 200.0 * dt)
			sprite.frame = 4
			if timer <= 0.0:
				state = GLIDE
				next_spark = 0.0
				Sfx.play(&"ray_glide", 0.06)
		GLIDE:
			velocity = way * minf(PACE, left / dt)
			left -= velocity.length() * dt
			sprite.frame = 5
			world.hurt_player_segment(global_position, global_position + velocity * dt, 6.0, title)
			next_spark -= velocity.length() * dt
			if next_spark <= 0.0:
				next_spark = GAP
				world.bullets.fire(&"spark", global_position - way * 12.0, Vector2.ZERO, {source = "a ray's sparks", life = SPARK, radius = 3.0})
			if left <= 1.0:
				state = COAST
				attacking = false
				timer = 1.1
				velocity = way * 60.0
		COAST:
			velocity = velocity.move_toward(way * 12.0, 80.0 * dt)
			animate(0, 4, 2.5)
			if timer <= 0.0:
				state = DRIFT
				side = -side
				timer = randf_range(1.4, 2.6)


func _line_up(dir: Vector2) -> void:
	state = AIM
	attacking = true
	timer = 0.72
	way = dir
	left = 0.0
	while left < REACH and not world.room.wall_at(global_position + way * (left + 14.0)):
		left += 6.0
	squash(-0.2)
	Sfx.play(&"ray_zap", 0.08, -3.0)
	warning = world.fx.warn_line(global_position, global_position + way * left, 16.0, timer)


func _turn(to: Vector2, amount: float) -> void:
	way = way.rotated(clampf(way.angle_to(to), -amount, amount)).normalized()


func hurt(hit: Hit) -> bool:
	var charged := state == AIM
	if not super(hit):
		return false
	if charged and not dead and hit.push > 0.0:
		state = COAST
		attacking = false
		timer = 1.0
		world.fx.cancel(warning)
		world.fx.burst(global_position, Color("fdeea0"), 8, 70.0)
	return true


## Swims over anything inside the room, but the outer walls still hurt.
func _move(motion: Vector2) -> void:
	var inside := world.room.rect.grow(-radius)
	var to := global_position + motion
	global_position = to.clamp(inside.position, inside.end)
	if to != global_position:
		if knock.length() > SMACK_SPEED and not _smacked:
			_smack(global_position + (to - global_position).normalized() * radius)
		elif state == DRIFT:
			way = way.lerp(global_position.direction_to(world.room.rect.get_center()), 0.1).normalized()


func _paint() -> void:
	super()
	sprite.rotation = way.angle()


func _draw() -> void:
	if rising <= 0.0:  # it is well off the floor
		draw_set_transform(Vector2(0, 12), 0.0, Vector2(1.0, 0.5))
		draw_circle(Vector2.ZERO, radius * 1.1, Color(Art.INK, 0.28))
