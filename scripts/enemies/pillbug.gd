class_name Pillbug
extends Enemy
## One of the Undertaker's young. It trundles up, curls and rolls at the diver. The anchor kicks it like
## a ball, and he doesn't like getting one in the plates.

enum { WALK, CURL, ROLL, REST, KICKED }

const FAST := 200.0
const KICK := 290.0

var parent: Boss
var state := WALK
var timer := 1.2
var way := Vector2.RIGHT


func ready_up() -> void:
	title = "a pillbug"
	max_hp = 9.0
	radius = 7.0
	speed = 52.0
	weight = 0.8
	touch = false
	pearls = 0
	timer = randf_range(0.9, 1.8)
	set_sprite("pillbug", 6, Vector2(0, -4))


func think(dt: float) -> void:
	timer -= dt
	match state:
		WALK:
			attacking = false
			var d := path_dir()
			face(d)
			velocity = d * speed
			animate(0, 2, 8.0)
			if timer <= 0.0 and to_player().length() < 120.0 and world.may_attack(self) \
					and world.room.line_clear(global_position, world.player.global_position):
				state = CURL
				attacking = true
				timer = 0.72
				way = to_player().normalized()
				warning = world.fx.warn_line(global_position, global_position + way * 128.0, 12.0, 0.72)
				Sfx.play(&"curl", 0.1, -10.0, 1.7)
		CURL:
			velocity = Vector2.ZERO
			sprite.frame = 2
			if timer <= 0.0:
				state = ROLL
				timer = 0.64
		ROLL:
			velocity = way * FAST
			animate(2, 4, 18.0)
			world.hurt_player_circle(global_position, radius - 1.0, title)
			if timer <= 0.0:
				state = REST
				timer = 0.9
		REST:
			velocity = Vector2.ZERO
			attacking = false
			sprite.frame = 2 if timer > 0.3 else 0
			if timer <= 0.0:
				state = WALK
				timer = randf_range(1.0, 1.9)
		KICKED:
			velocity = way * KICK
			animate(2, 4, 26.0)
			world.fx.ghost(sprite, Color(Art.GOLD, 0.6), 0.14)
			if _meet_parent() or timer <= 0.0 or world.room.wall_at(global_position + way * 11.0):
				_pop()


## A blow with the anchor sends it flying, and a little toward him if he is about that way.
func hurt(hit: Hit) -> bool:
	if hit.kind not in [&"throw", &"haul", &"zip", &"slam", &"whale", &"blast"]:
		return super(hit) if state != KICKED else false
	if dead or rising > 0.0 or state == KICKED:
		return false
	world.fx.cancel(warning)
	state = KICKED
	timer = 1.1
	attacking = false
	stun = 0.0
	way = hit.dir if hit.dir != Vector2.ZERO else hit.from.direction_to(global_position)
	if is_instance_valid(parent) and parent.dying < 0.0 and not parent.gone:
		var to := global_position.direction_to(parent.global_position)
		if absf(way.angle_to(to)) < 0.95:
			way = to
	way = way.normalized()
	_flash = 1.0
	world.fx.burst(global_position, Art.CREAM, 6, 90.0)
	Sfx.play(&"clank", 0.1, -3.0, 1.6)
	return true


func _meet_parent() -> bool:
	if not is_instance_valid(parent) or parent.dying >= 0.0 or parent.gone:
		return false
	if global_position.distance_to(parent.global_position) > parent.radius + radius + 2.0:
		return false
	parent.call(&"bumped", global_position)
	return true


func _pop() -> void:
	die(Hit.new(&"blast", 0.0, way))
