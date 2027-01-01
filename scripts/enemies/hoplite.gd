extends Enemy
## A bronze guard. He walks up behind his shield and thrusts along a marked line. Nothing thrown gets through the front of him, but
## he turns slowly, and after a thrust not at all: throw past him and haul the anchor through his back. Slams, zips and
## anything flung at him get round the shield too.

enum { MARCH, BRACE, THRUST, SPENT }

const COVER := 0.3  ## cosine of the half-angle the shield protects
const TURN := 1.7  ## rad/s
const REACH := 80.0  ## how far the point gets, step included
const SPEAR := 50.0  ## from his middle to the point, arm out

var state := MARCH
var timer := 1.0
var guard := Vector2.RIGHT
var side := 1.0
var jolt := 0.0
var out := 0.0  ## -1 drawn back, 1 arm out
var step := 0.0
var shield: Sprite2D
var spear: Sprite2D


func ready_up() -> void:
	title = "a hoplite"
	max_hp = 40.0
	speed = 38.0
	radius = 9.0
	weight = 2.0
	pearls = 3
	side = [-1.0, 1.0].pick_random()
	guard = global_position.direction_to(world.player.global_position)
	set_sprite("hoplite", 6, Vector2(0, -11))
	spear = Art.sprite("hoplite_spear", 1, true)
	add_child(spear)
	shield = Art.sprite("hoplite_shield", 1, true)
	shield.material.set_shader_parameter("rim", Color(Art.CREAM, 0.8))  # you need to see which way it points
	add_child(shield)


func think(dt: float) -> void:
	timer -= dt
	var d := to_player()
	match state:
		MARCH:
			attacking = false
			guard = guard.rotated(clampf(guard.angle_to(d), -TURN * dt, TURN * dt)).normalized()
			velocity = _march(d)
			animate(0, 4, 6.0)
			step -= dt
			if step <= 0.0:
				step = 0.55
				Sfx.play(&"hoplite_step", 0.1, -12.0)
			if timer <= 0.0 and d.length() < REACH + 4.0 and absf(guard.angle_to(d)) < 0.3 and world.may_attack(self) \
					and world.room.sees(global_position, world.player.global_position):
				state = BRACE
				attacking = true
				timer = 0.75
				squash(0.2)
				guard = d.normalized()
				Sfx.play(&"hoplite_step", 0.05, -4.0, 0.7)
				warning = world.fx.warn_line(global_position, global_position + guard * REACH, 15.0, 0.75)
		BRACE:
			velocity = Vector2.ZERO
			sprite.frame = 4
			if timer <= 0.0:
				state = THRUST
				timer = 0.24
				Sfx.play(&"hoplite_thrust", 0.05)
		THRUST:
			velocity = guard * 125.0
			sprite.frame = 5
			world.hurt_player_segment(global_position, global_position + guard * SPEAR, 4.0, title)
			if timer <= 0.0:
				state = SPENT
				timer = 1.1
		SPENT:  # catching his breath behind the shield, but he doesn't turn it
			attacking = false
			velocity = Vector2.ZERO
			sprite.frame = 0
			if timer <= 0.0:
				state = MARCH
				timer = randf_range(1.4, 2.4)
	face(guard)


## Comes to within a spear's length, then edges round.
func _march(d: Vector2) -> Vector2:
	if d.length() > 66.0 or not world.room.line_clear(global_position, world.player.global_position):
		return path_dir() * speed
	return (d.normalized().orthogonal() * side * 0.6 - d.normalized() * (0.5 if d.length() < 40.0 else 0.0)) * speed


func blocks(hit: Hit) -> bool:
	if stun > 0.2 or hit.kind in [&"slam", &"blast", &"zip"]:
		return false
	var toward := -hit.dir if hit.dir != Vector2.ZERO else hit.from - global_position
	if guard.dot(toward.normalized()) < COVER:
		return false
	jolt = 1.0
	knock = -guard * 40.0
	return true


func tick(dt: float) -> void:
	super(dt)
	if dead:
		return
	touch = state != SPENT  # winded, he can be walked round
	jolt = move_toward(jolt, 0.0, dt * 5.0)
	out = lerpf(out, [0.0, -1.0, 1.0, 0.1][state], 1.0 - exp(-(40.0 if state == THRUST else 12.0) * dt))
	var angle := guard.angle()
	var down := 1.0 if stun > 0.2 else 0.0  # both arms drop
	var away := 11.0 - jolt * 4.0
	shield.rotation = angle + 1.4 * down * side
	shield.position = guard * Vector2(away, away * 0.8) + Vector2(0, -7)
	(shield.material as ShaderMaterial).set_shader_parameter("flash", maxf(jolt, _flash))
	spear.rotation = angle + 0.8 * down * side
	spear.position = guard * (18.0 + out * 12.0) + guard.orthogonal() * 5.0 + Vector2(0, -9)
	(spear.material as ShaderMaterial).set_shader_parameter("flash", _flash)
	for s: Sprite2D in [spear, shield]:
		s.visible = falling <= 0.0
		move_child(s, 0 if guard.y < -0.2 else get_child_count() - 1)
