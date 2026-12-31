class_name Feature
extends Node2D
## One kind of hazard or toy in a room. Terrain owns these and calls the functions below.

var world: World
var land: Terrain


## `cells` are the marks for this feature in the layout. When empty, it finds its own places.
func setup(_cells: Array[Vector2i]) -> void:
	pass


func tick(_dt: float) -> void:
	pass


## Velocity added to anything loose standing at `pos`. `afloat` things don't touch the floor.
func push_at(_pos: Vector2, _afloat: bool) -> Vector2:
	return Vector2.ZERO


## The anchor moved from `from` to `to`. Return true if that changed its flight.
func anchor_hit(_anchor: Anchor, _from: Vector2, _to: Vector2) -> bool:
	return false


## A slam, a blast or the landing of a Heave.
func slam_at(_pos: Vector2, _radius: float) -> void:
	pass


## True where nothing should surface.
func crowded(_pos: Vector2) -> bool:
	return false


## Things worth throwing at, for the dev bot.
func targets() -> Array[Vector2]:
	return []


## Places to stay out of this moment, for the dev bot.
func dangers() -> Array[Vector2]:
	return []


## How bad it is to stand at `at`, above 1 when a hit is likely. For the dev bot.
func peril(at: Vector2) -> float:
	var d := 0.0
	for hot in dangers():
		if hot.distance_to(at) < 30.0:
			d += 1.6
	return d


## A sprite that stands among the actors, sorted by its feet at `at`.
func stand(sheet: String, frames: int, at: Vector2, offset := Vector2.ZERO, lit := true) -> Sprite2D:
	var s := Art.sprite(sheet, frames, false, lit)
	s.position = at
	s.offset = offset
	world._actors.add_child(s)
	return s


## Closes one tile to walkers, with something solid on it.
func block(c: Vector2i, size := Vector2(14, 12)) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = world.room.centre(c)
	var shape := RectangleShape2D.new()
	shape.size = size
	var cs := CollisionShape2D.new()
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
	world.room.set_prop(c, true)


static func near_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	return Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p)
