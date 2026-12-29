class_name GreatPearl
extends Enemy
## Rolls round the room and flattens whoever is in the way. A blow from the anchor sends it off again;
## knocked into Mother-of-Pearl it cracks her open.

const SIZE := 14.0

var mother: Boss
var roll := 95.0  ## cruising speed
var heading := Vector2.DOWN
var pace := 0.0
var loaded := false  ## the diver has hit it since it last met her
var turn := 0.0  ## for the rolling frames
var _still := 0.0  ## can't be hit twice by the same swing
var _rumble := 0.0


func ready_up() -> void:
	title = "the great pearl"
	max_hp = 1.0
	radius = SIZE
	weight = 5000.0
	touch = false
	flying = true
	pearls = 0
	collision_mask = 0
	set_sprite("great_pearl", 8, Vector2(0, -9))


func begin(from: Boss, dir: Vector2, speed_now: float) -> void:
	mother = from
	heading = dir.normalized()
	roll = speed_now
	pace = speed_now * 1.5


func think(dt: float) -> void:
	_still -= dt
	_rumble -= dt
	if _rumble <= 0.0:
		_rumble = 0.7
		Sfx.play(&"pearl_roll", 0.05, -7.0)
	pace = move_toward(pace, roll, dt * 90.0)
	attacking = pace > 30.0
	var step := heading * pace * dt
	if _solid(global_position + Vector2(step.x, 0)):
		heading.x = -heading.x
		_knock_wall()
	if _solid(global_position + Vector2(0, step.y)):
		heading.y = -heading.y
		_knock_wall()
	step = heading * pace * dt
	if not _solid(global_position + step):
		global_position += step
	turn += pace * dt / 9.0
	sprite.frame = (6 if loaded else 0) + int(turn) % (2 if loaded else 6)
	if randf() < 0.25:
		world.fx.burst(global_position + Vector2(0, 5), Color(Art.CREAM, 0.5), 1, 30.0)
	world.smash_props(global_position, SIZE)
	world.hurt_player_circle(global_position, SIZE - 3.0, title)
	_meet_mother()


## Slightly nudged off the axis so it never gets into a rut between two walls.
func _knock_wall() -> void:
	heading = heading.rotated(randf_range(-0.22, 0.22)).normalized()
	if absf(heading.x) < 0.2 or absf(heading.y) < 0.2:
		heading = (heading + Vector2(randf_range(-0.4, 0.4), randf_range(-0.4, 0.4))).normalized()
	world.shake(1.0)
	Sfx.play(&"thunk", 0.1, -8.0, 0.7)


func _solid(at: Vector2) -> bool:
	for i in 8:
		if world.room.solid_at(at + Vector2.from_angle(i * TAU / 8.0) * (SIZE - 2.0)):
			return true
	return false


func _meet_mother() -> void:
	if not is_instance_valid(mother) or mother.dying >= 0.0 or mother.gone:
		return
	var d := global_position - mother.global_position
	if d.length() > mother.radius + SIZE - 4.0:
		return
	if loaded:
		mother.call(&"cracked_by_pearl", global_position)
		shatter()
	elif heading.dot(d) < 0.0:
		heading = d.normalized()


func hurt(hit: Hit) -> bool:
	if dead or _still > 0.0 or hit.kind in [&"burn", &"chain", &"bolt"]:
		return false
	_still = 0.12
	if hit.kind in [&"throw", &"haul"] and world.player.anchor.swing < 0.72:  # a tap doesn't turn something this heavy
		Sfx.play(&"block", 0.08, -4.0)
		return true
	_flash = 0.8
	var way := hit.dir if hit.dir != Vector2.ZERO else hit.from.direction_to(global_position)
	heading = way.normalized()
	pace = 270.0 if hit.heave or hit.kind in [&"slam", &"whale"] else 215.0
	loaded = true
	world.fx.ring(global_position, 24.0, Art.CREAM, 0.25, 3.0)
	Sfx.play(&"hit_heavy", 0.05, 0.0, 0.7)
	return true


func shatter() -> void:
	if dead:
		return
	dead = true
	Sfx.play(&"pearl_crack")
	world.fx.burst(global_position, Art.CREAM, 26, 190.0, {size = 3.0})
	world.fx.burst(global_position, Art.LILAC, 12, 130.0, {size = 3.0})
	world.enemies.erase(self)
	queue_free()


func die(_hit: Hit) -> void:
	shatter()


func _move(_motion: Vector2) -> void:
	pass


func _draw() -> void:
	draw_set_transform(Vector2(0, 5), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 14.0, Color(Art.INK, 0.45))
