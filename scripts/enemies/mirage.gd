class_name Mirage
extends Enemy
## A fish made of light, hung on one of the Lantern's false lures. It goes when the lure does.

var fish: Lantern
var lure: Lure
var way := 1.0


func ready_up() -> void:
	title = "the Lantern"
	max_hp = 1.0
	radius = 24.0
	weight = 5000.0
	touch = false
	flying = true
	pearls = 0
	collision_mask = 0
	set_sprite("lantern", 9, Lantern.LIFT)
	sprite.material = Art.unlit()
	sprite.modulate = Color(1.0, 0.95, 0.85, 0.0)


func begin(of: Lantern, on: Lure) -> void:
	fish = of
	lure = on
	age = randf()


func follow() -> void:
	way = signf(world.player.global_position.x - lure.global_position.x)
	global_position = lure.global_position + Vector2(Lantern.BODY.x * way, Lantern.BODY.y)


func think(_dt: float) -> void:
	if not is_instance_valid(lure) or lure.dead:
		_fade()
		return
	follow()
	sprite.frame = int(age * 5.0) % 4


func hurt(hit: Hit) -> bool:
	if dead or hit.kind in [&"burn", &"chain", &"bolt"]:
		return false
	fish.fooled(global_position)
	return true


func _fade() -> void:
	if dead:
		return
	dead = true
	world.fx.burst(global_position + Lantern.LIFT, Art.GOLD, 24, 130.0, {life = 0.6})
	world.enemies.erase(self)
	queue_free()


func die(_hit: Hit) -> void:
	_fade()


func _paint() -> void:
	sprite.flip_h = way < 0.0
	sprite.modulate.a = move_toward(sprite.modulate.a, 0.85, 0.08)


func _move(_motion: Vector2) -> void:
	pass
