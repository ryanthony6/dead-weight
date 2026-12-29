class_name UndertakerShell
extends Enemy
## What the Undertaker leaves behind when he moults. It rolls about by itself until it is tripped,
## smashed or worn out.

const SIZE := 19.0
const PACE := 165.0
const LASTS := 15.0

var path: RollPath
var graves: Graves
var left := LASTS
var wind := 1.0
var turn := 0.0
var _rumble := 0.0


func ready_up() -> void:
	title = "the Undertaker's shell"
	max_hp = 34.0
	radius = SIZE
	weight = 5000.0
	touch = false
	flying = true
	pearls = 0
	collision_mask = 0
	set_sprite("isopod_ball", 9, Vector2(0, -12))
	sprite.frame = 8


func think(dt: float) -> void:
	velocity = Vector2.ZERO
	left -= dt
	if path == null:
		path = RollPath.lay(world, world.room.nearest_fit(global_position, SIZE), to_player(), 40, SIZE)
		path.seen = 2
		path.strength = 0.5
		wind = 1.0
	if wind > 0.0:  # rocks before it gets going
		wind -= dt
		path.fill = 1.0 - wind
		global_position = path.here
		sprite.rotation = sin(age * 16.0) * 0.18
		return
	attacking = true
	turn += PACE * dt / 20.0
	if path.advance(PACE * dt):
		world.shake(1.5)
		world.fx.burst(path.here, Art.CREAM, 6, 90.0)
		Sfx.play(&"thunk", 0.1, -6.0, 0.7)
	global_position = path.here
	_rumble -= dt
	if _rumble <= 0.0:
		_rumble = 0.8
		Sfx.play(&"ball_roll", 0.0, -10.0, 1.25)
	var hole := graves.swallows(global_position, global_position) if is_instance_valid(graves) else null
	if hole:
		graves.fill(hole)
	if hole or RollPath.tripped(world, global_position, path.heading(), 15.0):
		world.fx.text(global_position + Vector2(0, -34), "SMASHED", Art.GOLD, 10, 0.9)
		die(Hit.new(&"slam", 0.0, path.heading()))
		return
	world.hurt_player_circle(global_position, SIZE - 3.0, title)
	if left <= 0.0 or path.done():
		die(Hit.new(&"blast", 0.0))


func _move(_motion: Vector2) -> void:
	pass


func _paint() -> void:
	super()
	if wind <= 0.0:
		sprite.rotation = roundf(turn / (TAU / 8.0)) * TAU / 8.0
	sprite.position.y = -12.0
	sprite.offset = Vector2.ZERO
	sprite.modulate = Color(1.12, 1.16, 1.25, 0.78 if left > 2.0 or int(age * 14.0) % 2 else 0.4)  # hollow, and thin enough to see through


func on_death() -> void:
	world.fx.burst(global_position, Art.CREAM, 26, 190.0, {size = 4.0})
	world.fx.burst(global_position, Color("9a8a74"), 16, 120.0, {size = 3.0})
	Sfx.play(&"pearl_crack", 0.05, 0.0, 0.8)


## Called off with the rest of him; also when the room ends.
func _exit_tree() -> void:
	if is_instance_valid(path):
		path.finish()


func _draw() -> void:
	draw_set_transform(Vector2(0, 6), 0.0, Vector2(1.0, 0.42))
	draw_circle(Vector2.ZERO, 19.0, Color(Art.INK, 0.45))
