extends Enemy
## Circles you behind a ship's hatch. Nothing gets through the front of it, so throw past
## and haul the anchor through its back, or land a slam on top of it.

enum { CIRCLE, WIND, LUNGE, REST }

const COVER := 0.42  ## cosine of the half-angle the hatch protects

var state := CIRCLE
var timer := 1.2
var side := 1.0
var guard := Vector2.RIGHT
var jolt := 0.0
var shield: Sprite2D
var was_at := Vector2.ZERO


func ready_up() -> void:
	title = "a crab"
	max_hp = 28.0
	speed = 46.0
	radius = 9.0
	weight = 1.5
	pearls = 2
	side = [-1.0, 1.0].pick_random()
	set_sprite("crab", 6, Vector2(0, -5))
	shield = Art.sprite("shield", 1, true)
	shield.material.set_shader_parameter("rim", Color(Art.SILVER, 0.8))  # you need to see which way it points
	add_child(shield)


func think(dt: float) -> void:
	timer -= dt
	var d := to_player()
	match state:
		CIRCLE:
			attacking = false
			_turn_guard(d, 2.1 * dt)
			velocity = _scuttle(d)
			animate(0, 4, 9.0)
			if timer <= 0.0 and d.length() < 62.0 and world.may_attack(self):
				state = WIND
				attacking = true
				timer = 0.5
				squash(0.25)
				Sfx.play(&"spine", 0.1, -6.0, 0.6)
				guard = d.normalized()
				warning = world.fx.warn_line(global_position, global_position + guard * 58.0, 14.0, 0.5)
		WIND:
			velocity = -guard * 14.0
			sprite.frame = 4
			if timer <= 0.0:
				state = LUNGE
				timer = 0.2
				Sfx.play(&"bite", 0.1, -4.0, 1.2)
		LUNGE:
			velocity = guard * 250.0
			sprite.frame = 5
			world.hurt_player_circle(global_position + guard * 8.0, radius, title)
			if timer <= 0.0:
				state = REST
				timer = 0.8
		REST:  # the hatch hangs at its side until it has its breath back
			velocity = Vector2.ZERO
			animate(0, 2, 3.0)
			if timer <= 0.0:
				state = CIRCLE
				timer = randf_range(1.0, 1.9)


func _scuttle(d: Vector2) -> Vector2:
	if not world.room.line_clear(global_position, world.player.global_position):
		return path_dir() * speed
	if global_position.distance_to(was_at) < 0.2 or randf() < 0.004:  # blocked, or just because
		side = -side
	was_at = global_position
	var gap := d.length() - 50.0
	return (d.normalized().orthogonal() * side + d.normalized() * clampf(gap / 40.0, -0.7, 0.9)) * speed


func _turn_guard(to: Vector2, amount: float) -> void:
	guard = guard.rotated(clampf(guard.angle_to(to), -amount, amount)).normalized()


func blocks(hit: Hit) -> bool:
	if state == REST or hit.kind in [&"slam", &"blast"]:
		return false
	var toward := -hit.dir if hit.dir != Vector2.ZERO else hit.from - global_position
	if guard.dot(toward.normalized()) < COVER:
		return false
	jolt = 1.0
	knock = -guard * 45.0
	return true


func tick(dt: float) -> void:
	super(dt)
	if dead:
		return
	jolt = move_toward(jolt, 0.0, dt * 5.0)
	var out := 11.0 - jolt * 4.0
	var angle := guard.angle()
	if state == REST or stun > 0.2:
		angle += 1.5 * side
		out = 9.0
	shield.rotation = angle
	shield.position = Vector2.from_angle(angle) * Vector2(out + 1.0, out * 0.8) + Vector2(0, -4)
	(shield.material as ShaderMaterial).set_shader_parameter("flash", jolt)
	move_child(shield, 0 if sin(angle) < -0.2 else get_child_count() - 1)
