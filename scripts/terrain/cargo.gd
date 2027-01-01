class_name Cargo
extends Node2D
## Something the anchor can hook and the diver can send flying: a sea mine, a keg, the strongbox.

const SPEED := 340.0
const PAST := 125.0  ## how far beyond the diver it carries

var world: World
var radius := 9.0
var heavy := false  ## heavy enough to hold on to
var hooked := false
var gone := false
var flying := Vector2.ZERO
var _left := 0.0


func can_hook() -> bool:
	return not gone and not hooked and flying == Vector2.ZERO


## True when it won't come yet: the haul was a tug, and the anchor keeps its hold.
func resists() -> bool:
	return false


## Hauled: comes at the diver and carries on past.
func fling(hand: Vector2) -> void:
	hooked = false
	flying = global_position.direction_to(hand) * SPEED
	_left = global_position.distance_to(hand) + PAST
	Sfx.play(&"fling")
	world.charge(0.01)


func tick(dt: float) -> void:
	if flying != Vector2.ZERO:
		_fly(dt)


func _fly(dt: float) -> void:
	var to := position + flying * dt
	_left -= SPEED * dt
	if not world.touching(position, to, radius).is_empty() or world.room.wall_at(to) or _left <= 0.0:
		arrive()
		return
	position = to
	world.fx.burst(position, Art.GOLD, 1, 20.0, {life = 0.3})


## Hit someone, hit a wall, or ran out of throw.
func arrive() -> void:
	pass


## A slam or a blast close by.
func jolt() -> void:
	pass


func fling_power() -> float:
	return world.terrain.power() * (1.0 + 0.6 * Game.run.stacks(&"gaff"))
