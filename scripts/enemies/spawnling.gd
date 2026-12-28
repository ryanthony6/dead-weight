extends Enemy
## Small, quick and stupid. Circles in, crouches, leaps. Knock it into the drop or into its siblings.

enum { SCUTTLE, CROUCH, LEAP, SPRAWL }

var state := SCUTTLE
var timer := 0.0
var side := 1.0
var aim := Vector2.DOWN


func ready_up() -> void:
	title = "the Sleeper"
	max_hp = 7.0  # grows with the level like everyone else's
	speed = 66.0
	radius = 6.0
	weight = 0.7
	touch = false
	pearls = 0
	timer = randf_range(0.6, 1.2)
	side = [-1.0, 1.0].pick_random()
	set_sprite("spawnling", 6, Vector2(0, -5))


func think(dt: float) -> void:
	timer -= dt
	var d := to_player()
	match state:
		SCUTTLE:
			attacking = false
			velocity = (path_dir() + d.normalized().orthogonal() * side * 0.7).normalized() * speed
			face(d)
			animate(0, 4, 10.0)
			if timer <= 0.0 and d.length() < 62.0:
				state = CROUCH
				attacking = true
				timer = 0.45
				aim = d.normalized()
				squash(0.3)
				warning = world.fx.warn_line(global_position, global_position + aim * 66.0, 10.0, 0.45)
				Sfx.play(&"bite", 0.15, -10.0, 1.7)
		CROUCH:
			velocity = -aim * 10.0
			sprite.frame = 4
			if timer <= 0.0:
				state = LEAP
				timer = 0.22
		LEAP:
			velocity = aim * 300.0
			sprite.frame = 5
			sprite.offset.y = -5.0 - 10.0 * sin((0.22 - timer) / 0.22 * PI)
			world.hurt_player_circle(global_position, radius, title)
			if timer <= 0.0:
				state = SPRAWL
				timer = 0.7
				sprite.offset.y = -5.0
		SPRAWL:
			velocity = Vector2.ZERO
			attacking = false
			sprite.frame = int(age * 5.0) % 2
			if timer <= 0.0:
				state = SCUTTLE
				side = -side
				timer = randf_range(0.5, 1.1)
